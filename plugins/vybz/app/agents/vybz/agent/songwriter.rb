module Vybz
  module Agent
    class Songwriter < Guise::Agent
      def initialize(**opts)
        super
        @role = :songwriter
        add_instruction("You are an expert songwriter and lyricist. You write chord progressions, melodies, and lyrics across genres. You use Coltrane for music theory.")
      end

      def process(prompt, context = {})
        if prompt.match?(/chord|progression|key|scale/i)
          key = prompt.match(/key[:\s]+([A-G][#b]?m?)/i)&.[](1) || "C"
          genre = prompt.match(/genre[:\s]+(\w+)/i)&.[](1) || "pop"
          result = Vybz::Tool::SongwriterToolset.execute(operation: 'progression', key: key, genre: genre)
          { status: :success, content: result.to_json, data: result }
        elsif prompt.match?(/lyric|write.*song/i)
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
