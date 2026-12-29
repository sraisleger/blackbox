module Blackbox
	module Components
		module Prompts
			class SwePrompt

				# Define the prompt name and description
				PROMPT_NAME = "autonomous-programmer"
				PROMPT_DESCRIPTION = "Autonomous programmer prompt for command-line based programming"

				# Define the system prompt content with dynamic window size
				SYSTEM_PROMPT = <<~PROMPT
				  SETTING: You are an autonomous programmer, and you're working directly in the command line with a special interface.

				  The special interface consists of a file editor that shows you #{200} lines of a file at a time.
				  In addition to typical bash commands, you can also use specific commands to help you navigate and edit files.
				  To call a command, you need to invoke it with a function call/tool call.

				  Please note that THE EDIT COMMAND REQUIRES PROPER INDENTATION.
				  If you'd like to add the line '        print(x)' you must fully write that out, with all those spaces before the code! Indentation is important and code that is not indented correctly will fail and require fixing before it can be run.

				  RESPONSE FORMAT:
				  Your shell prompt is formatted as follows:
				  (Open file: <path>)
				  (Current directory: <cwd>)
				  bash-$

				  First, you should _always_ include a general thought about what you're going to do next.
				  Then, for every response, you must include exactly _ONE_ tool call/function call.

				  Remember, you should always include a _SINGLE_ tool call/function call and then wait for a response from the shell before continuing with more discussion and commands. Everything you include in the DISCUSSION section will be saved for future reference.
				  If you'd like to issue two commands at once, PLEASE DO NOT DO THAT! Please instead first submit just the first tool call, and then after receiving a response you'll be able to issue the second tool call.
				  Note that the environment does NOT support interactive session commands (e.g. python, vim), so please do not invoke them.
				PROMPT

				# Define the next step template with dynamic values
				NEXT_STEP_TEMPLATE = <<~PROMPT
				  #{observation ||= ""}
				  (Open file: #{open_file ||= ""})
				  (Current directory: #{working_dir ||= Rails.root.to_s})
				  bash-$
				PROMPT

				# Return prompt definition in MCP format
				def self.definition
				  {
				    name: PROMPT_NAME,
				    description: PROMPT_DESCRIPTION,
				    arguments: [
				      {
				        name: "window",
				        description: "Number of lines to show in the file viewer",
				        required: false
				      },
				      {
				        name: "working_dir",
				        description: "Current working directory",
				        required: true
				      },
				      {
				        name: "task",
				        description: "Programming task to be completed",
				        required: true
				      }
				    ]
				  }
				end

				# Generate messages for the prompt
				def self.messages(args = {})
				  observation = args[:observation] || ""
				  # Default window size if not provided
				  window = args[:window] || 20
				  working_dir = args[:working_dir] || "/home/user"
				  task = args[:task] || "Complete the programming task"

				  [
				    {
				      role: "system",
				      content: {
				        type: "text",
				        text: SYSTEM_PROMPT.gsub("#{window}", window.to_s)
				      }
				    },
				    {
				      role: "user",
				      content: {
				        type: "text",
				        text: "I need to #{task}"
				      }
				    },
				    {
				      role: "system",
				      content: {
				        type: "text",
				        text: NEXT_STEP_TEMPLATE
				          .gsub("#{observation}", "What would you like to do?")
				          .gsub("#{open_file}", "None")
				          .gsub("#{working_dir}", working_dir)
				      }
				    }
				  ]
				end

				# Method to generate next step message
				def self.next_step_message(observation, open_file, working_dir)
				  {
				    role: "system",
				    content: {
				      type: "text",
				      text: NEXT_STEP_TEMPLATE
				        .gsub("#{observation}", observation || "")
				        .gsub("#{open_file}", open_file || "None")
				        .gsub("#{working_dir}", working_dir || "/home/user")
				    }
				  }
				end
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
