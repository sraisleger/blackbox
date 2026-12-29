require "ollama"

module Blackbox
  module LLM
    class OllamaProvider
      DEFAULT_MODEL = ENV.fetch("OLLAMA_MODEL", "hf.co/second-state/DeepSeek-R1-Distill-Qwen-1.5B-GGUF:Q4_K_M")
      DEFAULT_BASE_URL = ENV.fetch("OLLAMA_URL", "http://localhost:11434")
      EMBED_MODEL = ENV.fetch("OLLAMA_EMBED_MODEL", "mxbai-embed-large:latest")

      attr_reader :model, :client, :options

      def initialize(model: nil, client: nil, base_url: nil, **options)
        @model = model || DEFAULT_MODEL
        @base_url = base_url || DEFAULT_BASE_URL
        @client = client || default_client
        @options = options
      end

      def chat(messages:, **opts)
        system_content = nil
        user_messages = messages

        if messages.is_a?(Array)
          system_msg = messages.find { |m| m[:role] == "system" }
          if system_msg
            system_content = system_msg[:content]
            user_messages = messages.reject { |m| m[:role] == "system" }
          end
        else
          user_messages = [{ role: "user", content: messages.to_s }]
        end

        ollama_messages = []
        if system_content
          ollama_messages << Ollama::Message.new(role: "system", content: system_content.to_s)
        end
        ollama_messages.concat(
          user_messages.map do |m|
            Ollama::Message.new(role: m[:role].to_s, content: m[:content].to_s)
          end
        )

        chat_opts = {}
        chat_opts[:options] = Ollama::Options.new(temperature: opts[:temperature] || 0.8)
        chat_opts[:stream] = false

        response = @client.chat(
          model: @model,
          messages: ollama_messages,
          **chat_opts
        )

        extract_content(response)
      rescue => e
        warn "[OllamaProvider] Error: #{e.message}" if ENV["BLACKBOX_DEBUG"]
        raise
      end

      def stream(messages:, **opts, &block)
        system_content = nil
        user_messages = messages

        if messages.is_a?(Array)
          system_msg = messages.find { |m| m[:role] == "system" }
          if system_msg
            system_content = system_msg[:content]
            user_messages = messages.reject { |m| m[:role] == "system" }
          end
        else
          user_messages = [{ role: "user", content: messages.to_s }]
        end

        ollama_messages = []
        if system_content
          ollama_messages << Ollama::Message.new(role: "system", content: system_content.to_s)
        end
        ollama_messages.concat(
          user_messages.map do |m|
            Ollama::Message.new(role: m[:role].to_s, content: m[:content].to_s)
          end
        )

        chat_opts = {}
        chat_opts[:options] = Ollama::Options.new(temperature: opts[:temperature] || 0.8)
        chat_opts[:stream] = true

        content = String.new
        @client.chat(model: @model, messages: ollama_messages, **chat_opts) do |chunk|
          if chunk.respond_to?(:response) && chunk.response
            content << chunk.response
            yield chunk.response if block_given?
          end
        end
        content
      end

      def embed(input)
        @client.embed(model: EMBED_MODEL, input: input)
      end

      def self.default
        new
      end

      def self.available?
        require "net/http"
        uri = URI(DEFAULT_BASE_URL + "/api/tags")
        response = Net::HTTP.get_response(uri)
        response.is_a?(Net::HTTPSuccess)
      rescue
        false
      end

      private

      def default_client
        Ollama::Client.new(base_url: @base_url)
      end

      def extract_content(response)
        raw = if response.respond_to?(:message) && response.message
          response.message.content
        elsif response.respond_to?(:response)
          response.response
        elsif response.is_a?(Hash)
          response.dig("message", "content") ||
            response.dig(:message, :content) ||
            response["response"] ||
            response[:response]
        else
          response.to_s
        end

        strip_think_tags(raw)
      end

      def strip_think_tags(text)
        return text unless text.is_a?(String)
        # DeepSeek-R1 wraps reasoning in <think>...</think> tags
        # Remove everything up to and including the closing </think> tag
        if text.include?("</think>")
          text = text.sub(/.*<\/think>/m, "").strip
        end
        # Also strip any standalone <think> tags without closing
        text.gsub(/<think>/, "").gsub(/<\/think>/, "").strip
      end
    end
  end
end
