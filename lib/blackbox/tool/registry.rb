# Tool Registry - Manages available tools and permissions

module Blackbox
	module Tool
		class Registry
			class << self
				def tools
					@tools ||= {}
				end

				# Register a tool class
				def register(tool_class)
					unless tool_class < BaseTool
						raise Blackbox::ToolError, "#{tool_class} must inherit from Blackbox::Tool::BaseTool"
					end

					tool_name = tool_class.tool_name || tool_class.name.demodulize.underscore
					tools[tool_name] = tool_class

					EventBus.publish('tool.registered', {
						tool: tool_name,
						class: tool_class.name
					})

					tool_class
				end

				# Unregister a tool
				def unregister(tool_name)
					tools.delete(tool_name.to_s)
				end

				# Get a tool by name
				def get(tool_name)
					tools[tool_name.to_s]
				end

				# Execute a tool with arguments
				def execute(tool_name, args, workspace: nil)
					tool_class = get(tool_name)
					raise Blackbox::ToolError, "Tool not found: #{tool_name}" unless tool_class

					# Check permissions if workspace provided
					if workspace && !tool_class.allowed?(workspace)
						raise Blackbox::PermissionError, "Tool #{tool_name} not allowed in this workspace"
					end

					# Publish event before execution
					EventBus.publish('tool.executing', {
						tool: tool_name,
						args: args
					})

					start_time = Time.now

					begin
						result = tool_class.execute(**args.transform_keys(&:to_sym))

						# Publish success event
						EventBus.publish('tool.executed', {
							tool: tool_name,
							duration: Time.now - start_time,
							success: true
						})

						result
					rescue => e
						# Publish error event
						EventBus.publish('tool.error', {
							tool: tool_name,
							error: e.message,
							duration: Time.now - start_time
						})

						raise Blackbox::ToolError, "Tool execution failed: #{e.message}"
					end
				end

				# Resolve tools available for a workspace
				def resolve(workspace)
					tools.values.select do |tool_class|
						tool_class.allowed?(workspace)
					end
				end

				# Get schemas for all or filtered tools
				def schemas(workspace: nil)
					available_tools = workspace ? resolve(workspace) : tools.values
					available_tools.map(&:schema)
				end

				# List all registered tool names
				def list
					tools.keys
				end

				# Clear all tools (for testing)
				def clear!
					@tools = {}
				end
			end
		end
	end
end
