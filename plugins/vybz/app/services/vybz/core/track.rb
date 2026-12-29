module Vybz
  module Core
    class Track
      attr_reader :id, :name, :gain_db, :pan, :events, :plugins

      def initialize(name:, gain_db: 0.0, pan: 0.0)
        validate_name!(name)
        validate_gain!(gain_db)
        validate_pan!(pan)

        @id = SecureRandom.uuid
        @name = name.to_s
        @gain_db = gain_db
        @pan = pan
        @events = []
        @plugins = []
        @muted = false
        @soloed = false
      end

      def add_event(time, data)
        validate_event_time!(time)
        validate_event_data!(data)

        event = { time: time, data: data }
        index = @events.bsearch_index { |e| e[:time] > time } || @events.length
        @events.insert(index, event)
        self
      end

      def clear_events
        @events.clear
        self
      end

      def set_gain(gain_db)
        validate_gain!(gain_db)
        @gain_db = gain_db
        self
      end

      def set_pan(pan)
        validate_pan!(pan)
        @pan = pan
        self
      end

      def add_plugin(plugin)
        validate_plugin!(plugin)
        @plugins << plugin
        self
      end

      def remove_plugin(plugin)
        @plugins.delete(plugin)
        self
      end

      def toggle_mute
        @muted = !@muted
        self
      end

      def toggle_solo
        @soloed = !@soloed
        self
      end

      def muted?
        @muted
      end

      def soloed?
        @soloed
      end

      private

      def validate_name!(name)
        raise ArgumentError, "Name cannot be empty" if name.to_s.strip.empty?
      end

      def validate_gain!(gain_db)
        unless gain_db.is_a?(Numeric) && gain_db >= -144.0 && gain_db <= 24.0
          raise ArgumentError, "Gain must be between -144.0 and 24.0 dB"
        end
      end

      def validate_pan!(pan)
        unless pan.is_a?(Numeric) && pan >= -1.0 && pan <= 1.0
          raise ArgumentError, "Pan must be between -1.0 (left) and 1.0 (right)"
        end
      end

      def validate_event_time!(time)
        unless time.is_a?(Numeric) && time >= 0
          raise ArgumentError, "Event time must be a non-negative number"
        end
      end

      def validate_event_data!(data)
        raise ArgumentError, "Event data cannot be nil" if data.nil?
      end

      def validate_plugin!(plugin)
        raise ArgumentError, "Plugin cannot be nil" if plugin.nil?
      end
    end
  end
end