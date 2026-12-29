module Blackbox
	module Components
		module Prompts
			class SelfConsistencyPrompt

				# Define the prompt name and description
				PROMPT_NAME = "self-consistency"
				PROMPT_DESCRIPTION = "Generate multiple solutions to the same problem and compare them for accuracy"

				# Define the system prompt content
				SYSTEM_PROMPT = <<~PROMPT
				  You will solve problems using a Self-Consistency approach, where you:

				  1. Generate multiple independent solutions to the same problem
				  2. Use different reasoning paths for each solution
				  3. Compare and analyze the different solutions
				  4. Identify points of agreement and disagreement
				  5. Evaluate the strengths and weaknesses of each approach
				  6. Synthesize a final answer that incorporates the best insights

				  This approach improves accuracy by leveraging the wisdom of multiple perspectives and
				  is particularly useful for problems that might have multiple valid approaches or
				  where a single reasoning path could lead to errors.
				PROMPT

				# Return prompt definition in MCP format
				def self.definition
				  {
				    name: PROMPT_NAME,
				    description: PROMPT_DESCRIPTION,
				    arguments: [
				      {
				        name: "problem",
				        description: "The problem to solve with multiple approaches",
				        required: true
				      },
				      {
				        name: "num_solutions",
				        description: "Number of different solutions to generate",
				        required: false
				      },
				      {
				        name: "solution_methods",
				        description: "Specific methods or approaches to use for different solutions",
				        required: false
				      }
				    ]
				  }
				end

				# Generate messages for the prompt
				def self.messages(args = {})
				  problem = args[:problem] || "Solve the provided problem"
				  num_solutions = args[:num_solutions] || 3
				  solution_methods = args[:solution_methods]

				  instructions = "Please generate #{num_solutions} different solutions to this problem, then compare them to determine the most accurate answer: #{problem}"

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

				  # Add specific solution methods if provided
				  if solution_methods
				    method_text = if solution_methods.is_a?(Array)
				      "Consider using the following approaches for your different solutions:\n" + 
				      solution_methods.map.with_index { |method, i| "Solution #{i+1}: #{method}" }.join("\n")
				    else
				      "Consider using these different approaches: #{solution_methods}"
				    end

				    messages.insert(1, {
				      role: "system",
				      content: {
				        type: "text",
				        text: method_text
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
