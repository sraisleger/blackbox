module Vybz
  module Kits
    class BassKit
      attr_reader :sub_bass, :synth_bass, :slap_bass
      
      def initialize
        # MIDI-based techniques for synths/bass
        
        # simple single midi note for a sub bass synth
        @sub_bass = Vybz::Techniques::Midi::MidiChord.new([36], velocity: 100) # C1
        
        # slightly more complex layered synth bass + sub bass
        @synth_bass = Vybz::Techniques::Effects::Layer.new([
          Vybz::Techniques::Midi::MidiChord.new([48], velocity: 100), # C2
          Vybz::Techniques::Midi::MidiChord.new([36], velocity: 100)  # C1 sub layer
        ])
        
        # Audio slap bass samples using velocity layer
        slap_layers = [
          { velocity: 60, technique: Vybz::Techniques::AudioFile.new(path: 'samples/bass/slap_pop.wav') },
          { velocity: 110, technique: Vybz::Techniques::AudioFile.new(path: 'samples/bass/slap_hard.wav') }
        ]
        @slap_bass = Vybz::Techniques::Audio::VelocityLayer.new(slap_layers)
      end
    end
  end
end
