module Blackbox
	module Components
		module Prompts
			class AutoCotPrompt

				# Define the prompt name and description
				PROMPT_NAME = "auto-cot"
				PROMPT_DESCRIPTION = "Allows the AI to solve problems in its own way without explicit step-by-step guidance"

				# Define the system prompt content
				SYSTEM_PROMPT = <<~PROMPT
				  You will solve problems using an Auto Chain-of-Thought approach, where you:

				  1. Take time to think through the problem thoroughly
				  2. Structure your own reasoning path without explicit guidance
				  3. Follow a natural thought progression that makes sense to you
				  4. Present your reasoning and solution in a clear, logical manner
				  5. Include important steps and considerations in your thought process

				  This approach gives you flexibility to reason in your own way while still showing your work,
				  making it ideal for complex problems where rigid structure might be constraining.
				PROMPT

				# Return prompt definition in MCP format
				def self.definition
				  {
				    name: PROMPT_NAME,
				    description: PROMPT_DESCRIPTION,
				    arguments: [
				      {
				        name: "problem",
				        description: "The problem to solve using auto chain-of-thought reasoning",
				        required: true
				      },
				      {
				        name: "domain",
				        description: "Domain or subject area of the problem",
				        required: false
				      },
				      {
				        name: "show_process",
				        description: "Whether to explicitly show the thinking process",
				        required: false
				      }
				    ]
				  }
				end

				# Generate messages for the prompt
				def self.messages(args = {})
				  problem = args[:problem] || "Solve the provided problem"
				  domain = args[:domain]
				  show_process = args[:show_process].nil? ? true : args[:show_process]

				  instructions = "Let's approach this step by step: #{problem}"

				  messages = [
				    {
				      role: "system",
				      content: {
				        type: "text",
				        text: SYSTEM_PROMPT
				      }
				    }
				  ]

				  # Add domain context if provided
				  if domain
				    messages << {
				      role: "system",
				      content: {
				        type: "text",
				        text: "This problem is in the domain of #{domain}."
				      }
				    }
				  end

				  # Adjust instructions based on show_process preference
				  process_instruction = if show_process
				    "Show your full reasoning process, including important steps and considerations."
				  else
				    "Focus primarily on the solution, with minimal explanation of your process."
				  end

				  messages << {
				    role: "system",
				    content: {
				      type: "text",
				      text: process_instruction
				    }
				  }

				  # Add the main instruction
				  messages << {
				    role: "user",
				    content: {
				      type: "text",
				      text: instructions
				    }
				  }

				  messages
				end
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
