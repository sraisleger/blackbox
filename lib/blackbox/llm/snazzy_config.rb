# frozen_string_literal: true

require 'snazzy'

module Blackbox
	module LLM
		# Snazzy (OpenRouter) configuration — builds a shared client with
		# retry policy and exposes a memoized SnazzyProvider.
		module SnazzyConfig
			PRIMARY_MODEL = ENV.fetch('BLACKBOX_PRIMARY_MODEL', 'nvidia/nemotron-3-ultra-550b-a55b:free')
			BACKUP_MODEL  = ENV.fetch('BLACKBOX_BACKUP_MODEL', 'z-ai/glm-5.2')

			class << self
				attr_reader :client

				def setup!
					@client = Snazzy::Client.new(
						api_key: ENV.fetch('OPENROUTER_API_KEY', nil),
						default_model: PRIMARY_MODEL,
						chat_retries: {
							max_attempts: 3,
							base_delay_ms: 500,
							max_delay_ms: 4000,
							exponential_backoff: true,
							jitter_ratio: 0.15,
							on: {
								zero_completion_tokens: true,
								empty_assistant_content: true,
								rate_limit: true,
								bad_gateway: true,
								internal_server_error: true,
								service_unavailable: true
							}
						}
					)
					@client
				end

				def provider
					@provider ||= Blackbox::LLM::SnazzyProvider.new(client: client || setup!)
				end
			end
		end

		# Backwards compatibility — old name kept as an alias.
		SavvyConfig = SnazzyConfig
	end
end

if ENV['OPENROUTER_API_KEY'] || ENV['OR_API_KEY']
	Blackbox::LLM::SnazzyConfig.setup!
	puts "✓ Snazzy configured (primary: #{Blackbox::LLM::SnazzyConfig::PRIMARY_MODEL}, backup: #{Blackbox::LLM::SnazzyConfig::BACKUP_MODEL})" if ENV['BLACKBOX_DEBUG']
else
	warn '⚠️  WARNING: No OPENROUTER_API_KEY set for Snazzy!'
end
