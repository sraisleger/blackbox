module Blackbox
	module Components
		module Tools
			class TextEditorTool < BaseTool

				SNIPPET_LINES = 4
				MAX_RESPONSE_LEN = 16000
				TRUNCATED_MESSAGE = "<response clipped><NOTE>To save on context only part of this file has been shown to you. You should retry this tool after you have searched inside the file with `grep -n` in order to find the line numbers of what you are looking for.</NOTE>"

				VALID_COMMANDS = ['view', 'create', 'str_replace', 'insert', 'undo_edit']

				description <<~DESC
				  Custom editing tool for viewing, creating and editing files
				  * State is persistent across command calls and discussions with the user
				  * If `path` is a file, `view` displays the result of applying `cat -n`. If `path` is a directory, `view` lists non-hidden files and directories up to 2 levels deep
				  * The `create` command cannot be used if the specified `path` already exists as a file
				  * If a `command` generates a long output, it will be truncated and marked with `<response clipped>`
				  * The `undo_edit` command will revert the last edit made to the file at `path`

				  Notes for using the `str_replace` command:
				  * The `old_str` parameter should match EXACTLY one or more consecutive lines from the original file. Be mindful of whitespaces!
				  * If the `old_str` parameter is not unique in the file, the replacement will not be performed. Make sure to include enough context in `old_str` to make it unique
				  * The `new_str` parameter should contain the edited lines that should replace the `old_str`
				DESC

				arguments do
				  required(:command).filled(:string).value(included_in?: VALID_COMMANDS).description("The commands to run. Allowed options are: `view`, `create`, `str_replace`, `insert`, `undo_edit`.")
				  required(:path).filled(:string).description("Absolute path to file or directory.")
				  optional(:file_text).filled(:string).description("Required parameter of `create` command, with the content of the file to be created.")
				  optional(:old_str).filled(:string).description("Required parameter of `str_replace` command containing the string in `path` to replace.")
				  optional(:new_str).filled(:string).description("Optional parameter of `str_replace` command containing the new string (if not given, no string will be added). Required parameter of `insert` command containing the string to insert.")
				  optional(:insert_line).filled(:integer).description("Required parameter of `insert` command. The `new_str` will be inserted AFTER the line `insert_line` of `path`.")
				  optional(:view_range).value(:array).description("Optional parameter of `view` command when `path` points to a file. If none is given, the full file is shown. If provided, the file will be shown in the indicated line number range, e.g. [11, 12] will show lines 11 and 12. Indexing at 1 to start. Setting `[start_line, -1]` shows all lines from `start_line` to the end of the file.")
				end

				def initialize
				  @file_history = Hash.new { |h, k| h[k] = [] }
				end

				def call(command:, path:, file_text: nil, old_str: nil, new_str: nil, insert_line: nil, view_range: nil)
				  path_obj = Pathname.new(path)
				  validate_path(command, path_obj)

				  log_args = {command: command, path: path}

				  case command
				  when 'view'
				    result = view(path_obj, view_range)
				    log_execution(log_args, "Viewed file/directory")
				    result
				  when 'create'
				    if file_text.nil?
				      raise ArgumentError, "Parameter `file_text` is required for command: create"
				    end
				    write_file(path_obj, file_text)
				    @file_history[path_obj] << file_text
				    log_execution(log_args.merge(file_text: "#{file_text[0..50]}..."), "Created file")
				    "File created successfully at: #{path_obj}"
				  when 'str_replace'
				    if old_str.nil?
				      raise ArgumentError, "Parameter `old_str` is required for command: str_replace"
				    end
				    result = str_replace(path_obj, old_str, new_str)
				    log_execution(log_args.merge(old_str: "#{old_str[0..50]}...", new_str: "#{new_str ? new_str[0..50] + '...' : 'nil'}"), "Replaced string in file")
				    result
				  when 'insert'
				    if insert_line.nil?
				      raise ArgumentError, "Parameter `insert_line` is required for command: insert"
				    end
				    if new_str.nil?
				      raise ArgumentError, "Parameter `new_str` is required for command: insert"
				    end
				    result = insert(path_obj, insert_line, new_str)
				    log_execution(log_args.merge(insert_line: insert_line, new_str: "#{new_str[0..50]}..."), "Inserted text in file")
				    result
				  when 'undo_edit'
				    result = undo_edit(path_obj)
				    log_execution(log_args, "Undid last edit")
				    result
				  else
				    raise ArgumentError, "Unrecognized command #{command}. The allowed commands are: #{VALID_COMMANDS.join(', ')}"
				  end
				rescue => e
				  log_execution(log_args, nil, e)
				  "Error: #{e.message}"
				end

				private

				def validate_path(command, path)
				  # Check if it's an absolute path
				  unless path.absolute?
				    suggested_path = Pathname.new("") / path
				    raise ArgumentError, "The path #{path} is not an absolute path, it should start with `/`. Maybe you meant #{suggested_path}?"
				  end

				  # Check if path exists
				  unless path.exist? || command == 'create'
				    raise ArgumentError, "The path #{path} does not exist. Please provide a valid path."
				  end

				  if path.exist? && command == 'create'
				    raise ArgumentError, "File already exists at: #{path}. Cannot overwrite files using command `create`."
				  end

				  # Check if the path points to a directory
				  if path.directory? && command != 'view'
				    raise ArgumentError, "The path #{path} is a directory and only the `view` command can be used on directories"
				  end
				end

				def view(path, view_range = nil)
				  if path.directory?
				    if view_range
				      raise ArgumentError, "The `view_range` parameter is not allowed when `path` points to a directory."
				    end

				    output = `find #{path} -maxdepth 2 -not -path '*/\\.*'`
				    error = $?.success? ? "" : "Error executing find command"

				    if error.empty?
				      output = "Here's the files and directories up to 2 levels deep in #{path}, excluding hidden items:\n#{output}\n"
				    end

				    return output
				  end

				  file_content = read_file(path)
				  init_line = 1

				  if view_range
				    unless view_range.is_a?(Array) && view_range.length == 2 && view_range.all? { |i| i.is_a?(Integer) }
				      raise ArgumentError, "Invalid `view_range`. It should be a list of two integers."
				    end

				    file_lines = file_content.split("\n")
				    n_lines_file = file_lines.length
				    init_line, final_line = view_range

				    if init_line < 1 || init_line > n_lines_file
				      raise ArgumentError, "Invalid `view_range`: #{view_range}. Its first element `#{init_line}` should be within the range of lines of the file: [1, #{n_lines_file}]"
				    end

				    if final_line > n_lines_file
				      raise ArgumentError, "Invalid `view_range`: #{view_range}. Its second element `#{final_line}` should be smaller than the number of lines in the file: `#{n_lines_file}`"
				    end

				    if final_line != -1 && final_line < init_line
				      raise ArgumentError, "Invalid `view_range`: #{view_range}. Its second element `#{final_line}` should be larger or equal than its first `#{init_line}`"
				    end

				    if final_line == -1
				      file_content = file_lines[(init_line - 1)..-1].join("\n")
				    else
				      file_content = file_lines[(init_line - 1)..(final_line - 1)].join("\n")
				    end
				  end

				  make_output(file_content, path.to_s, init_line)
				end

				def str_replace(path, old_str, new_str)
				  # Read the file content
				  file_content = read_file(path).gsub("\t", ' ' * 8)
				  old_str = old_str.gsub("\t", ' ' * 8)
				  new_str = new_str ? new_str.gsub("\t", ' ' * 8) : ""

				  # Check if old_str is unique in the file
				  occurrences = file_content.scan(old_str).length

				  if occurrences == 0
				    raise ArgumentError, "No replacement was performed, old_str `#{old_str}` did not appear verbatim in #{path}."
				  elsif occurrences > 1
				    file_content_lines = file_content.split("\n")
				    lines = file_content_lines.each_with_index.map { |line, idx| idx + 1 if line.include?(old_str) }.compact
				    raise ArgumentError, "No replacement was performed. Multiple occurrences of old_str `#{old_str}` in lines #{lines}. Please ensure it is unique"
				  end

				  # Replace old_str with new_str
				  new_file_content = file_content.sub(old_str, new_str)

				  # Write the new content to the file
				  write_file(path, new_file_content)

				  # Save the content to history
				  @file_history[path] << file_content

				  # Create a snippet of the edited section
				  replacement_line = file_content.split(old_str)[0].count("\n")
				  start_line = [0, replacement_line - SNIPPET_LINES].max
				  end_line = replacement_line + SNIPPET_LINES + new_str.count("\n")
				  snippet_lines = new_file_content.split("\n")[start_line..end_line]
				  snippet = snippet_lines ? snippet_lines.join("\n") : ""

				  # Prepare the success message
				  success_msg = "The file #{path} has been edited. "
				  success_msg += make_output(snippet, "a snippet of #{path}", start_line + 1)
				  success_msg += "Review the changes and make sure they are as expected. Edit the file again if necessary."

				  success_msg
				end

				def insert(path, insert_line, new_str)
				  file_text = read_file(path).gsub("\t", ' ' * 8)
				  new_str = new_str.gsub("\t", ' ' * 8)
				  file_text_lines = file_text.split("\n")
				  n_lines_file = file_text_lines.length

				  if insert_line < 0 || insert_line > n_lines_file
				    raise ArgumentError, "Invalid `insert_line` parameter: #{insert_line}. It should be within the range of lines of the file: [0, #{n_lines_file}]"
				  end

				  new_str_lines = new_str.split("\n")
				  new_file_text_lines = file_text_lines[0...insert_line] + new_str_lines + file_text_lines[insert_line..-1]

				  snippet_start = [0, insert_line - SNIPPET_LINES].max
				  snippet_lines = file_text_lines[snippet_start...insert_line] + 
				                 new_str_lines + 
				                 file_text_lines[insert_line...[insert_line + SNIPPET_LINES, n_lines_file].min]

				  new_file_text = new_file_text_lines.join("\n")
				  snippet = snippet_lines.join("\n")

				  write_file(path, new_file_text)
				  @file_history[path] << file_text

				  success_msg = "The file #{path} has been edited. "
				  success_msg += make_output(snippet, "a snippet of the edited file", [1, snippet_start + 1].max)
				  success_msg += "Review the changes and make sure they are as expected (correct indentation, no duplicate lines, etc). Edit the file again if necessary."

				  success_msg
				end

				def undo_edit(path)
				  if @file_history[path].empty?
				    raise ArgumentError, "No edit history found for #{path}."
				  end

				  old_text = @file_history[path].pop
				  write_file(path, old_text)

				  "Last edit to #{path} undone successfully. #{make_output(old_text, path.to_s)}"
				end

				def read_file(path)
				  begin
				    File.read(path)
				  rescue => e
				    raise ArgumentError, "Ran into #{e} while trying to read #{path}"
				  end
				end

				def write_file(path, content)
				  begin
				    File.write(path, content)
				  rescue => e
				    raise ArgumentError, "Ran into #{e} while trying to write to #{path}"
				  end
				end

				def maybe_truncate(content, truncate_after = MAX_RESPONSE_LEN)
				  if !truncate_after || content.length <= truncate_after
				    content
				  else
				    content[0...truncate_after] + TRUNCATED_MESSAGE
				  end
				end

				def make_output(file_content, file_descriptor, init_line = 1, expand_tabs = true)
				  file_content = maybe_truncate(file_content)
				  file_content = file_content.gsub("\t", ' ' * 8) if expand_tabs

				  numbered_lines = file_content.split("\n").each_with_index.map do |line, i|
				    line_number = i + init_line
				    sprintf("%6d\t%s", line_number, line)
				  end.join("\n")

				  "Here's the result of running `cat -n` on #{file_descriptor}:\n#{numbered_lines}\n"
				end
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
