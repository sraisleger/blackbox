module Vybz
  module Techniques
    module Midi
      class Arpeggio < Base
        def initialize(notes, duration: 0.25, pattern: :up)
          super()
          @notes = notes
          @duration = duration
          @pattern = pattern
        end

        def use(context)
          validate_context!(context)
          
          ordered_notes = case @pattern
                          when :up then @notes.sort
                          when :down then @notes.sort.reverse
                          when :random then @notes.shuffle
                          else @notes
                          end
                          
          current_time = context.start_time
          ordered_notes.each do |note|
            puts "Arp Note: #{note} Time: #{current_time}"
            current_time += @duration
          end
        end
        
        def to_js
          { type: 'Arpeggio', notes: @notes, duration: @duration, pattern: @pattern }.to_json
        end
      end
    end
  end
end
