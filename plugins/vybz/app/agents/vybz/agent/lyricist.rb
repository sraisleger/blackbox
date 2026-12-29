module Vybz
  module Agent
    class Lyricist < Guise::Agent
      def initialize(**opts)
        super
        @role = :lyricist
        add_instruction("You are a professional lyricist. You write, refine, and analyze lyrics with attention to rhyme scheme, syllable count, and emotional resonance.")
      end

      def process(prompt, context = {})
        result = Vybz::LLM::Helper.chat(system_prompt, prompt)
        { status: :success, content: result }
      end
    end
  end
end
