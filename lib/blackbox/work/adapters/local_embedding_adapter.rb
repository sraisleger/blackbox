module Blackbox
	module Work
		module Adapters
			class LocalEmbeddingAdapter


				attr_reader :options

				def initialize(options = {})
				  @options = default_options.merge(options)
				end

				# Generate embeddings for a piece of text using local Ollama
				# @param text [String] The text to generate embeddings for
				# @param params [Hash] Additional parameters for the embedding generation
				# @return [Array<Float>] The embedding vector
				def embed(text, params = {})
				  # Merge params with options, with params taking precedence
				  merged_params = options.merge(params)

				  # Extract key parameters
				  model = merged_params[:model]
				  dimensions = merged_params[:dimensions]

				  # Prepare the embedding request
				  payload = {
				    model: model,
				    prompt: "Represent this for searching relevant passages: #{text}"
				  }

				  payload[:dimensions] = dimensions if dimensions.present?

				  # Use RubyLLM's embedding interface if available
				  if defined?(RubyLLM) && RubyLLM.respond_to?(:embedding)
				    embedding = RubyLLM.embedding
				    embedding.model = model if model.present?
				    result = embedding.embed(text)
				    result.embedding

				  # Use OllamaRuby gem if available
				  elsif defined?(OllamaRuby) && OllamaRuby.respond_to?(:embeddings)
				    client = OllamaRuby::Client.new
				    result = client.embeddings(model, text)
				    result["embedding"]

				  # Fallback to direct HTTP request if neither is available
				  else
				    require "uri"
				    require "net/http"
				    require "json"

				    uri = URI.parse("#{options[:base_url]}/api/embeddings")
				    http = Net::HTTP.new(uri.host, uri.port)
				    request = Net::HTTP::Post.new(uri.request_uri, "Content-Type" => "application/json")
				    request.body = payload.to_json

				    response = http.request(request)

				    if response.code == "200"
				      result = JSON.parse(response.body)
				      result["embedding"]
				    else
				      raise "Embedding generation failed: #{response.body}"
				    end
				  end
				end

				# Batch embedding for multiple texts
				# @param texts [Array<String>] Array of texts to generate embeddings for
				# @param params [Hash] Additional parameters for the embedding generation
				# @return [Array<Array<Float>>] Array of embedding vectors
				def batch_embed(texts, params = {})
				  texts.map { |text| embed(text, params) }
				end

				private

				def default_options
				  {
				    base_url: "http://localhost:11434",
				    model: "mxbai-embed-large",
				    dimensions: nil
				  }
				end
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
