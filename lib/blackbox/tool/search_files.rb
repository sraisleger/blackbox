# Search Files Tool - Allows agents to search file contents (grep-like)

module Blackbox
	module Tool
		class SearchFiles < BaseTool
			name 'search_files'
			description 'Search for text patterns in files (grep-like functionality)'

			parameter :query,
				type: 'string',
				description: 'Text pattern to search for',
				required: true

			parameter :path,
				type: 'string',
				description: 'Path to search in (defaults to workspace root)',
				required: false

			parameter :file_pattern,
				type: 'string',
				description: 'File pattern to match (e.g., "*.rb")',
				required: false

			parameter :case_sensitive,
				type: 'boolean',
				description: 'Whether search is case sensitive',
				required: false

			parameter :max_results,
				type: 'integer',
				description: 'Maximum number of results to return',
				required: false

			def self.execute(query:, path: '.', file_pattern: '*', case_sensitive: false, max_results: 100, workspace: nil)
				workspace ||= current_workspace
				raise Blackbox::PermissionError, "No workspace context" unless workspace

				search_path = File.join(workspace.root_path, path)
				raise Blackbox::ToolError, "Path does not exist: #{path}" unless File.exist?(search_path)

				results = []
				regex = case_sensitive ? Regexp.new(query) : Regexp.new(query, Regexp::IGNORECASE)

				# Find matching files
				pattern_path = File.join(search_path, '**', file_pattern)
				Dir.glob(pattern_path).each do |file_path|
					break if results.size >= max_results

					relative_path = file_path.sub("#{workspace.root_path}/", '')

					# Check permissions
					next unless workspace.can_read?(relative_path)
					next if File.directory?(file_path)

					# Search file contents
					begin
						line_number = 0
						File.readlines(file_path).each do |line|
							line_number += 1
							if line.match?(regex)
								results << {
									file: relative_path,
									line: line_number,
									content: line.strip,
									match: line.match(regex)[0]
								}

								break if results.size >= max_results
							end
						end
					rescue => e
						# Skip binary files or files that can't be read
						next
					end
				end

				EventBus.publish('files.searched', {
					query: query,
					path: path,
					results_count: results.size,
					workspace: workspace.box_name
				})

				{
					success: true,
					query: query,
					path: path,
					results: results,
					count: results.size,
					truncated: results.size >= max_results
				}
			rescue => e
				raise Blackbox::ToolError, "Failed to search files: #{e.message}"
			end

			def self.allowed?(workspace)
				workspace.permissions.read_patterns.any?
			end

			private

			def self.current_workspace
				Thread.current[:blackbox_workspace]
			end
		end
	end
end

Blackbox::Tool::Registry.register(Blackbox::Tool::SearchFiles)
