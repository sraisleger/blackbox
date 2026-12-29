module Vybz
  module Techniques
    module Generative
      class EuclideanPattern < Base
        def initialize(technique, steps: 16, pulses: 4, offset: 0)
          super()
          @technique = technique
          @steps = steps
          @pulses = pulses
          @offset = offset
        end

        def use(context)
          validate_context!(context)
          
          # Simplified Euclidean logic
          pattern = generate_euclidean(@steps, @pulses)
          rotated_pattern = pattern.rotate(@offset)
          
          step_duration = context.duration / @steps.to_f
          current_time = context.start_time
          
          rotated_pattern.each do |hit|
            if hit == 1
              hit_context = Vybz::Techniques::Context.new(
                track: context.track,
                start_time: current_time,
                duration: step_duration,
                session: context.session
              )
              @technique.use(hit_context)
            end
            current_time += step_duration
          end
        end
        
        def to_js
          { type: 'EuclideanPattern', steps: @steps, pulses: @pulses, offset: @offset, technique: JSON.parse(@technique.to_js) }.to_json
        end
        
        private
        
        def generate_euclidean(steps, pulses)
          # basic implementation
          pattern = Array.new(steps, 0)
          pulses.times do |i|
            pattern[(i * steps) / pulses] = 1
          end
          pattern
        end
      end
    end
  end
end
