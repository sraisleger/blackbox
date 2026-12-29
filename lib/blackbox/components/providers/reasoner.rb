module Blackbox
	module Components
		module Providers
			class Reasoner < OpenRouter

				# Define supported reasoning-specialized models
				SUPPORTED_MODELS = [
					"anthropic/claude-3-opus",
					"anthropic/claude-3-sonnet",
					"google/gemini-pro",
					"meta-llama/llama-3-70b-instruct",
					"mistralai/mixtral-8x7b-instruct"
				]

				def initialize(model: "anthropic/claude-3-opus", api_key: nil, **options)
					model = validate_model(model)
					super(model: model, api_key: api_key, **options)
					@capabilities = [:reasoning, :chain_of_thought, :step_by_step]
				end

				# Enhanced invoke method with reasoning-focused system message
				def invoke(messages, **args)
					# Add reasoning-focused system message if not already present
					unless messages.first&.dig("role") == "system"
						reasoning_message = {
							"role" => "system",
							"content" => args[:reasoning_prompt] || default_reasoning_prompt
						}
						messages = [reasoning_message] + messages
					end

					# Set reasoning-optimized parameters
					reasoning_args = {
						temperature: args[:temperature] || 0.1,
						max_tokens: args[:max_tokens] || 2048,
						top_p: args[:top_p] || 0.95
					}.merge(args)

					super(messages, **reasoning_args)
				end

				# Chain of thought reasoning with explicit steps
				def reason_step_by_step(query, context = "", **args)
					messages = [
						{
							"role" => "user",
							"content" => <<~PROMPT
								I need to reason step-by-step about the following question:

								QUESTION: #{query}

								#{context.empty? ? "" : "CONTEXT: #{context}\n\n"}

								Please think through this carefully and provide your reasoning steps explicitly, followed by a final answer.
							PROMPT
						}
					]

					invoke(messages, **args)
				end

				# Analyze a problem with multiple perspectives
				def analyze_perspectives(query, perspectives = ["pros", "cons"], **args)
					perspective_text = perspectives.join(", ")

					messages = [
						{
							"role" => "user",
							"content" => <<~PROMPT
								Please analyze the following from multiple perspectives (#{perspective_text}):

								#{query}

								For each perspective, provide detailed reasoning and analysis.
							PROMPT
						}
					]

					invoke(messages, **args)
				end

				# Check if this provider supports a specific capability
				def supports?(capability)
					@capabilities.include?(capability.to_sym)
				end

				private

				# Validate that the requested model is supported
				def validate_model(model)
					unless SUPPORTED_MODELS.include?(model)
						warn "Warning: Model #{model} is not in the list of supported reasoning models. Using anthropic/claude-3-opus instead."
						return "anthropic/claude-3-opus"
					end
					model
				end

				# Default system prompt for reasoning tasks
				def default_reasoning_prompt
					<<~PROMPT
						You are an expert reasoning assistant with exceptional analytical skills.
						When responding to queries:
						1. Break down complex problems into smaller, manageable components
						2. Consider multiple perspectives and possible interpretations
						3. Identify assumptions and evaluate their validity
						4. Draw logical conclusions based on available information
						5. Acknowledge uncertainty when present

						Provide clear, step-by-step reasoning that leads to well-justified conclusions.
					PROMPT
				end
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
