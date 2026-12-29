module Blackbox
	module Components
		module Providers
			class Modality < Base

				# Define supported multimodal models
				SUPPORTED_MODELS = {
					vision: ["gpt-4o", "gpt-4-vision", "claude-3-opus", "gemini-pro-vision"],
					audio: ["whisper-1", "nova-2"],
					video: ["gemini-pro-vision"]
				}

				def initialize(modality: :vision, model: nil, api_key: nil, **options)
					@modality = modality.to_sym
					model = select_model_for_modality(@modality, model)

					super(model: model, api_key: api_key, **options)
					@backend_provider = create_backend_provider(model, api_key, options)
					@capabilities = [@modality]
				end

				# Process an input through the modality provider
				def process(input, options = {})
					case @modality
					when :vision
						process_vision(input, options)
					when :audio
						process_audio(input, options)
					when :video
						process_video(input, options)
					else
						failure("Unsupported modality: #{@modality}")
					end
				end

				# Process vision inputs (images)
				def process_vision(input, options = {})
					prompt = options[:prompt] || "Describe this image in detail."

					# Format messages with image content
					messages = [
						{ "role" => "user", "content" => [
							{ "type" => "text", "text" => prompt },
							{ "type" => "image_url", "image_url" => { "url" => input } }
						]}
					]

					@backend_provider.invoke(messages, **options)
				end

				# Process audio inputs
				def process_audio(input, options = {})
					case model
					when "whisper-1"
						require_with_gem_check("openai", "ruby-openai") do
							client = OpenAI::Client.new(access_token: api_key)
							response = client.audio.transcriptions(
								parameters: {
									model: model,
									file: input,
									response_format: options[:format] || "text"
								}
							)

							result(
								model: model,
								content: response["text"],
								input_tokens: 0, # Not provided by Whisper
								output_tokens: 0
							)
						end
					else
						failure("Unsupported audio model: #{model}")
					end
				end

				# Process video inputs
				def process_video(input, options = {})
					prompt = options[:prompt] || "Describe what's happening in this video."

					# Format messages with video content
					messages = [
						{ "role" => "user", "content" => [
							{ "type" => "text", "text" => prompt },
							{ "type" => "video_url", "video_url" => { "url" => input } }
						]}
					]

					@backend_provider.invoke(messages, **options)
				end

				# Check if this provider supports a specific capability
				def supports?(capability)
					@capabilities.include?(capability.to_sym)
				end

				private

				# Select appropriate model for the requested modality
				def select_model_for_modality(modality, model)
					return model if model && SUPPORTED_MODELS[modality]&.include?(model)

					# Default to first model for the modality
					default = SUPPORTED_MODELS[modality]&.first
					if !model.nil?
						warn "Warning: Model #{model} is not supported for modality #{modality}. Using #{default} instead."
					end
					default
				end

				# Create the appropriate backend provider based on the model
				def create_backend_provider(model, api_key, options)
					if model.start_with?("gpt-")
						require_with_gem_check("openai", "ruby-openai") do
							Providers::OpenAI.new(model: model, api_key: api_key, **options)
						end
					elsif model.start_with?("claude-")
						require_with_gem_check("anthropic", "anthropic") do
							Providers::Anthropic.new(model: model, api_key: api_key, **options)
						end
					elsif model.start_with?("gemini-")
						require_with_gem_check("gemini", "gemini-api") do
							Providers::Gemini.new(model: model, api_key: api_key, **options)
						end
					else
						raise "Unsupported model: #{model}"
					end
				end

				# Helper to require gems with error handling
				def require_with_gem_check(lib, gem_name, &block)
					begin
						require lib
						yield
					rescue LoadError
						raise "The #{gem_name} gem is required for the #{model} model. Please install it with: gem install #{gem_name}"
					end
				end
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
