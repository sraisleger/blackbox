module Vybz
  module DAW
    class Base
      attr_reader :session, :connected

      def initialize(session)
        @session = session
        @connected = false
      end

      def connect
        raise NotImplementedError, "#{self.class} must implement #connect"
      end

      def disconnect
        raise NotImplementedError, "#{self.class} must implement #disconnect"
      end

      def play
        raise NotImplementedError, "#{self.class} must implement #play"
      end

      def stop
        raise NotImplementedError, "#{self.class} must implement #stop"
      end

      def record
        raise NotImplementedError, "#{self.class} must implement #record"
      end

      def create_track(name)
        raise NotImplementedError, "#{self.class} must implement #create_track"
      end

      def delete_track(name)
        raise NotImplementedError, "#{self.class} must implement #delete_track"
      end

      def add_plugin(track_name, plugin)
        raise NotImplementedError, "#{self.class} must implement #add_plugin"
      end

      def remove_plugin(track_name, plugin_id)
        raise NotImplementedError, "#{self.class} must implement #remove_plugin"
      end

      def send_midi(track_name, note, velocity, start_time, duration)
        raise NotImplementedError, "#{self.class} must implement #send_midi"
      end

      def insert_audio(track_name, file_path, start_time)
        raise NotImplementedError, "#{self.class} must implement #insert_audio"
      end

      def set_track_fx_param(track_name, fx_index, param_index, value)
        raise NotImplementedError, "#{self.class} must implement #set_track_fx_param"
      end

      def set_tempo(bpm)
        raise NotImplementedError, "#{self.class} must implement #set_tempo"
      end

      def set_time_signature(numerator, denominator)
        raise NotImplementedError, "#{self.class} must implement #set_time_signature"
      end

      protected

      def ensure_connected!
        raise ConnectionError, "Not connected to DAW" unless @connected
      end

      def validate_track!(track_name)
        raise ArgumentError, "Track '#{track_name}' does not exist" unless @session.tracks[track_name]
      end
    end

    class ConnectionError < StandardError; end
  end
end
