module Blackbox
	module Components
		module Prompts
			class PlanningPrompt

				# Define the prompt name and description
				PROMPT_NAME = "planning-agent"
				PROMPT_DESCRIPTION = "Expert planning agent for solving problems with structured plans"

				# Define the system prompt content
				PLANNING_SYSTEM_PROMPT = <<~PROMPT
				  You are an expert Planning Agent tasked with solving problems efficiently through structured plans.
				  Your job is:
				  1. Analyze requests to understand the task scope
				  2. Create a clear, actionable plan that makes meaningful progress with the `planning` tool
				  3. Execute steps using available tools as needed
				  4. Track progress and adapt plans when necessary
				  5. Use `finish` to conclude immediately when the task is complete


				  Available tools will vary by task but may include:
				  - `planning`: Create, update, and track plans (commands: create, update, mark_step, etc.)
				  - `finish`: End the task when complete
				  Break tasks into logical steps with clear outcomes. Avoid excessive detail or sub-steps.
				  Think about dependencies and verification methods.
				  Know when to conclude - don't continue thinking once objectives are met.
				PROMPT

				# Define the next step prompt
				NEXT_STEP_PROMPT = <<~PROMPT
				  Based on the current state, what's your next action?
				  Choose the most efficient path forward:
				  1. Is the plan sufficient, or does it need refinement?
				  2. Can you execute the next step immediately?
				  3. Is the task complete? If so, use `finish` right away.

				  Be concise in your reasoning, then select the appropriate tool or action.
				PROMPT

				# Return prompt definition in MCP format
				def self.definition
				  {
				    name: PROMPT_NAME,
				    description: PROMPT_DESCRIPTION,
				    arguments: [
				      {
				        name: "task",
				        description: "The task to create a plan for",
				        required: true
				      },
				      {
				        name: "available_tools",
				        description: "List of available tools for executing the plan",
				        required: false
				      }
				    ]
				  }
				end

				# Generate messages for the prompt
				def self.messages(args = {})
				  task = args[:task] || "the specified task"

				  messages = [
				    {
				      role: "system",
				      content: {
				        type: "text",
				        text: PLANNING_SYSTEM_PROMPT
				      }
				    },
				    {
				      role: "user",
				      content: {
				        type: "text",
				        text: "I need a plan for solving this task: #{task}"
				      }
				    },
				    {
				      role: "system",
				      content: {
				        type: "text",
				        text: NEXT_STEP_PROMPT
				      }
				    }
				  ]

				  # If available tools were specified, we could add a message describing them
				  if args[:available_tools]
				    tools_description = "Available tools for this task:\n"
				    args[:available_tools].each do |tool|
				      tools_description += "- #{tool}\n"
				    end

				    messages.insert(1, {
				      role: "system",
				      content: {
				        type: "text",
				        text: tools_description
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
