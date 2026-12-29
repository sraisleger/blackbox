module Blackbox
	module Work
		module Adapters
			class MercuryProviderAdapter


				attr_reader :options

				def initialize(options = {})
				  @options = default_options.merge(options)
				end

				def generate(prompt, params = {})
				  # Merge params with options, with params taking precedence
				  merged_params = options.merge(params)

				  # Extract key parameters
				  system_prompt = merged_params[:system_prompt]
				  temperature = merged_params[:temperature]
				  max_tokens = merged_params[:max_tokens]
				  fill_mode = merged_params[:fill_mode] || false
				  streaming = merged_params[:streaming] || false

				  # Set up message format
				  messages = []
				  messages << {role: "system", content: system_prompt} if system_prompt.present?
				  messages << {role: "user", content: prompt}

				  # Call the Mercury Provider
				  if defined?(Blackbox::Components::Providers::MercuryProvider)
				    provider = Blackbox::Components::Providers::MercuryProvider.new
				    response = if fill_mode
				      provider.fill_in(
				        prompt,
				        temperature: temperature,
				        max_tokens: max_tokens,
				        system_prompt: system_prompt
				      )
				    elsif streaming
				      provider.stream(
				        messages,
				        temperature: temperature,
				        max_tokens: max_tokens
				      )
				    else
				      provider.chat(
				        messages,
				        temperature: temperature,
				        max_tokens: max_tokens
				      )
				    end

				    # Return the response text
				    response.to_s
				  else
				    # Fallback to RubyLLM if Mercury is not available
				    Blackbox::Adapters::RubyLLMProviderAdapter.new(options).generate(prompt, params)
				  end
				end

				def chat(messages, params = {})
				  # Merge params with options, with params taking precedence
				  merged_params = options.merge(params)

				  # Extract key parameters
				  temperature = merged_params[:temperature]
				  max_tokens = merged_params[:max_tokens]
				  streaming = merged_params[:streaming] || false

				  # Call the Mercury Provider
				  if defined?(Blackbox::Components::Providers::MercuryProvider)
				    provider = Blackbox::Components::Providers::MercuryProvider.new
				    response = if streaming
				      provider.stream(
				        messages,
				        temperature: temperature,
				        max_tokens: max_tokens
				      )
				    else
				      provider.chat(
				        messages,
				        temperature: temperature,
				        max_tokens: max_tokens
				      )
				    end

				    # Return the response text
				    response.to_s
				  else
				    # Fallback to RubyLLM if Mercury is not available
				    Blackbox::Adapters::RubyLLMProviderAdapter.new(options).chat(messages, params)
				  end
				end

				private

				def default_options
				  {
				    system_prompt: "You are a helpful assistant.",
				    temperature: 0.7,
				    max_tokens: 2048,
				    fill_mode: false,
				    streaming: false
				  }
				end
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
