module Vybz
  module Agent
    class SoundEngineer < Guise::Agent
      def initialize(**opts)
        super
        @role = :sound_engineer
        add_instruction("You are a sound engineer. You control Reaper DAW via OSC, manage track levels, apply plugins, and handle mixing duties.")
      end

      def process(prompt, context = {})
        case prompt
        when /connect.*reaper|reaper.*connect/i
          { status: :success, content: "To connect to Reaper, ensure Reaper is running with OSC enabled on port 8000. Use Vybz::DAW::Reaper.new(session).connect" }
        when /action|command/i
          query = prompt.sub(/.*(action|command)[:\s]*/i, "")
          results = Vybz::Tool::ReaperAction.execute(query: query)
          { status: :success, content: "Found #{results.length} actions", data: results }
        when /mix|level|gain|pan/i
          result = Vybz::LLM::Helper.chat(system_prompt, prompt)
          { status: :success, content: result }
        else
          result = Vybz::LLM::Helper.chat(system_prompt, prompt)
          { status: :success, content: result }
        end
      end
    end
  end
end
