module Vybz
  module Techniques
    class AudioFile < Base
      attr_reader :path, :offset, :gain_db, :fade_in_seconds, :fade_out_seconds

      def initialize(path:, offset: 0, gain_db: 0, fade_in_seconds: 0, fade_out_seconds: 0)
        super()
        @path = path
        @offset = offset
        @gain_db = gain_db
        @fade_in_seconds = fade_in_seconds
        @fade_out_seconds = fade_out_seconds
      end

      def use(context)
        validate_context!(context)
        
        if context.session&.daw
          context.session.daw.insert_audio(
            context.track,
            @path,
            context.start_time
          )
        else
          puts "Playing audio file: #{@path} (No DAW connection)"
        end
      end

      def to_js
        {
          type: 'AudioFile',
          path: @path,
          offset: @offset,
          gainDb: @gain_db,
          fadeInSeconds: @fade_in_seconds,
          fadeOutSeconds: @fade_out_seconds
        }.to_json
      end

      def self.from_js(data)
        new(
          path: data['path'],
          offset: data['offset'] || 0,
          gain_db: data['gainDb'] || 0,
          fade_in_seconds: data['fadeInSeconds'] || 0,
          fade_out_seconds: data['fadeOutSeconds'] || 0
        )
      end
    end
  end
end
