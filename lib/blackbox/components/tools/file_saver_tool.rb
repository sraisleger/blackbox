module Blackbox
	module Components
		module Tools
			class FileSaverTool < BaseTool

				description "Save content to a local file at a specified path. Use this tool when you need to save text, code, or generated content to a file on the local filesystem."

				arguments do
				  required(:content).filled(:string).description('The content to save to the file.')
				  required(:file_path).filled(:string).description('The path where the file should be saved, including filename and extension.')
				  optional(:mode).maybe(:string).value(included_in?: ['w', 'a']).description('The file opening mode. Default is "w" for write. Use "a" for append.')
				end

				def call(content:, file_path:, mode: 'w')
				  # Create directory if it doesn't exist
				  dir = File.dirname(file_path)
				  unless Dir.exist?(dir)
				    FileUtils.mkdir_p(dir)
				  end

				  # Write content to file
				  File.open(file_path, mode) do |file|
				    file.write(content)
				  end

				  # Log the execution
				  log_execution({content: "#{content[0..100]}...", file_path: file_path, mode: mode}, "Content saved to #{file_path}")

				  "Content successfully saved to #{file_path}"
				rescue => e
				  log_execution({content: "#{content[0..100]}...", file_path: file_path, mode: mode}, nil, e)
				  "Error saving content to file: #{e.message}"
				end
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
