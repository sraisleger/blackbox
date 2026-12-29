# List Files Tool - Allows agents to list directory contents

require 'find'

module Blackbox
	module Tool
		class ListFiles < BaseTool
			name 'list_files'
			description 'List files and directories in a given path'

			parameter :path,
				type: 'string',
				description: 'Path to list (defaults to workspace root)',
				required: false

			parameter :pattern,
				type: 'string',
				description: 'Optional glob pattern to filter results',
				required: false

			parameter :max_depth,
				type: 'integer',
				description: 'Maximum depth to traverse',
				required: false

			def self.execute(path: '.', pattern: nil, max_depth: 3, workspace: nil)
				workspace ||= current_workspace
				raise Blackbox::PermissionError, "No workspace context" unless workspace

				full_path = File.join(workspace.root_path, path)
				raise Blackbox::ToolError, "Path does not exist: #{path}" unless File.exist?(full_path)

				files = []
				base_depth = full_path.split('/').length

				Find.find(full_path) do |file_path|
					relative_path = file_path.sub("#{workspace.root_path}/", '')

					# Check depth
					current_depth = file_path.split('/').length - base_depth
					Find.prune if current_depth > max_depth

					# Check permissions
					next unless workspace.can_read?(relative_path)

					# Apply pattern filter if provided
					if pattern
						next unless File.fnmatch?(pattern, File.basename(file_path))
					end

					files << {
						path: relative_path,
						type: File.directory?(file_path) ? 'directory' : 'file',
						size: File.directory?(file_path) ? nil : File.size(file_path),
						modified: File.mtime(file_path).iso8601
					}
				end

				EventBus.publish('files.listed', {
					path: path,
					count: files.size,
					workspace: workspace.box_name
				})

				{
					success: true,
					path: path,
					files: files,
					count: files.size
				}
			rescue => e
				raise Blackbox::ToolError, "Failed to list files: #{e.message}"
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

Blackbox::Tool::Registry.register(Blackbox::Tool::ListFiles)
