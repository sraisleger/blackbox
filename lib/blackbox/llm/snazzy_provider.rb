# frozen_string_literal: true

module Blackbox
	module LLM
		# OpenRouter provider backed by Snazzy (fork of savvy_openrouter with
		# integrated Rez/LLMKit/SmartMessage features). Same call surface:
		# client.chat.completions(model:, messages:) / completions_stream.
		class SnazzyProvider
			PRIMARY_MODEL = ENV.fetch('BLACKBOX_PRIMARY_MODEL', 'z-ai/glm-5.2')
			BACKUP_MODEL  = ENV.fetch('BLACKBOX_BACKUP_MODEL', 'nvidia/nemotron-3-ultra-550b-a55b:free')

			attr_reader :model, :client, :options

			def initialize(model: nil, client: nil, **options)
				@model = model || PRIMARY_MODEL
				@client = client || default_client
				@options = options
				@backup_enabled = true
			end

			def chat(messages:, **opts)
				system_content = nil
				user_messages = messages

				if messages.is_a?(Array)
					system_msg = messages.find { |m| m[:role] == 'system' }
					if system_msg
						system_content = system_msg[:content]
						user_messages = messages.reject { |m| m[:role] == 'system' }
					end
				else
					user_messages = [{ role: 'user', content: messages.to_s }]
				end

				formatted = user_messages.map { |m| { role: m[:role].to_s, content: m[:content].to_s } }
				formatted.unshift({ role: 'system', content: system_content }) if system_content

				begin
					response = @client.chat.completions(
						model: @model,
						messages: formatted,
						**opts
					)
					content = extract_content(response)
					return content if content && !content.strip.empty?

					raise 'Empty response from primary model'
				rescue => e
					warn "[SnazzyProvider] Primary model #{@model} failed: #{e.message}" if ENV['BLACKBOX_DEBUG']
					return try_backup(formatted, opts) if @backup_enabled
					raise
				end
			end

			def stream(messages:, **opts, &block)
				system_content = nil
				user_messages = messages

				if messages.is_a?(Array)
					system_msg = messages.find { |m| m[:role] == 'system' }
					if system_msg
						system_content = system_msg[:content]
						user_messages = messages.reject { |m| m[:role] == 'system' }
					end
				else
					user_messages = [{ role: 'user', content: messages.to_s }]
				end

				formatted = user_messages.map { |m| { role: m[:role].to_s, content: m[:content].to_s } }
				formatted.unshift({ role: 'system', content: system_content }) if system_content

				content = String.new
				@client.chat.completions_stream(model: @model, messages: formatted, **opts) do |data_json|
					chunk = JSON.parse(data_json) rescue {}
					delta = chunk.dig('choices', 0, 'delta', 'content')
					if delta
						content << delta
						yield delta if block_given?
					end
				end
				content
			end

			def self.default
				new
			end

			def self.primary
				new(model: PRIMARY_MODEL)
			end

			def self.backup
				new(model: BACKUP_MODEL)
			end

			private

			def default_client
				require 'snazzy'
				Snazzy::Client.new(
					api_key: ENV.fetch('OPENROUTER_API_KEY', nil),
					default_model: PRIMARY_MODEL
				)
			end

			def try_backup(messages, opts)
				warn "[SnazzyProvider] Falling back to #{BACKUP_MODEL}" if ENV['BLACKBOX_DEBUG']
				@backup_enabled = false

				response = @client.chat.completions(
					model: BACKUP_MODEL,
					messages: messages,
					**opts
				)
				extract_content(response)
			rescue => e
				warn "[SnazzyProvider] Backup model also failed: #{e.message}" if ENV['BLACKBOX_DEBUG']
				raise
			end

			def extract_content(response)
				return response if response.is_a?(String)

				if response.is_a?(Hash)
					choices = response[:choices] || response['choices']
					return choices&.first&.dig(:message, :content) ||
					       choices&.first&.dig('message', 'content') ||
					       response[:content] || response['content']
				end

				response.to_s
			end
		end

		# Backwards compatibility — old name kept as an alias.
		SavvyProvider = SnazzyProvider
	end
end
