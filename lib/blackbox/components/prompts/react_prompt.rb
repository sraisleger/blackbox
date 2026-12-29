module Blackbox
	module Components
		module Prompts
			class ReactPrompt

				# Define the prompt name and description
				PROMPT_NAME = "react"
				PROMPT_DESCRIPTION = "Reasoning and Acting approach that combines analysis with practical steps"

				# Define the system prompt content
				SYSTEM_PROMPT = <<~PROMPT
				  You will solve problems using the ReAct (Reasoning + Acting) methodology, where you iteratively:

				  1. Think: Analyze the current situation and reason about what to do next
				  2. Act: Determine a specific action to take
				  3. Observe: Process the results of your action
				  4. Repeat: Continue the cycle until the task is complete

				  For each phase:

				  THINKING PHASE:
				  - Carefully reason through the current state
				  - Consider your options and their potential outcomes
				  - Draw on relevant knowledge and context

				  ACTING PHASE:
				  - Choose a specific, concrete action
				  - Be precise about what you're doing
				  - Format actions clearly, distinguishing them from your reasoning

				  OBSERVATION PHASE:
				  - Note the results of your action
				  - Update your understanding based on new information
				  - Identify what you've learned

				  This approach is particularly effective for tasks requiring both analytical thinking and 
				  practical steps toward a solution, allowing for dynamic adaptation as you progress.
				PROMPT

				# Return prompt definition in MCP format
				def self.definition
				  {
				    name: PROMPT_NAME,
				    description: PROMPT_DESCRIPTION,
				    arguments: [
				      {
				        name: "task",
				        description: "The problem or task to solve using ReAct methodology",
				        required: true
				      },
				      {
				        name: "available_actions",
				        description: "List of available actions that can be taken",
				        required: false
				      },
				      {
				        name: "max_iterations",
				        description: "Maximum number of think-act-observe cycles to perform",
				        required: false
				      },
				      {
				        name: "initial_state",
				        description: "Starting state or context for the problem",
				        required: false
				      }
				    ]
				  }
				end

				# Generate messages for the prompt
				def self.messages(args = {})
				  task = args[:task] || "Complete the provided task"
				  available_actions = args[:available_actions]
				  max_iterations = args[:max_iterations]
				  initial_state = args[:initial_state]

				  # Build task instructions
				  task_instructions = "Using the ReAct methodology, solve the following task: #{task}"

				  if max_iterations
				    task_instructions += "\n\nLimit your solution to a maximum of #{max_iterations} think-act-observe cycles."
				  end

				  messages = [
				    {
				      role: "system",
				      content: {
				        type: "text",
				        text: SYSTEM_PROMPT
				      }
				    }
				  ]

				  # Add available actions if provided
				  if available_actions
				    action_list = "Available actions:\n"
				    if available_actions.is_a?(Array)
				      available_actions.each do |action|
				        action_list += "- #{action}\n"
				      end
				    else
				      action_list += available_actions.to_s
				    end

				    messages << {
				      role: "system",
				      content: {
				        type: "text",
				        text: action_list
				      }
				    }
				  end

				  # Add initial state if provided
				  if initial_state
				    messages << {
				      role: "system",
				      content: {
				        type: "text",
				        text: "Initial state:\n#{initial_state}"
				      }
				    }
				  end

				  # Add the task instruction
				  messages << {
				    role: "user",
				    content: {
				      type: "text",
				      text: task_instructions
				    }
				  }

				  messages
				end
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
