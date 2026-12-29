module Blackbox
	module Components
		module Tools
			class ToolCollection

				attr_reader :tools, :tool_map

				def initialize(*tools)
				  @tools = tools
				  @tool_map = tools.each_with_object({}) { |tool, map| map[tool.name] = tool }
				end

				def each(&block)
				  @tools.each(&block)
				end

				# Convert tools to MCP format parameters
				def to_params
				  @tools.map do |tool|
				    tool.respond_to?(:json_schema) ? tool.json_schema : tool.to_json_schema
				  end
				end

				# Execute a specific tool by name
				def execute(name:, tool_input: {})
				  tool = @tool_map[name]
				  unless tool
				    return { error: "Tool #{name} is invalid" }
				  end

				  begin
				    # Support both old and new tool interfaces
				    if tool.respond_to?(:call) && tool.respond_to?(:arguments_schema)
				      # New MCP interface
				      # Convert parameters from hash to named arguments
				      args = tool_input.transform_keys(&:to_sym)
				      result = tool.call(**args)
				      result
				    else
				      # Legacy interface
				      result = tool.execute(tool_input)
				      result
				    end
				  rescue StandardError => e
				    { error: e.message }
				  end
				end

				# Execute all tools in the collection sequentially
				def execute_all
				  @tools.map do |tool|
				    begin
				      if tool.respond_to?(:call) && tool.respond_to?(:arguments_schema)
				        # New MCP interface
				        tool.call
				      else
				        # Legacy interface
				        tool.execute
				      end
				    rescue StandardError => e
				      { error: e.message }
				    end
				  end
				end

				# Get a specific tool by name
				def get_tool(name)
				  @tool_map[name]
				end

				# Add a single tool to the collection
				def add_tool(tool)
				  @tools += [tool]
				  @tool_map[tool.name] = tool
				  self
				end

				# Add multiple tools to the collection
				def add_tools(*tools)
				  tools.each { |tool| add_tool(tool) }
				  self
				end
			end
		end
	end
end
