module Vybz
  module Kits
    class BoomBapKit
      attr_reader :kick, :snare, :hihat_closed, :perc

      def initialize
        @kick = Vybz::Techniques::AudioFile.new(path: 'samples/boom_bap/kick.wav')
        @snare = Vybz::Techniques::AudioFile.new(path: 'samples/boom_bap/snare.wav')
        @hihat_closed = Vybz::Techniques::AudioFile.new(path: 'samples/boom_bap/hihat.wav')
        @perc = Vybz::Techniques::AudioFile.new(path: 'samples/boom_bap/perc.wav')
      end
    end

    class BoomBapKitPatterns
      def self.standard_beat
        {
          kick:  '1...3...1...3...',
          snare: '..2...4...2...4.',
          hihat: '1234123412341234'
        }
      end
    end
  end
end
