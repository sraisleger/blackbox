module Vybz
  module DAW
    class ReaperProject
      attr_reader :session

      def initialize(session)
        @session = session
      end

      def generate(output_path)
        File.open(output_path, 'w') do |f|
          f.puts '<REAPER_PROJECT 0.1'
          f.puts "  TEMPO #{session.bpm}"
          f.puts "  TIME_SIG #{session.time_signature[0]} #{session.time_signature[1]}"

          session.tracks.each do |name, track|
            f.puts "  <TRACK #{name}"
            f.puts "    VOLPAN #{track.gain_db} #{track.pan}"
            f.puts "    MUTESOLO #{track.muted? ? 1 : 0} #{track.soloed? ? 1 : 0}"
            f.puts '  >'
          end

          session.markers.each do |marker|
            f.puts "  MARKER #{marker[:time]} \"#{marker[:name]}\""
          end

          f.puts '>'
        end
        output_path
      end
    end
  end
end
