module Vybz
  module Kits
    class JazzKit
      attr_reader :kick, :snare, :ride, :hihat_pedal
      
      def initialize
        # Jazz kit logic utilizing RoundRobin and VelocityLayer techniques as per documentation examples
        # Assuming sample paths
        
        kick_layers = [
          { velocity: 60, technique: Vybz::Techniques::AudioFile.new(path: 'samples/jazz/kick_soft.wav') },
          { velocity: 100, technique: Vybz::Techniques::AudioFile.new(path: 'samples/jazz/kick_hard.wav') }
        ]
        @kick = Vybz::Techniques::Audio::VelocityLayer.new(kick_layers)
        
        snare_layers = [
          { velocity: 40, technique: Vybz::Techniques::AudioFile.new(path: 'samples/jazz/snare_ghost.wav') },
          { velocity: 80, technique: Vybz::Techniques::AudioFile.new(path: 'samples/jazz/snare_soft.wav') },
          { velocity: 127, technique: Vybz::Techniques::AudioFile.new(path: 'samples/jazz/snare_accent.wav') }
        ]
        @snare = Vybz::Techniques::Audio::VelocityLayer.new(snare_layers)
        
        @ride = Vybz::Techniques::Audio::RoundRobin.new([
          Vybz::Techniques::AudioFile.new(path: 'samples/jazz/ride1.wav'),
          Vybz::Techniques::AudioFile.new(path: 'samples/jazz/ride2.wav'),
          Vybz::Techniques::AudioFile.new(path: 'samples/jazz/ride3.wav')
        ])
        
        @hihat_pedal = Vybz::Techniques::AudioFile.new(path: 'samples/jazz/hihat_pedal.wav')
      end
    end
  end
end
