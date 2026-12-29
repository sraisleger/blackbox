module Blackbox
	module Components
		module Prompts
			class TreeOfThoughtsPrompt

				# Define the prompt name and description
				PROMPT_NAME = "tree-of-thoughts"
				PROMPT_DESCRIPTION = "Breaking down complex problems into smaller, manageable parts in a tree structure"

				# Define the system prompt content
				SYSTEM_PROMPT = <<~PROMPT
				  You will approach complex problems using a Tree of Thoughts methodology, where you:

				  1. First identify the main components or sub-problems within the larger task
				  2. Create a structured tree of thoughts, with each branch addressing a specific component
				  3. For each component:
				     a. Consider multiple possible approaches (breadth-first exploration)
				     b. Evaluate which approach is most promising
				     c. Explore that approach more deeply (depth-first exploration)
				  4. Maintain awareness of how components connect and influence each other
				  5. Synthesize insights from various branches to form a comprehensive solution

				  This approach excels at handling problems with multiple interdependent parts or when a step-by-step
				  linear approach might miss important relationships between components.
				PROMPT

				# Return prompt definition in MCP format
				def self.definition
				  {
				    name: PROMPT_NAME,
				    description: PROMPT_DESCRIPTION,
				    arguments: [
				      {
				        name: "problem",
				        description: "The complex problem to break down using tree of thoughts",
				        required: true
				      },
				      {
				        name: "max_branches",
				        description: "Maximum number of main branches to explore",
				        required: false
				      },
				      {
				        name: "max_depth",
				        description: "Maximum depth to explore within each branch",
				        required: false
				      },
				      {
				        name: "visual_tree",
				        description: "Whether to include a visual representation of the thought tree",
				        required: false
				      }
				    ]
				  }
				end

				# Generate messages for the prompt
				def self.messages(args = {})
				  problem = args[:problem] || "Solve the provided complex problem"
				  max_branches = args[:max_branches]
				  max_depth = args[:max_depth]
				  visual_tree = args[:visual_tree]

				  instructions = "Let's break down this complex problem into manageable parts and solve each one: #{problem}"

				  # Add constraints if provided
				  constraints = []
				  constraints << "Limit your exploration to #{max_branches} main branches" if max_branches
				  constraints << "Explore each branch to a maximum depth of #{max_depth} levels" if max_depth

				  if constraints.any?
				    instructions += "\n\nConstraints:\n" + constraints.join("\n")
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
				      role: "user",
				      content: {
				        type: "text",
				        text: instructions
				      }
				    }
				  ]

				  # Add visual tree instruction if requested
				  if visual_tree
				    messages << {
				      role: "system",
				      content: {
				        type: "text",
				        text: "Please include a visual representation of your thought tree using indentation or ASCII characters to show the structure."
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
