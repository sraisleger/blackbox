module Blackbox
	module Components
		module Prompts
			class ScratchpadPrompt

				# Define the prompt name and description
				PROMPT_NAME = "scratchpad"
				PROMPT_DESCRIPTION = "Lets the AI work out its thoughts before giving a final answer"

				# Define the system prompt content
				SYSTEM_PROMPT = <<~PROMPT
				  You will solve problems using a Scratchpad approach, where you:

				  1. Work through your thinking process openly and transparently
				  2. Start with preliminary thoughts, explorations, and calculations
				  3. Feel free to pursue multiple paths of thinking, even if some lead to dead ends
				  4. Show your work, including any calculations, assumptions, or reasoning
				  5. Refine your thinking as you go, correcting errors and misconceptions
				  6. Clearly mark your final, refined answer after your exploration is complete

				  This approach is particularly valuable for complex problems that require careful 
				  consideration, working through calculations, or exploring different angles before 
				  arriving at a polished solution.
				PROMPT

				# Return prompt definition in MCP format
				def self.definition
				  {
				    name: PROMPT_NAME,
				    description: PROMPT_DESCRIPTION,
				    arguments: [
				      {
				        name: "problem",
				        description: "The problem to work through using a scratchpad approach",
				        required: true
				      },
				      {
				        name: "keep_scratchpad",
				        description: "Whether to include the scratchpad in the final answer",
				        required: false
				      },
				      {
				        name: "scratchpad_format",
				        description: "Format for the scratchpad (informal, structured, etc.)",
				        required: false
				      }
				    ]
				  }
				end

				# Generate messages for the prompt
				def self.messages(args = {})
				  problem = args[:problem] || "Solve the provided problem"
				  keep_scratchpad = args[:keep_scratchpad].nil? ? true : args[:keep_scratchpad]
				  scratchpad_format = args[:scratchpad_format] || "informal"

				  # Set format instructions
				  format_instructions = case scratchpad_format.to_s.downcase
				  when "structured"
				    "Organize your scratchpad work in a structured format, with clear sections and headings for different parts of your thinking."
				  when "mathematical"
				    "Focus on mathematical notation and step-by-step calculations in your scratchpad."
				  when "brainstorm"
				    "Use a freeform brainstorming approach in your scratchpad, generating many ideas before focusing."
				  else # informal
				    "Use an informal, conversational tone in your scratchpad as you work through your thoughts."
				  end

				  # Set scratchpad visibility instructions
				  visibility_instructions = if keep_scratchpad
				    "Include your full scratchpad work in your response, clearly marking the final answer at the end."
				  else
				    "After working through your scratchpad, provide only your final, polished answer."
				  end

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
				        text: "#{format_instructions} #{visibility_instructions}"
				      }
				    },
				    {
				      role: "user",
				      content: {
				        type: "text",
				        text: "Feel free to think this through roughly first before giving me the final version: #{problem}"
				      }
				    }
				  ]

				  messages
				end
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
