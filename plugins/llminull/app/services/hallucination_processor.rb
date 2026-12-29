# frozen_string_literal: true

module Llminull
  class HallucinationProcessor
    EFFECT_PATTERN = /\[EFFECT:\s*(\w+)\]\s*\z/i

    def self.process(text)
      effects = []
      match = text.match(EFFECT_PATTERN)

      if match
        effect_type = match[1].upcase
        effects << effect_type
        text = text.sub(EFFECT_PATTERN, "").strip
      end

      { text: text, effects: effects }
    end
  end
end
