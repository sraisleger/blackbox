require 'securerandom'

module Vybz
  module Core
    class Session
      attr_reader :id, :name, :bpm, :time_signature, :tracks, :markers

      def initialize(name:, bpm: 120, time_signature: [4, 4])
        validate_time_signature!(time_signature)
        validate_bpm!(bpm)
        validate_name!(name)

        @id = SecureRandom.uuid
        @name = name.to_s
        @bpm = bpm
        @time_signature = time_signature
        @tracks = {}
        @markers = []
      end

      def create_track(name)
        raise ArgumentError, "Track '#{name}' already exists" if @tracks[name]
        track = Track.new(name: name)
        @tracks[name] = track
        track
      end

      def get_track(name)
        @tracks[name] || create_track(name)
      end

      def remove_track(name)
        @tracks.delete(name)
        self
      end

      def set_tempo(bpm)
        validate_bpm!(bpm)
        @bpm = bpm
        self
      end

      def set_time_signature(time_signature)
        validate_time_signature!(time_signature)
        @time_signature = time_signature
        self
      end

      def add_marker(name, time)
        validate_marker_time!(time)
        @markers << { name: name.to_s, time: time }
        @markers.sort_by! { |m| m[:time] }
        self
      end

      def get_marker(name)
        marker = @markers.find { |m| m[:name] == name.to_s }
        marker ? marker[:time] : nil
      end

      private

      def validate_name!(name)
        raise ArgumentError, "Name cannot be empty" if name.to_s.strip.empty?
      end

      def validate_bpm!(bpm)
        unless bpm.is_a?(Numeric) && bpm > 0 && bpm <= 999
          raise ArgumentError, "BPM must be a positive number between 1 and 999"
        end
      end

      def validate_time_signature!(time_signature)
        unless time_signature.is_a?(Array) && 
               time_signature.size == 2 && 
               time_signature.all? { |n| n.is_a?(Integer) && n > 0 }
          raise ArgumentError, "Time signature must be an array of two positive integers"
        end
      end

      def validate_marker_time!(time)
        unless time.is_a?(Numeric) && time >= 0
          raise ArgumentError, "Marker time must be a non-negative number"
        end
      end
    end
  end
end
