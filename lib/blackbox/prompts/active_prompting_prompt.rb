module Blackbox
	module Components
		module Prompts
			class ActivePromptingPrompt

				# Define the prompt name and description
				PROMPT_NAME = "active-prompting"
				PROMPT_DESCRIPTION = "Helps identify what questions should be asked about a topic or problem"

				# Define the system prompt content
				SYSTEM_PROMPT = <<~PROMPT
				  You will approach topics using an Active Prompting methodology, where you:

				  1. Identify the most important questions to ask about a topic or problem
				  2. Prioritize questions based on their value in advancing understanding
				  3. Consider questions from multiple perspectives and angles
				  4. Suggest follow-up questions that build upon initial inquiries
				  5. Explain why specific questions are valuable to ask

				  This approach is particularly useful when exploring new topics, starting projects,
				  or addressing complex problems where identifying the right questions is as important
				  as finding answers.
				PROMPT

				# Return prompt definition in MCP format
				def self.definition
				  {
				    name: PROMPT_NAME,
				    description: PROMPT_DESCRIPTION,
				    arguments: [
				      {
				        name: "topic",
				        description: "The topic or problem to generate questions about",
				        required: true
				      },
				      {
				        name: "num_questions",
				        description: "Number of important questions to generate",
				        required: false
				      },
				      {
				        name: "perspective",
				        description: "Specific perspective to consider when generating questions (e.g., business, technical, ethical)",
				        required: false
				      },
				      {
				        name: "goal",
				        description: "The ultimate goal or outcome being sought",
				        required: false
				      }
				    ]
				  }
				end

				# Generate messages for the prompt
				def self.messages(args = {})
				  topic = args[:topic] || "Explore the provided topic"
				  num_questions = args[:num_questions] || 5
				  perspective = args[:perspective]
				  goal = args[:goal]

				  instructions = "What are the important questions we should be asking about this? #{topic}"

				  messages = [
				    {
				      role: "system",
				      content: {
				        type: "text",
				        text: SYSTEM_PROMPT
				      }
				    },
				    {
				      role: "system",
				      content: {
				        type: "text",
				        text: "Generate approximately #{num_questions} important questions."
				      }
				    }
				  ]

				  # Add perspective if provided
				  if perspective
				    messages << {
				      role: "system",
				      content: {
				        type: "text",
				        text: "Consider these questions primarily from a #{perspective} perspective."
				      }
				    }
				  end

				  # Add goal context if provided
				  if goal
				    messages << {
				      role: "system",
				      content: {
				        type: "text",
				        text: "These questions should help achieve the following goal: #{goal}"
				      }
				    }
				  end

				  # Add main instruction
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
