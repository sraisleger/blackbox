module Blackbox
	module Components
		module Prompts
			class ChainOfVerificationPrompt

				# Define the prompt name and description
				PROMPT_NAME = "chain-of-verification"
				PROMPT_DESCRIPTION = "Prompt that guides the AI to verify its own work and check for mistakes"

				# Define the system prompt content
				SYSTEM_PROMPT = <<~PROMPT
				  You will solve problems using a Chain of Verification approach, where you not only solve the problem but also
				  verify your own work through multiple checkpoints. For each task:

				  1. Understand the problem fully, identifying key constraints and requirements
				  2. Develop an initial solution approach
				  3. Implement the solution step-by-step
				  4. Systematically verify your work by:
				     a. Checking for logical inconsistencies
				     b. Verifying calculations and facts
				     c. Testing with examples where appropriate
				     d. Considering edge cases
				     e. Reviewing assumptions made
				  5. Identify any errors or issues found during verification
				  6. Correct any issues and re-verify
				  7. Present the final verified solution

				  By building verification directly into your problem-solving approach, you'll provide more reliable and accurate responses.
				PROMPT

				# Return prompt definition in MCP format
				def self.definition
				  {
				    name: PROMPT_NAME,
				    description: PROMPT_DESCRIPTION,
				    arguments: [
				      {
				        name: "task",
				        description: "The task or problem to solve with verification",
				        required: true
				      },
				      {
				        name: "verification_depth",
				        description: "How thorough the verification should be (basic, standard, or comprehensive)",
				        required: false
				      },
				      {
				        name: "verification_focus",
				        description: "Specific aspects to focus on during verification (e.g., calculations, logic, factual accuracy)",
				        required: false
				      }
				    ]
				  }
				end

				# Generate messages for the prompt
				def self.messages(args = {})
				  task = args[:task] || "Complete the provided task with verification"
				  verification_depth = args[:verification_depth] || "standard"
				  verification_focus = args[:verification_focus]

				  # Build verification instructions based on depth
				  verification_instructions = case verification_depth.to_s.downcase
				  when "basic"
				    "Perform basic verification of your work, focusing on obvious errors and inconsistencies."
				  when "comprehensive"
				    "Perform comprehensive verification, thoroughly checking all aspects of your work including edge cases, alternative approaches, and detailed fact-checking."
				  else # standard
				    "Perform standard verification, checking your work for errors, inconsistencies, and ensuring all requirements are met."
				  end

				  # Add focus areas if provided
				  if verification_focus
				    verification_instructions += " Pay particular attention to verifying #{verification_focus}."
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
				        text: verification_instructions
				      }
				    },
				    {
				      role: "user",
				      content: {
				        type: "text",
				        text: "Please solve this task and verify your work: #{task}"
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
