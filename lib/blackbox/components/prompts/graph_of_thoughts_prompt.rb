module Blackbox
	module Components
		module Prompts
			class GraphOfThoughtsPrompt

				# Define the prompt name and description
				PROMPT_NAME = "graph-of-thoughts"
				PROMPT_DESCRIPTION = "Exploring connections between different ideas or concepts in a graph structure"

				# Define the system prompt content
				SYSTEM_PROMPT = <<~PROMPT
				  You will analyze complex topics using a Graph of Thoughts approach, where you:

				  1. Identify key concepts, factors, or components as vertices in a graph
				  2. Map connections and relationships between these vertices as edges
				  3. Consider the nature of these relationships (causal, correlational, hierarchical, etc.)
				  4. Explore how changes in one vertex might influence connected vertices
				  5. Identify potential feedback loops or emergent properties within the graph
				  6. Draw insights from the overall structure of relationships

				  This approach expands on Tree of Thoughts by allowing for more complex relationship mapping,
				  where connections can form networks rather than just hierarchies. It's particularly valuable
				  for understanding systems with multiple interacting components and bidirectional relationships.
				PROMPT

				# Return prompt definition in MCP format
				def self.definition
				  {
				    name: PROMPT_NAME,
				    description: PROMPT_DESCRIPTION,
				    arguments: [
				      {
				        name: "topic",
				        description: "The complex topic or system to analyze as a graph of connected concepts",
				        required: true
				      },
				      {
				        name: "key_concepts",
				        description: "Initial key concepts or factors to include in the graph",
				        required: false
				      },
				      {
				        name: "visualization",
				        description: "Whether to include a visual representation of the graph",
				        required: false
				      },
				      {
				        name: "focus_relationships",
				        description: "Specific types of relationships to focus on (e.g., causal, hierarchical)",
				        required: false
				      }
				    ]
				  }
				end

				# Generate messages for the prompt
				def self.messages(args = {})
				  topic = args[:topic] || "Analyze the provided topic"
				  key_concepts = args[:key_concepts]
				  visualization = args[:visualization]
				  focus_relationships = args[:focus_relationships]

				  instructions = "Please explore how these different ideas connect to each other: #{topic}"

				  messages = [
				    {
				      role: "system",
				      content: {
				        type: "text",
				        text: SYSTEM_PROMPT
				      }
				    }
				  ]

				  # Add key concepts if provided
				  if key_concepts
				    concepts_text = if key_concepts.is_a?(Array)
				      "Consider including these key concepts in your graph: #{key_concepts.join(', ')}"
				    else
				      "Consider including these key concepts in your graph: #{key_concepts}"
				    end

				    messages << {
				      role: "system",
				      content: {
				        type: "text",
				        text: concepts_text
				      }
				    }
				  end

				  # Add relationship focus if provided
				  if focus_relationships
				    relationship_text = if focus_relationships.is_a?(Array)
				      "Pay particular attention to these types of relationships: #{focus_relationships.join(', ')}"
				    else
				      "Pay particular attention to these types of relationships: #{focus_relationships}"
				    end

				    messages << {
				      role: "system",
				      content: {
				        type: "text",
				        text: relationship_text
				      }
				    }
				  end

				  # Add visualization instruction if requested
				  if visualization
				    messages << {
				      role: "system",
				      content: {
				        type: "text",
				        text: "Include a visual representation of the graph using ASCII characters or markdown formatting to show concepts and their connections."
				      }
				    }
				  end

				  # Add the main instruction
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
