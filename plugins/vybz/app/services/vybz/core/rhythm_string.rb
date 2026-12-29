module Vybz
  module Core
    class RhythmString
      # Duration constants
      WHOLE_NOTE = 1.0
      HALF_NOTE = 0.5
      QUARTER_NOTE = 0.25
      EIGHTH_NOTE = 0.125
      SIXTEENTH_NOTE = 0.0625

      # Subdivision patterns
      SIXTEENTH_PATTERNS = ['e+a', 'e&a'].freeze
      EIGHTH_MARKERS = ['+', 'e', '&', 'a'].freeze

      attr_reader :pattern, :durations

      def initialize(pattern)
        @pattern = pattern.strip
        @durations = parse_rhythm
      end

      private

      def parse_rhythm
        durations = []
        current_pos = 0
        chars = @pattern.chars

        while current_pos < chars.length
          char = chars[current_pos]
          case char
          when 'w'
            duration = parse_whole_note(chars, current_pos)
            durations << duration if duration
            current_pos += 1
          when 'h'
            duration = parse_half_note(chars, current_pos)
            durations << duration if duration
            current_pos += 1
          when /[1-9]/
            current_pos = parse_beat_division(chars, current_pos, durations)
          when *EIGHTH_MARKERS
            current_pos += 1 # Skip these as they're handled in parse_beat_division
          when ' ', '.'
            current_pos += 1 # Skip spaces and dots
          else
            raise ArgumentError, "Invalid rhythm character: #{char}"
          end
        end

        durations
      end

      def parse_beat_division(chars, pos, durations)
        # Look ahead for sixteenth note pattern
        next_three = chars[pos + 1, 3]&.join || ''
        
        if SIXTEENTH_PATTERNS.any? { |pattern| next_three.start_with?(pattern) }
          # Add four sixteenth notes
          4.times { durations << SIXTEENTH_NOTE }
          pos + 4 # Skip the beat number and the three subdivision markers
        elsif chars[pos + 1] == '+' || chars[pos + 1] == '&'
          # Eighth note pattern
          durations << EIGHTH_NOTE
          durations << EIGHTH_NOTE
          pos + 2
        else
          # Check for triplet/other subdivisions
          dot_count = count_dots(chars, pos + 1)
          if dot_count > 0
            subdivision_duration = QUARTER_NOTE / (dot_count + 1)
            (dot_count + 1).times { durations << subdivision_duration }
            pos + dot_count + 1
          else
            durations << QUARTER_NOTE
            pos + 1
          end
        end
      end

      def parse_whole_note(chars, pos)
        subdivisions = count_subdivisions(chars, pos + 1)
        subdivisions > 0 ? WHOLE_NOTE / subdivisions : WHOLE_NOTE
      end

      def parse_half_note(chars, pos)
        subdivisions = count_subdivisions(chars, pos + 1)
        subdivisions > 0 ? HALF_NOTE / subdivisions : HALF_NOTE
      end

      def count_subdivisions(chars, start_pos)
        count = count_dots(chars, start_pos)
        count > 0 ? count + 1 : count
      end

      def count_dots(chars, start_pos)
        count = 0
        pos = start_pos
        while pos < chars.length && chars[pos] == '.'
          count += 1
          pos += 1
        end
        count
      end
    end
  end
end
