module Blackbox
	module Components
		module Providers
			class RubyLLM

				attr_reader :model, :options

				def initialize(model: nil, **options)
					@model = model || default_model
					@options = options
					@chat = nil
				end

				def chat
					@chat ||= RubyLLM.chat(model: @model)
				end

				def ask(prompt, **params)
					ensure_chat

					response = chat.ask(prompt, **prepare_params(params))

					if response.respond_to?(:content)
						response.content
					else
						response.to_s
					end
				rescue => e
					Rails.logger.error "RubyLLM error: #{e.message}"
					"Error communicating with LLM provider: #{e.message}"
				end

				def stream(prompt, **params, &block)
					ensure_chat

					begin
						chat.ask(prompt, **prepare_params(params)) do |chunk|
							if chunk.respond_to?(:content) && chunk.content
								yield chunk.content
							elsif chunk.is_a?(String)
								yield chunk
							end
						end
					rescue => e
						Rails.logger.error "RubyLLM streaming error: #{e.message}"
						yield "Error during streaming: #{e.message}"
					end
				end

				def embed(text, **params)
					embedding = RubyLLM.embed(text, **params)
					embedding.vectors
				rescue => e
					Rails.logger.error "RubyLLM embedding error: #{e.message}"
					nil
				end

				def paint(prompt, **params)
					image = RubyLLM.paint(prompt, **params)
					{
						url: image.url,
						b64_json: image.respond_to?(:b64_json) ? image.b64_json : nil,
						prompt: prompt
					}
				rescue => e
					Rails.logger.error "RubyLLM image generation error: #{e.message}"
					{ error: e.message, prompt: prompt }
				end

				private

				def ensure_chat
					@chat ||= RubyLLM.chat(model: @model)
				end

				def default_model
					# Try to get default model from various sources
					if defined?(Rails) && Rails.application.respond_to?(:config) && Rails.application.config.respond_to?(:default_model)
						Rails.application.config.default_model
					elsif defined?(RubyLLM) && RubyLLM.respond_to?(:configuration) && RubyLLM.configuration.respond_to?(:default_model)
						RubyLLM.configuration.default_model
					else
						"gpt-4o" # Fallback to a reasonable default
					end
				end

				def prepare_params(params)
					# Convert parameters from our format to RubyLLM's format
					result = params.dup

					# Handle temperature mapping if needed
					if result[:temperature] && result[:temperature].is_a?(Numeric)
						# Ensure temperature is within RubyLLM's expected range
						result[:temperature] = [0.0, [2.0, result[:temperature]].min].max
					end

					# Handle max tokens
					if result[:max_tokens].nil? && result[:max_length]
						result[:max_tokens] = result.delete(:max_length)
					end

					# Remove any params not supported by RubyLLM
					result.delete(:silent) # This parameter was causing errors

					result
				end
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
