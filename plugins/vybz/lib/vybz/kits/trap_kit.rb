module Vybz
  module Kits
    class TrapKit
      attr_reader :kick, :snare, :hihat, :claps
      
      def initialize
        @kick = Vybz::Techniques::AudioFile.new(path: 'samples/trap/808_kick.wav')
        
        # snare + clap layered
        @snare = Vybz::Techniques::Effects::Layer.new([
          Vybz::Techniques::AudioFile.new(path: 'samples/trap/snare.wav'),
          Vybz::Techniques::Effects::Probability.new(Vybz::Techniques::AudioFile.new(path: 'samples/trap/clap.wav'), probability: 0.8)
        ])
        
        # fast arpeggiated/round_robin hihats
        @hihat = Vybz::Techniques::Audio::RandomSample.new([
          Vybz::Techniques::AudioFile.new(path: 'samples/trap/hihat1.wav'),
          Vybz::Techniques::AudioFile.new(path: 'samples/trap/hihat2.wav'),
          Vybz::Techniques::AudioFile.new(path: 'samples/trap/hihat3.wav')
        ])
        
        @claps = Vybz::Techniques::AudioFile.new(path: 'samples/trap/clap_layer.wav')
      end
    end
  end
end
