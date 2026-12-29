module Vybz
  module Core
    class PatternString
      attr_reader :pattern, :events

      class Event
        attr_reader :technique, :start_time, :duration
        
        def initialize(technique, start_time, duration)
          @technique = technique
          @start_time = start_time
          @duration = duration
        end

        def use(context)
          context = Techniques::Context.new(
            track: context.track,
            start_time: @start_time,
            duration: @duration,
            session: context.session
          )
          @technique.use(context)
        end
      end

      def initialize(pattern, rhythm_string)
        @pattern = pattern.strip
        @rhythm_string = rhythm_string.is_a?(RhythmString) ? rhythm_string : RhythmString.new(rhythm_string)
        @events = parse_pattern
      end

      def duration
        @rhythm_string.durations.sum
      end

      def length
        @pattern.length
      end

      def use(context)
        @events.each { |event| event.use(context) }
      end

      private

      def parse_pattern
        events = []
        current_time = 0.0
        pattern_chars = @pattern.chars
        durations = @rhythm_string.durations

        # Extract actual events (non-space characters) from pattern
        event_chars = pattern_chars.reject { |c| c == ' ' }
        
        # Handle empty patterns
        return events if event_chars.empty?

        # Handle pattern extension if pattern is shorter than rhythm
        if event_chars.length < durations.length
          event_chars = extend_pattern(event_chars, durations.length)
        end

        # Create events
        event_index = 0
        durations.each do |dur|
          if event_index < event_chars.length
            char = event_chars[event_index]
            unless char == '-'
              technique = technique_for_char(char)
              events << Event.new(technique, current_time, dur) if technique
            end
            event_index += 1
          end
          current_time += dur
        end

        events
      end

      def extend_pattern(event_chars, target_length)
        return event_chars if event_chars.empty?

        # Calculate how many times to repeat the pattern
        repeats = (target_length.to_f / event_chars.length).ceil
        extended = event_chars * repeats

        # Trim any excess
        extended[0...target_length]
      end

      def technique_for_char(char)
        technique = Techniques::Registry.get(char)
        raise ArgumentError, "No technique registered for character: #{char}" unless technique
        technique
      end
    end
  end
end
