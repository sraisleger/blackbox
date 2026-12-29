module Vybz
  module Agent
    class Arranger < Guise::Agent
      def initialize(**opts)
        super
        @role = :arranger
        add_instruction("You are a music arranger. You take song structures and create full arrangements with intros, verses, choruses, bridges, and outros.")
      end

      def process(prompt, context = {})
        result = Vybz::LLM::Helper.chat(system_prompt, "#{prompt}\n\nContext: #{context.inspect}")
        { status: :success, content: result }
      end
    end
  end
end
