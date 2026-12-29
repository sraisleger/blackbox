module Vybz
  module Techniques
    class Base
      attr_reader :options

      def initialize(options = {})
        @options = options
      end

      # Called when the technique is used in a pattern
      def use(context)
        raise NotImplementedError, "#{self.class} must implement #use"
      end

      # Convert technique to JavaScript if needed
      def to_js
        raise NotImplementedError, "#{self.class} must implement #to_js"
      end

      protected

      def validate_context!(context)
        unless context.respond_to?(:track) && 
               context.respond_to?(:start_time) && 
               context.respond_to?(:duration)
          raise ArgumentError, "Invalid context: must respond to :track, :start_time, and :duration"
        end
      end
    end

    # Context object passed to techniques when they are used
    class Context
      attr_reader :track, :start_time, :duration, :session

      def initialize(track:, start_time:, duration:, session: nil)
        @track = track
        @start_time = start_time
        @duration = duration
        @session = session
      end

      def duration_seconds
        bpm = session&.bpm || 120.0
        @duration * (60.0 / bpm) * 4
      end
    end
  end
end
