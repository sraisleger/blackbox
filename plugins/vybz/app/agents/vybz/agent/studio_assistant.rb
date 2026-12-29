module Vybz
  module Agent
    class StudioAssistant < Guise::Agent
      def initialize(**opts)
        super
        @role = :studio_assistant
        add_instruction("You are STUDIO Assistant, a music and media co-pilot. Help users plan and execute work across Spin Cycle, Sound Stage, Sonic Architect, musical_ast, and related engines/apps in this workspace.")
      end

      def process(prompt, context = {})
        result = Vybz::LLM::Helper.chat(system_prompt, prompt)
        { status: :success, content: result }
      end
    end
  end
end
