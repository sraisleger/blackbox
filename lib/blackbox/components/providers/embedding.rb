module Blackbox
	module Components
		module Providers
			class Embedding < Base

				# Define supported embedding models
				SUPPORTED_MODELS = {
					openai: ["text-embedding-ada-002", "text-embedding-3-small", "text-embedding-3-large"],
					cohere: ["embed-english-v3.0", "embed-multilingual-v3.0"],
					huggingface: ["sentence-transformers/all-mpnet-base-v2"]
				}

				# depends_on "ruby-openai", "cohere-ruby"

				def initialize(model: "text-embedding-3-small", provider: :openai, api_key: nil, **options)
					@provider_type = provider.to_sym
					model = validate_model(model, @provider_type)

					super(model: model, api_key: api_key, **options)
					@api_key = api_key || api_key_from_env
					@options = options
					@dimensions = options[:dimensions] || default_dimensions
					@capabilities = [:embeddings, :similarity, :clustering]
				end

				# Create embeddings for a single text or batch of texts
				def embed(text, options = {})
					texts = text.is_a?(Array) ? text : [text]
					normalize = options.fetch(:normalize, true)

					case @provider_type
					when :openai
						response = openai_client.embeddings(
							parameters: {
								model: model,
								input: texts,
								dimensions: options[:dimensions] || @dimensions
							}
						)

						embeddings = response["data"].map { |item| item["embedding"] }
						embeddings = normalize_embeddings(embeddings) if normalize

						result(
							model: model,
							content: text.is_a?(Array) ? embeddings : embeddings.first,
							input_tokens: response["usage"]["prompt_tokens"],
							output_tokens: 0
						)
					when :cohere
						response = cohere_client.embed(
							texts: texts,
							model: model,
							input_type: options[:input_type] || "search_document"
						)

						embeddings = response.body["embeddings"]
						embeddings = normalize_embeddings(embeddings) if normalize

						result(
							model: model,
							content: text.is_a?(Array) ? embeddings : embeddings.first,
							input_tokens: texts.join(" ").split.size, # Estimate
							output_tokens: 0
						)
					else
						raise "Unsupported provider type: #{@provider_type}"
					end
				end

				# Calculate cosine similarity between two embeddings
				def similarity(embedding1, embedding2)
					# Ensure embeddings are normalized
					e1 = normalize_vector(embedding1)
					e2 = normalize_vector(embedding2)

					# Calculate dot product for normalized vectors (equals cosine similarity)
					dot_product = 0
					e1.each_with_index do |value, index|
						dot_product += value * e2[index]
					end

					result(
						model: model,
						content: dot_product,
						input_tokens: 0,
						output_tokens: 0
					)
				end

				# Check if this provider supports a specific capability
				def supports?(capability)
					@capabilities.include?(capability.to_sym)
				end

				private

				# Validate that the requested model is supported for the provider
				def validate_model(model, provider)
					supported = SUPPORTED_MODELS[provider]
					return model if supported && supported.include?(model)

					# Fall back to default model for the provider
					default = SUPPORTED_MODELS[provider]&.first || SUPPORTED_MODELS[:openai].first
					warn "Warning: Model #{model} is not supported for provider #{provider}. Using #{default} instead."
					default
				end

				# Default dimensions based on model
				def default_dimensions
					case model
					when "text-embedding-3-small" then 1536
					when "text-embedding-3-large" then 3072
					when "text-embedding-ada-002" then 1536
					else 1536
					end
				end

				# Normalize a batch of embeddings
				def normalize_embeddings(embeddings)
					embeddings.map { |embedding| normalize_vector(embedding) }
				end

				# Normalize a single vector to unit length
				def normalize_vector(vector)
					magnitude = Math.sqrt(vector.map { |x| x**2 }.sum)
					return vector if magnitude.zero?
					vector.map { |x| x / magnitude }
				end

				# OpenAI client
				def openai_client
					@openai_client ||= begin
						require "openai"
						OpenAI::Client.new(access_token: @api_key)
					end
				end

				# Cohere client
				def cohere_client
					@cohere_client ||= begin
						require "cohere"
						Cohere::Client.new(api_key: @api_key)
					end
				end

				# Get API key from environment based on provider
				def api_key_from_env
					case @provider_type
					when :openai then ENV["OPENAI_API_KEY"]
					when :cohere then ENV["COHERE_API_KEY"]
					else ENV["OPENAI_API_KEY"] # Default fallback
					end
				end
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
