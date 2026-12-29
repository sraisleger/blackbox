# frozen_string_literal: true

require 'zlib'

module Llminull
  module Assets
    IMAGE_ROOT = Blackbox::Engine.root.join('app/assets/images/llminull')
    URL_PREFIX = "#{Blackbox::MOUNT_PATH}/assets/images/llminull"

    NATIVE_WIDTH = 1536
    NATIVE_HEIGHT = 640

    class << self
      def walkways
        @walkways ||= urls_for('walkways', 'walk-*.jpg')
      end

      def rooms
        @rooms ||= urls_for('rooms', 'room-*.jpg')
      end

      def walkway(index)
        return nil if walkways.empty?

        walkways[index % walkways.size]
      end

      def room(index)
        return nil if rooms.empty?

        rooms[index % rooms.size]
      end

      def room_for(key)
        return nil if rooms.empty?

        rooms[Zlib.crc32(key.to_s) % rooms.size]
      end

      private

      def urls_for(subdir, glob)
        Dir.glob(IMAGE_ROOT.join(subdir, glob)).sort.map do |path|
          "#{URL_PREFIX}/#{subdir}/#{File.basename(path)}"
        end
      end
    end
  end
end
