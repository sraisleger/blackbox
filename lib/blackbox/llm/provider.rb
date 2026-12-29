# LLM Provider abstraction using RubyLLM
# Provides unified interface to multiple LLM providers

module Blackbox
	module LLM
		class Provider
			attr_reader :model, :options

			def initialize(model:, **options)
				@model = model
				@options = options
			end

			# Chat completion — accepts messages array or a single prompt string
			# Returns the response content as a string
			def chat(messages:, tools: nil, **opts)
				ensure_ruby_llm_loaded!

				chat_session = RubyLLM::Chat.new(model: @model)

				# Set system instructions from first system message if present
				if messages.is_a?(Array)
					system_msg = messages.find { |m| m[:role] == 'system' }
					if system_msg
						chat_session = chat_session.with_instructions(system_msg[:content])
					end
					user_messages = messages.reject { |m| m[:role] == 'system' }
				else
					user_messages = [{ role: 'user', content: messages }]
				end

				# Add tools if provided
				if tools && !tools.empty?
					chat_session = chat_session.with_tools(*tools)
				end

				# Send the last user message
				last_user = user_messages.last
				if last_user
					response = chat_session.ask(last_user[:content])
				else
					response = chat_session.ask(messages.to_s)
				end

				response.content
			end

			# Streaming chat — yields content chunks
			def stream(messages:, tools: nil, **opts, &block)
				ensure_ruby_llm_loaded!

				chat_session = RubyLLM::Chat.new(model: @model)

				if messages.is_a?(Array)
					system_msg = messages.find { |m| m[:role] == 'system' }
					if system_msg
						chat_session = chat_session.with_instructions(system_msg[:content])
					end
					user_messages = messages.reject { |m| m[:role] == 'system' }
				else
					user_messages = [{ role: 'user', content: messages }]
				end

				if tools && !tools.empty?
					chat_session = chat_session.with_tools(*tools)
				end

				last_user = user_messages.last
				content = String.new
				response = chat_session.ask(last_user[:content]) do |chunk|
					if chunk.respond_to?(:content)
						content << chunk.content
						yield chunk.content if block_given?
					end
				end
				block_given? ? content : response.content
			end

			# Convenience factory methods using configured defaults
			def self.haiku
				new(model: 'anthropic/claude-3-5-haiku-20241022')
			end

			def self.sonnet
				new(model: 'anthropic/claude-3-5-sonnet-20241022')
			end

			def self.opus
				new(model: 'anthropic/claude-4.1-opus')
			end

			def self.gpt4
				new(model: 'openai/gpt-4o')
			end

			def self.gemini_flash
				new(model: 'google/gemini-2.0-flash-exp:free')
			end
			
			def self.minimax
				new(model: 'openrouter/minimax/minimax-01')
			end
			
			# Use configured default model — prefers Ollama (local/free), then Snazzy, then RubyLLM
			def self.default
				if defined?(::Blackbox::LLM::OllamaProvider) && Blackbox::LLM::OllamaProvider.available?
					return Blackbox::LLM::OllamaProvider.new
				end

				if defined?(::Snazzy) && (ENV['OPENROUTER_API_KEY'] || ENV['OR_API_KEY'])
					return Blackbox::LLM::SnazzyProvider.new
				end

				ensure_ruby_llm_loaded!
				new(model: RubyLLM.config.default_model)
			end

			private

			def ensure_ruby_llm_loaded!
				unless defined?(RubyLLM)
					raise RuntimeError, 
						"RubyLLM not loaded. Set OPENROUTER_API_KEY, OPENAI_API_KEY, or GEMINI_API_KEY in .env"
				end
			end
			
			def self.ensure_ruby_llm_loaded!
				unless defined?(RubyLLM)
					raise RuntimeError, 
						"RubyLLM not loaded. Set OPENROUTER_API_KEY, OPENAI_API_KEY, or GEMINI_API_KEY in .env"
				end
			end
		end
	end
end
