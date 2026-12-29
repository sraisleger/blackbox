module Blackbox
	module Components
		module Capabilities
			module Contextualization
				# extend Behavioral::Definition
				# needs :config, :identity
				# provides :context, :memory, :tools
				# Initialize capability 
				def initialize_agent_context
					@agent_context = {
						memory: {},
						tools: [],
						messages: []
					}
				end

				# Add a memory item to the agent's context
				def remember(key, value)
					@agent_context[:memory][key.to_sym] = value
				end

				# Retrieve a memory item from the agent's context
				def recall(key)
					@agent_context[:memory][key.to_sym]
				end

				# Get all memories
				def memories
					@agent_context[:memory]
				end

				# Register a tool with this agent
				def register_tool(tool)
					@agent_context[:tools] << tool unless @agent_context[:tools].include?(tool)
					self
				end

				# Register multiple tools with this agent
				def register_tools(tools)
					tools.each { |tool| register_tool(tool) }
					self
				end

				# Get all tools
				def tools
					@agent_context[:tools]
				end

				# Check if the agent has a specific tool
				def has_tool?(tool_name)
					@agent_context[:tools].any? { |t| t.name == tool_name.to_s }
				end

				# Add a message to the agent's context
				def add_message(role, content)
					message = {
						"role" => role.to_s,
						"content" => content,
						"timestamp" => Time.now.to_i
					}

					@agent_context[:messages] << message
					message
				end

				# Get the conversation history
				def messages
					@agent_context[:messages]
				end

				# Clear the conversation history
				def clear_messages
					@agent_context[:messages] = []
				end

				# Get the entire context
				def context
					@agent_context
				end

				# Format the agent's context for an LLM
				def format_context_for_llm
					{
						identity: identity,
						config: config,
						memory: memories
					}
				end

				# Get the most recent n messages
				def recent_messages(n = 10)
					@agent_context[:messages].last(n)
				end
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
