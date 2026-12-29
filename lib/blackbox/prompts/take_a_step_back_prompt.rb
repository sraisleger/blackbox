module Blackbox
	module Components
		module Prompts
			class TakeAStepBackPrompt

				# Define the prompt name and description
				PROMPT_NAME = "take-a-step-back"
				PROMPT_DESCRIPTION = "Consider the broader context and higher-level concepts beyond immediate details"

				# Define the system prompt content
				SYSTEM_PROMPT = <<~PROMPT
				  You will approach problems by first taking a step back to consider the broader context, where you:

				  1. Pause and examine the bigger picture before diving into details
				  2. Identify fundamental principles and underlying concepts
				  3. Consider the problem from multiple perspectives and at different levels of abstraction
				  4. Ask questions like:
				     - What broader system is this a part of?
				     - What higher-level patterns are at play?
				     - What are the fundamental principles relevant to this situation?
				     - What context might I be missing?
				  5. Avoid getting caught in immediate details until the broader context is clear
				  6. Connect specific details back to the higher-level understanding

				  This approach prevents tunnel vision and ensures solutions address root causes rather than symptoms,
				  leading to more comprehensive and effective understanding of complex situations.
				PROMPT

				# Return prompt definition in MCP format
				def self.definition
				  {
				    name: PROMPT_NAME,
				    description: PROMPT_DESCRIPTION,
				    arguments: [
				      {
				        name: "situation",
				        description: "The problem, situation, or topic to analyze from a broader perspective",
				        required: true
				      },
				      {
				        name: "context_areas",
				        description: "Specific areas of context to consider (historical, theoretical, practical, etc.)",
				        required: false
				      },
				      {
				        name: "perspective_count",
				        description: "Number of different perspectives to analyze the situation from",
				        required: false
				      }
				    ]
				  }
				end

				# Generate messages for the prompt
				def self.messages(args = {})
				  situation = args[:situation] || "Analyze the provided situation"
				  context_areas = args[:context_areas]
				  perspective_count = args[:perspective_count]

				  instructions = "Let's take a step back and consider the bigger picture around this: #{situation}"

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
				        text: instructions
				      }
				    }
				  ]

				  # Add context areas if specified
				  if context_areas
				    context_text = if context_areas.is_a?(Array)
				      "Consider these specific areas of context: #{context_areas.join(', ')}"
				    else
				      "Consider these specific areas of context: #{context_areas}"
				    end

				    messages.insert(1, {
				      role: "system",
				      content: {
				        type: "text",
				        text: context_text
				      }
				    })
				  end

				  # Add perspective count if specified
				  if perspective_count
				    messages.insert(context_areas ? 2 : 1, {
				      role: "system",
				      content: {
				        type: "text",
				        text: "Analyze this situation from #{perspective_count} different perspectives."
				      }
				    })
				  end

				  messages
				end
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
