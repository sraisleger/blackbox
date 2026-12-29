module Blackbox
	module Components
		module Endpoints
			class LLM < Base

				# infuse :llm_provider, from: LLMProviders::BaseProvider # Dependency injection

				def setup
					# Add standard LLM capabilities
					add_capability(:complete)
					add_capability(:chat)
					add_capability(:embed)
				end

				# Handle completion requests
				def complete(prompt, options = {})
					provider = options[:provider] || llm_provider
					return failure("No LLM provider available") unless provider

					# Forward to the actual provider
					provider.complete(prompt, options)
				end

				# Handle chat requests
				def chat(messages, options = {})
					provider = options[:provider] || llm_provider
					return failure("No LLM provider available") unless provider

					# Forward to the actual provider
					provider.chat(messages, options)
				end

				# Handle embedding requests
				def embed(text, options = {})
					provider = options[:provider] || llm_provider
					return failure("No LLM provider available") unless provider

					# Forward to the actual provider
					provider.embed(text, options)
				end

				# Receive message specially formatted for LLM operations
				def receive_message(message, from: nil, options: {})
					# Extract operation type from message
					operation = message[:operation] || :chat

					case operation.to_sym
					when :complete
						complete(message[:prompt], options.merge(message[:options] || {}))
					when :chat
						chat(message[:messages], options.merge(message[:options] || {}))
					when :embed
						embed(message[:text], options.merge(message[:options] || {}))
					else
						failure("Unknown LLM operation: #{operation}")
					end
				end
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
