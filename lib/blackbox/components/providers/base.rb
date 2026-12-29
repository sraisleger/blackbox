module Blackbox
	module Components
		module Providers
			class Base

				# include Capabilities::Dependable if defined?(Capabilities::Dependable)
				# include Blackbox::Components::Behavioral if defined?(Blackbox::Components::Behavioral)

				ENV_KEY = "API_KEY" # Override in subclasses

				attr_reader :model, :api_key, :options, :capabilities, :last_request 

				def initialize(model: nil, api_key: nil, **options)
					@model = model
					@api_key = api_key || api_key_from_env
					@options = options
					@capabilities = [:chat] # Override in subclasses with supported capabilities
					@last_request = ''
					super() if defined?(Capabilities::Dependable)
				end

				# Primary methods - implement in subclasses

				# Invoke the model with a chat-style message array
				def invoke(messages, **params)
					@last_request = messages
					raise NotImplementedError, "#{self.class} must implement #invoke"
				end

				# Stream responses from the model with chat-style message array
				def stream(messages, **params, &block)
					raise UnsupportedCapabilityError, "#{self.class} does not support streaming"
				end

				# Generate embeddings for the provided text
				def embed(text, **params)
					raise UnsupportedCapabilityError, "#{self.class} does not support embeddings"
				end

				# Generate images from a text prompt
				def paint(prompt, **params)
					raise UnsupportedCapabilityError, "#{self.class} does not support image generation"
				end

				# Simple chat interface - uses invoke internally
				def ask(prompt, **params)
					messages = [{role: "user", content: prompt.to_s}]
					response = invoke(messages, **params)
					response.is_a?(Response) ? response : Response.new(content: response.to_s)
				end

				# Utility methods
				# Check if this provider supports a specific capability
				def supports?(capability)
					@capabilities.include?(capability.to_sym)
				end

				protected

				# Get API key from environment variable
				def api_key_from_env
					return nil unless defined?(self.class::ENV_KEY)

					ENV.fetch(self.class::ENV_KEY.to_s) do
						raise APIKeyNotFoundError, "API key not found. Set #{self.class::ENV_KEY} in environment."
					end
				end

				# Create standardized response object
				def create_response(content:, model: @model, input_tokens: nil, output_tokens: nil, raw: nil, metadata: {})
					Response.new(
						content: content,
						model: model,
						input_tokens: input_tokens,
						output_tokens: output_tokens,
						raw: raw,
						metadata: metadata)
				end
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
