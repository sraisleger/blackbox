module Blackbox
	module Components
		module Engines
			class PlanEngine < BaseEngine

				def initialize(context: {}, options: {})
					super
					@max_steps = options[:max_steps] || 10
					@structured_output = options[:structured_output] || :json
					@plan_schema = options[:plan_schema] || default_plan_schema
				end

				# Process input by generating a structured plan
				def process(input, context: {})
					merged_context = @context.merge(context)

					# Format the prompt to encourage planning
					prompt = format_planning_prompt(input, merged_context)

					# Get response from provider
					response = get_response(prompt, merged_context)

					# Parse the plan from the response
					plan = parse_plan(response)

					# If validation is enabled, validate the plan
					if options[:validate_plan]
						validate_plan(plan, input, merged_context)
					else
						plan
					end
				end

				# Execute a single step (for PlanEngine, this is the whole planning process)
				def step(input, context: {})
					process(input, context)
				end

				private

				# Format the prompt to encourage planning
				def format_planning_prompt(input, context)
					messages = []

					# Add system prompt if available
					if context[:system_prompt]
						messages << { role: 'system', content: context[:system_prompt] }
					else
						# Default system prompt that encourages planning
						messages << { 
							role: 'system', 
							content: "You are a strategic planner that breaks problems down into clear, actionable steps. " +
								"Generate a detailed plan with up to #{@max_steps} steps to solve the given problem. " +
								"Your response should be a #{@structured_output} object with the following structure: " +
								plan_schema_description
						}
					end

					# Add any conversation history from the context
					if context[:history]
						messages.concat(context[:history])
					end

					# Add the input as a user message
					messages << { role: 'user', content: input }

					messages
				end

				# Get response from the provider
				def get_response(prompt, context)
					if context[:provider]
						context[:provider].complete(prompt)
					else
						# If no provider is available, return a placeholder
						"[No LLM provider available to generate a response]"
					end
				end

				# Parse the plan from the response
				def parse_plan(response)
					case @structured_output
					when :json
						parse_json_plan(response)
					when :yaml
						parse_yaml_plan(response)
					else
						# For other formats, return the raw response
						{ title: "Unstructured Plan", steps: [{ description: response }] }
					end
				end

				# Parse a JSON plan from the response
				def parse_json_plan(response)
					json_content = extract_json(response)
					begin
						parsed_plan = JSON.parse(json_content)
						normalize_plan(parsed_plan)
					rescue JSON::ParserError => e
						# If JSON parsing fails, return a basic plan with the error
						{
							title: "JSON Parsing Error",
							error: e.message,
							raw_response: response,
							steps: []
						}
					end
				end

				# Parse a YAML plan from the response
				def parse_yaml_plan(response)
					yaml_content = extract_yaml(response)
					begin
						parsed_plan = YAML.safe_load(yaml_content)
						normalize_plan(parsed_plan)
					rescue => e
						# If YAML parsing fails, return a basic plan with the error
						{
							title: "YAML Parsing Error",
							error: e.message,
							raw_response: response,
							steps: []
						}
					end
				end

				# Extract JSON from a text response
				def extract_json(response)
					# Look for JSON content between triple backticks
					if response =~ /```json\s*(.+?)```/m
						$1.strip
					# Look for JSON content between single backticks
					elsif response =~ /`({.+?})`/m
						$1.strip
					# Assume the whole response is JSON
					else
						response
					end
				end

				# Extract YAML from a text response
				def extract_yaml(response)
					# Look for YAML content between triple backticks
					if response =~ /```yaml\s*(.+?)```/m
						$1.strip
					# Look for YAML content between single backticks
					elsif response =~ /`(---\s*.+?)`/m
						$1.strip
					# Assume the whole response is YAML
					else
						response
					end
				end

				# Normalize the plan structure to ensure it conforms to the expected format
				def normalize_plan(plan)
					normalized = {}

					# Extract the title
					normalized[:title] = plan["title"] || plan[:title] || "Untitled Plan"

					# Extract the steps
					steps = plan["steps"] || plan[:steps] || []
					normalized[:steps] = steps.map.with_index do |step, index|
						normalize_step(step, index + 1)
					end

					# Extract any additional metadata
					normalized[:metadata] = {}
					plan.each do |key, value|
						next if ["title", "steps"].include?(key.to_s)
						normalized[:metadata][key.to_sym] = value
					end

					normalized
				end

				# Normalize a step to ensure it conforms to the expected format
				def normalize_step(step, position)
					normalized = {}

					case step
					when String
						# If the step is a string, use it as the description
						normalized[:position] = position
						normalized[:description] = step
					when Hash
						# If the step is a hash, extract the fields
						normalized[:position] = step["position"] || step[:position] || position
						normalized[:description] = step["description"] || step[:description] || "Step #{position}"

						# Extract any additional fields
						step.each do |key, value|
							next if ["position", "description"].include?(key.to_s)
							normalized[key.to_sym] = value
						end
					else
						# If the step is something else, use a default
						normalized[:position] = position
						normalized[:description] = "Step #{position}"
					end

					normalized
				end

				# Validate the plan against the schema
				def validate_plan(plan, input, context)
					# This would be implemented with a schema validation library
					# For now, we just return the plan
					plan
				end

				# Default plan schema
				def default_plan_schema
					{
						title: "string",
						steps: [
							{
								position: "integer",
								description: "string",
								expected_outcome: "string",
								resources_needed: "array",
								dependencies: "array",
								estimated_time: "string"
							}
						],
						metadata: {
							total_steps: "integer",
							estimated_completion_time: "string",
							difficulty: "string",
							prerequisites: "array"
						}
					}
				end

				# Generate a human-readable description of the plan schema
				def plan_schema_description
					<<~SCHEMA
						{
							"title": "The title of the plan",
							"steps": [
								{
									"position": 1,
									"description": "Detailed description of what to do in this step",
									"expected_outcome": "What should be achieved after this step",
									"resources_needed": ["Any resources required for this step"],
									"dependencies": ["Any steps that must be completed before this one"],
									"estimated_time": "How long this step is expected to take"
								},
								... (additional steps)
							],
							"metadata": {
								"total_steps": "The total number of steps in the plan",
								"estimated_completion_time": "Total estimated time to complete the plan",
								"difficulty": "Easy/Medium/Hard",
								"prerequisites": ["Any prerequisites needed before starting the plan"]
							}
						}
					SCHEMA
				end
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
