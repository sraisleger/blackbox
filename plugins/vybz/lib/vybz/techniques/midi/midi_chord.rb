module Vybz
  module Techniques
    module Midi
      class MidiChord < Base
        def initialize(notes, velocity: 100)
          super()
          @notes = notes
          @velocity = velocity
        end

        def use(context)
          validate_context!(context)
          
          if context.session&.daw
            @notes.each do |note|
              context.session.daw.send_midi(
                context.track,
                note,
                @velocity,
                context.start_time,
                context.duration
              )
            end
          else
            puts "Playing MIDI Chord Notes: #{@notes.join(', ')} (No DAW connection)"
          end
        end
        
        def to_js
          { type: 'MidiChord', notes: @notes, velocity: @velocity }.to_json
        end
      end
    end
  end
end
