module Vybz
  module Techniques
    module Midi
      class MidiNote < Base
        attr_reader :note, :velocity

        def initialize(note:, velocity: 100)
          super()
          @note = note
          @velocity = velocity
        end

        def use(context)
          validate_context!(context)
          
          if context.session&.daw
            context.session.daw.send_midi(
              context.track,
              @note,
              @velocity,
              context.start_time,
              context.duration
            )
          else
            puts "Playing MIDI note: #{@note} (No DAW connection)"
          end
        end

        def to_js
          {
            type: 'MidiNote',
            note: @note,
            velocity: @velocity
          }.to_json
        end
      end
    end
  end
end
