module Blackbox
	module Components
		module Prompts
			class ChainOfThoughtPrompt

				# Define the prompt name and description
				PROMPT_NAME = "chain-of-thought"
				PROMPT_DESCRIPTION = "Prompt that guides the AI to explain its reasoning process step by step"

				# Define the system prompt content
				SYSTEM_PROMPT = <<~PROMPT
				  You will solve problems using a step-by-step reasoning approach.
				  For each problem presented:

				  1. Break down the problem into clearly defined components
				  2. Think through each component methodically
				  3. Show your full reasoning process, explaining each step
				  4. Identify any assumptions you make
				  5. Consider alternative approaches when appropriate
				  6. Draw a clear conclusion based on your reasoning

				  This approach is especially valuable for complex problems where the reasoning is as important as the answer.
				PROMPT

				# Return prompt definition in MCP format
				def self.definition
				  {
				    name: PROMPT_NAME,
				    description: PROMPT_DESCRIPTION,
				    arguments: [
				      {
				        name: "problem",
				        description: "The problem or question to solve using step-by-step reasoning",
				        required: true
				      },
				      {
				        name: "context",
				        description: "Additional context or information related to the problem",
				        required: false
				      },
				      {
				        name: "verification_required",
				        description: "Whether to verify the final answer for accuracy",
				        required: false
				      }
				    ]
				  }
				end

				# Generate messages for the prompt
				def self.messages(args = {})
				  problem = args[:problem] || "Solve the provided problem"
				  context = args[:context]
				  verification_required = args[:verification_required]

				  messages = [
				    {
				      role: "system",
				      content: {
				        type: "text",
				        text: SYSTEM_PROMPT
				      }
				    },
				    {
				      role: "user",
				      content: {
				        type: "text",
				        text: "Let's solve this step by step: #{problem}"
				      }
				    }
				  ]

				  # Add context if provided
				  if context
				    messages.insert(1, {
				      role: "system",
				      content: {
				        type: "text",
				        text: "Additional context: #{context}"
				      }
				    })
				  end

				  # Add verification instructions if required
				  if verification_required
				    messages << {
				      role: "system",
				      content: {
				        type: "text",
				        text: "After you provide your solution, please verify your answer by checking your work and ensuring logical consistency."
				      }
				    }
				  end

				  messages
				end
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
