module Blackbox
	module Components
		module Providers
			class LLM

				attr_reader :model, :options

				def initialize(model: nil, **options)
				    @model = model
				    @options = options
				    @default_params = {
				        temperature: options[:temperature] || 0.7,
				        max_tokens: options[:max_tokens],
				        top_p: options[:top_p] || 1.0,
				        frequency_penalty: options[:frequency_penalty] || 0,
				        presence_penalty: options[:presence_penalty] || 0
				    }.compact
				    setup
				end

				# Complete a prompt and return the response
				def complete(messages, **params)
				    raise NotImplementedError, "Subclasses must implement #complete"
				end

				# Stream a response for a prompt
				def stream(messages, **params, &block)
				    raise NotImplementedError, "Subclasses must implement #stream or use the fallback implementation"
				end

				# Generate embeddings for a text
				def embed(text, **params)
				    raise NotImplementedError, "This provider does not support embeddings"
				end

				# Check if streaming is supported
				def supports_streaming?
				    false
				end

				# Check if embeddings are supported
				def supports_embeddings?
				    false
				end

				# Get the provider name
				def name
				    self.class.name.demodulize.underscore.sub(/_provider$/, '')
				end

				private

				# Setup the provider
				def setup
				    # Subclasses can override this to perform additional setup
				end

				# Merge default parameters with provided parameters
				def merge_params(params)
				    @default_params.merge(params)
				end

				# Format messages for sending to the LLM
				def format_messages(messages)
				    # Default implementation handles arrays of role/content hashes
				    # Subclasses may need to override for different API formats
				    messages
				end

				# Handle errors from the LLM API
				def handle_error(error)
				    # Default implementation just raises the error
				    raise error
				end
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
