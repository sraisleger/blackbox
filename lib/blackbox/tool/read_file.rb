# Read File Tool - Allows agents to read file contents

module Blackbox
	module Tool
		class ReadFile < BaseTool
			name 'read_file'
			description 'Read the contents of a file'

			parameter :path,
				type: 'string',
				description: 'Path to the file to read',
				required: true

			def self.execute(path:, workspace: nil)
				workspace ||= current_workspace

				raise Blackbox::PermissionError, "No workspace context" unless workspace
				raise Blackbox::PermissionError, "Read permission denied: #{path}" unless workspace.can_read?(path)

				begin
					content = workspace.read_file(path)

					EventBus.publish('file.read', {
						path: path,
						size: content.bytesize,
						workspace: workspace.box_name
					})

					{
						success: true,
						path: path,
						content: content,
						size: content.bytesize,
						lines: content.lines.count
					}
				rescue Errno::ENOENT
					raise Blackbox::ToolError, "File not found: #{path}"
				rescue => e
					raise Blackbox::ToolError, "Failed to read file: #{e.message}"
				end
			end

			def self.allowed?(workspace)
				# Tool is allowed if workspace has any read permissions
				workspace.permissions.read_patterns.any?
			end

			private

			def self.current_workspace
				# Get workspace from thread-local storage or default
				Thread.current[:blackbox_workspace]
			end
		end
	end
end

# Auto-register the tool
Blackbox::Tool::Registry.register(Blackbox::Tool::ReadFile)
