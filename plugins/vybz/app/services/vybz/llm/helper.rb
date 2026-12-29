module Vybz
  module LLM
    class Helper
      DEFAULT_MODEL = ENV.fetch("VYBZ_MODEL", "anthropic/claude-sonnet-4.5")

      def self.chat(system_prompt, user_prompt, model: nil)
        client = Snazzy::Client.new
        messages = [
          { role: "system", content: system_prompt },
          { role: "user", content: user_prompt }
        ]
        response = client.chat.completions(
          messages: messages,
          model: model || DEFAULT_MODEL
        )
        content = response[:choices].first[:message][:content]
        content.to_s.strip
      rescue Snazzy::ApiError => e
        Rails.logger.error "[Vybz::LLM] API error: #{e.message} (status: #{e.status_code})"
        raise
      rescue => e
        Rails.logger.error "[Vybz::LLM] Error: #{e.message}"
        raise
      end

      def self.chat_json(system_prompt, user_prompt, model: nil)
        raw = chat(system_prompt, user_prompt, model: model)
        json = raw.gsub(/\A```(?:json)?\n?/, "").gsub(/\n?```\z/, "").strip
        JSON.parse(json)
      rescue JSON::ParserError => e
        Rails.logger.error "[Vybz::LLM] JSON parse error: #{e.message}"
        { error: "Failed to parse LLM response", raw: raw }
      end
    end
  end
end
