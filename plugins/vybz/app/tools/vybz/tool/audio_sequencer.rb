module Vybz
  module Tool
    class AudioSequencer < Blackbox::Tool::BaseTool
      name 'audio_sequencer'
      description 'Generate rhythmic patterns and sequence them for tracks'
      parameter :pattern, type: 'string', description: 'Pattern string (e.g. x-x-xx-x)', required: true
      parameter :bpm, type: 'integer', description: 'Tempo in BPM', required: false
      parameter :instrument, type: 'string', description: 'Instrument name (kick, snare, hihat, etc.)', required: false

      def self.execute(pattern:, bpm: 120, instrument: 'kick')
        {
          pattern: pattern,
          bpm: bpm,
          instrument: instrument,
          steps: pattern.chars.map { |c| c == 'x' ? 1 : 0 },
          length: pattern.length
        }
      end
    end
  end
end
