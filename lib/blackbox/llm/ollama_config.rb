require "ollama"

module Blackbox
  module LLM
    module OllamaConfig
      DEFAULT_MODEL = ENV.fetch("OLLAMA_MODEL", "hf.co/second-state/DeepSeek-R1-Distill-Qwen-1.5B-GGUF:Q4_K_M")
      EMBED_MODEL   = ENV.fetch("OLLAMA_EMBED_MODEL", "mxbai-embed-large:latest")
      BASE_URL      = ENV.fetch("OLLAMA_URL", "http://localhost:11434")

      class << self
        attr_reader :client, :provider

        def setup!
          @client = Ollama::Client.new(
            base_url: BASE_URL,
            connect_timeout: 10,
            read_timeout: 300
          )
          @provider = Blackbox::LLM::OllamaProvider.new(client: @client)
          @provider
        end

        def available?
          Blackbox::LLM::OllamaProvider.available?
        end
      end
    end
  end
end

if Blackbox::LLM::OllamaConfig.available?
  Blackbox::LLM::OllamaConfig.setup!
  puts "✓ Ollama configured (model: #{Blackbox::LLM::OllamaConfig::DEFAULT_MODEL}, embed: #{Blackbox::LLM::OllamaConfig::EMBED_MODEL})" if ENV["BLACKBOX_DEBUG"]
else
  warn "⚠️  WARNING: Ollama not reachable at #{Blackbox::LLM::OllamaConfig::BASE_URL}" if ENV["BLACKBOX_DEBUG"]
end
