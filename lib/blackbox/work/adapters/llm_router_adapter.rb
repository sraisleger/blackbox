module Blackbox
	module Work
		module Adapters
			class LLMRouterAdapter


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
				  model = merged_params[:model]
				  max_tokens = merged_params[:max_tokens]
				  profile = merged_params[:profile] || :default

				  # Set up message format
				  messages = []
				  messages << {role: "system", content: system_prompt} if system_prompt.present?
				  messages << {role: "user", content: prompt}

				  # Call the LLMRouterService
				  response = ::LLMRouterService.invoke(
				    messages: messages,
				    model: model,
				    temperature: temperature,
				    max_tokens: max_tokens,
				    profile: profile,
				    streaming: merged_params[:streaming]
				  )

				  # Return the response text
				  response.to_s
				end

				def chat(messages, params = {})
				  # Merge params with options, with params taking precedence
				  merged_params = options.merge(params)

				  # Extract key parameters
				  model = merged_params[:model]
				  temperature = merged_params[:temperature]
				  max_tokens = merged_params[:max_tokens]
				  profile = merged_params[:profile] || :default

				  # Call the LLMRouterService
				  response = ::LLMRouterService.invoke(
				    messages: messages,
				    model: model,
				    temperature: temperature,
				    max_tokens: max_tokens,
				    profile: profile,
				    streaming: merged_params[:streaming]
				  )

				  # Return the response text
				  response.to_s
				end

				private

				def default_options
				  {
				    model: nil, # Let the router decide based on the profile
				    system_prompt: "You are a helpful assistant.",
				    temperature: 0.7,
				    max_tokens: 2048,
				    profile: :default,
				    streaming: false
				  }
				end
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
