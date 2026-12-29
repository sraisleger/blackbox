require "osc-ruby"

module Vybz
  module DAW
    class Reaper < Base
      DEFAULT_HOST = '127.0.0.1'
      DEFAULT_PORT = 8000

      def initialize(session = nil, host: DEFAULT_HOST, port: DEFAULT_PORT)
        super(session)
        @host = host
        @port = port
        @client = nil
      end

      def connect
        @client = OSC::Client.new(@host, @port)
        send_message('/action', 1007)  # Check if Reaper is running
        @connected = true
        self
      rescue StandardError => e
        raise ConnectionError, "Failed to connect to Reaper: #{e.message}"
      end

      def disconnect
        ensure_connected!
        @client = nil
        @connected = false
        self
      end

      def play
        ensure_connected!
        send_message('/play', 1)
        self
      end

      def stop
        ensure_connected!
        send_message('/stop', 1)
        self
      end

      def record
        ensure_connected!
        send_message('/record', 1)
        self
      end

      def create_track(name)
        ensure_connected!
        send_message('/action', 40001)  # Track: Insert new track
        # Give Reaper a tiny bit of time to register the new track or target it specifically
        sleep 0.2
        send_message('/track/name', name.to_s)
        self
      end

      def delete_track(name)
        ensure_connected!
        validate_track!(name)
        track_index = get_track_index(name)
        send_message('/track/delete', track_index)
        self
      end

      def get_track(name)
        ensure_connected!
        validate_track!(name)
        @session.tracks[name]
      end

      def add_plugin(track_name, plugin)
        ensure_connected!
        validate_track!(track_name)
        track_index = get_track_index(track_name)
        send_message('/track/fx/insert', track_index, plugin.name)
        self
      end

      def remove_plugin(track_name, plugin_id)
        ensure_connected!
        validate_track!(track_name)
        track_index = get_track_index(track_name)
        send_message('/track/fx/delete', track_index, plugin_id)
        self
      end

      def send_midi(track_name, note, velocity, start_time, duration)
        ensure_connected!
        validate_track!(track_name)
        # Note: Standard Reaper OSC targets the Virtual Keyboard (VKB) 
        # which can trigger notes on armed tracks.
        # Format: /vkb_midi/note/<note_number> <velocity>
        send_message("/vkb_midi/note/#{note}", velocity.to_i)
        
        # Schedule note off
        Thread.new do
          sleep beats_to_seconds(duration)
          send_message("/vkb_midi/note/#{note}", 0)
        end
        self
      end

      def set_track_fx_param(track_name, fx_index, param_index, value)
        ensure_connected!
        validate_track!(track_name)
        track_index = get_track_index(track_name)
        # Address pattern: /track/<track_index>/fx/<fx_index>/fxparam/<param_index>/value
        # Note: indices in OSC are usually 1-based in Default.ReaperOSC patterns like /track/@
        addr = "/track/#{track_index + 1}/fx/#{fx_index + 1}/fxparam/#{param_index + 1}/value"
        send_message(addr, value.to_f)
        self
      end

      def insert_audio(track_name, file_path, start_time)
        ensure_connected!
        validate_track!(track_name)
        track_index = get_track_index(track_name)
        
        start_seconds = beats_to_seconds(start_time)
        send_message('/track/audio/insert', track_index, file_path, start_seconds)
        self
      end

      def set_tempo(bpm)
        ensure_connected!
        send_message('/tempo/raw', bpm.to_f)
        @session.set_tempo(bpm)
        self
      end

      def set_time_signature(numerator, denominator)
        ensure_connected!
        send_message('/time_signature', numerator, denominator)
        @session.set_time_signature([numerator, denominator])
        self
      end

      private

      def send_message(address, *args)
        message = OSC::Message.new(address, *args)
        @client.send(message)
      end

      def get_track_index(name)
        # In a real implementation, we would query Reaper for the actual track index
        # For now, we'll just use the order in the session
        @session.tracks.keys.index(name)
      end

      def beats_to_seconds(beats)
        beats * (60.0 / @session.bpm)
      end
    end
  end
end
