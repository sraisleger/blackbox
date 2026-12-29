module Blackbox
	module Components
		module Engines
			class ReasonEngine < BaseEngine

				def initialize(context: {}, options: {})
					super
					@structured_output = options[:structured_output]
					@reasoning_prompt = options[:reasoning_prompt] || "Think through this step by step:"
				end

				# Process input using a simple reasoning approach
				def process(input, context: {})
					merged_context = @context.merge(context)

					# Format the prompt with reasoning instructions
					prompt = format_reasoning_prompt(input, merged_context)

					# Get response from provider
					response = get_response(prompt, merged_context)

					# If structured output is requested, parse the response
					if @structured_output
						parse_structured_response(response)
					else
						response
					end
				end

				# Execute a single step
				def step(input, context: {})
					# ReasonEngine doesn't have multiple steps, so this just performs the full process
					process(input, context: context)
				end

				private

				# Format the prompt to encourage step-by-step reasoning
				def format_reasoning_prompt(input, context)
					messages = []

					# Add system prompt if available
					if context[:system_prompt]
						messages << { role: 'system', content: context[:system_prompt] }
					else
						# Default system prompt that encourages reasoning
						messages << { 
							role: 'system', 
							content: "You are a rational assistant that thinks carefully about questions before answering. #{@reasoning_prompt}"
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

				# Parse a structured response (e.g., JSON, YAML) from the text
				def parse_structured_response(response)
					if @structured_output == :json
						begin
							JSON.parse(extract_json(response))
						rescue JSON::ParserError
							# If JSON parsing fails, return the raw response
							{ error: "Failed to parse JSON response", response: response }
						end
					elsif @structured_output == :yaml
						begin
							YAML.safe_load(extract_yaml(response))
						rescue => e
							# If YAML parsing fails, return the raw response
							{ error: "Failed to parse YAML response", response: response }
						end
					else
						# For other formats, return the raw response
						response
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
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
