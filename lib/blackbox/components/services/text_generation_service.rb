module Blackbox
	module Components
		module Services
			class TextGenerationService

				def self.generate(prompt:, system_prompt: nil, model: nil, max_tokens: 1000, temperature: 0.7, websim_id: nil)
				  # Default to OpenRouter provider if not specified
				  provider = resolve_provider(model)

				  # Generate the text
				  result = provider.generate_text(
				    prompt: prompt,
				    system_prompt: system_prompt,
				    max_tokens: max_tokens,
				    temperature: temperature
				  )

				  # Track usage if websim_id is provided
				  if websim_id.present?
				    tracking_id = track_usage(
				      websim_id: websim_id,
				      prompt: prompt,
				      system_prompt: system_prompt,
				      model: model,
				      tokens: result.tokens
				    )
				    result.tracking_id = tracking_id
				  end

				  result
				end

				private

				def self.resolve_provider(model)
				  # Determine which provider to use based on the model
				  # Default to OpenRouter for general text generation
				  if model.present?
				    if model.start_with?('gpt-')
				      Blackbox::Components::Providers::OpenAIProvider.new
				    elsif model.start_with?('claude-')
				      Blackbox::Components::Providers::AnthropicProvider.new
				    elsif model.start_with?('gemini-')
				      Blackbox::Components::Providers::GeminiProvider.new
				    else
				      Blackbox::Components::Providers::OpenRouterProvider.new
				    end
				  else
				    Blackbox::Components::Providers::OpenRouterProvider.new
				  end
				end

				def self.track_usage(websim_id:, prompt:, system_prompt:, model:, tokens:)
				  usage = Maitrx::WebsimAiUsage.create!(
				    websim_id: websim_id,
				    prompt: prompt,
				    system_prompt: system_prompt,
				    model: model,
				    tokens: tokens,
				    timestamp: Time.current
				  )

				  usage.id
				end
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
