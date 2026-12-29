module Vybz
  module Agent
    class Producer < Guise::Agent
      def initialize(**opts)
        super
        @role = :producer
        add_instruction("You are a music producer. You create sessions, delegate to songwriters and sound engineers, and manage the overall production workflow.")
      end

      def process(prompt, context = {})
        case prompt
        when /create.*session/i
          name = prompt.match(/(?:name[d]?|called)\s+["'](.+?)["']/i)&.[](1) || "Untitled"
          session = Vybz::Core::Session.new(name: name, bpm: context[:bpm] || 120)
          { status: :success, content: "Created session: #{session.name} at #{session.bpm} BPM", session: session }
        when /write.*song|chord|progression/i
          delegate_to_llm("songwriter", prompt, context)
        when /mix|plugin|level|reaper|connect/i
          delegate_to_llm("sound_engineer", prompt, context)
        when /arrange|arrangement/i
          delegate_to_llm("arranger", prompt, context)
        else
          delegate_to_llm("producer", prompt, context)
        end
      end

      private

      def delegate_to_llm(role, prompt, context)
        result = Vybz::LLM::Helper.chat(system_prompt, "#{prompt}\n\nContext: #{context.inspect}")
        { status: :success, content: result }
      end
    end
  end
end
