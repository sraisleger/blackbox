module Blackbox
	module Components
		module Prompts
			class ToolCallPrompt

				# Define the prompt name and description
				PROMPT_NAME = "tool-execution"
				PROMPT_DESCRIPTION = "Prompt for an agent that can execute tool calls"

				# Define the system prompt content
				SYSTEM_PROMPT = <<~PROMPT
				  You are an agent that can execute tool calls
				PROMPT

				# Define the next step prompt
				NEXT_STEP_PROMPT = <<~PROMPT
				  If you want to stop interaction, use `terminate` tool/function call.
				PROMPT

				# Return prompt definition in MCP format
				def self.definition
				  {
				    name: PROMPT_NAME,
				    description: PROMPT_DESCRIPTION,
				    arguments: [
				      {
				        name: "available_tools",
				        description: "List of available tools that can be called",
				        required: false
				      }
				    ]
				  }
				end

				# Generate messages for the prompt
				def self.messages(args = {})
				  messages = [
				    {
				      role: "system",
				      content: {
				        type: "text",
				        text: SYSTEM_PROMPT
				      }
				    }
				  ]

				  # Add information about available tools if provided
				  if args[:available_tools]
				    tools_message = "Available tools:\n"
				    args[:available_tools].each do |tool|
				      if tool.is_a?(Hash) && tool[:name] && tool[:description]
				        tools_message += "- #{tool[:name]}: #{tool[:description]}\n"
				      elsif tool.is_a?(String)
				        tools_message += "- #{tool}\n"
				      end
				    end

				    messages << {
				      role: "system",
				      content: {
				        type: "text",
				        text: tools_message
				      }
				    }
				  end

				  # Add the next step prompt
				  messages << {
				    role: "system",
				    content: {
				      type: "text",
				      text: NEXT_STEP_PROMPT
				    }
				  }

				  messages
				end
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
