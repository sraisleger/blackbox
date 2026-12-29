module Vybz
  module Techniques
    module Generative
      class LfoModulation < Base
        def initialize(technique, parameter: :velocity, frequency: 1, depth: 0.5, waveform: :sine)
          super()
          @technique = technique
          @parameter = parameter
          @frequency = frequency
          @depth = depth
          @waveform = waveform
        end

        def use(context)
          validate_context!(context)
          
          # Basic Sine Wave LFO for Demo
          # LFO value will be 0.0 to 1.0 depending on time
          # Value = math.sin(t * frequency * 2PI)
          t = context.start_time
          lfo_val = Math.sin(t * @frequency * Math::PI * 2) * @depth
          
          # Adjust Context based on LFO (demo version without complex context modifications)
          puts "Applying LFO modulation to #{@parameter} at #{t} value: #{lfo_val}"
          
          @technique.use(context)
        end
        
        def to_js
          { type: 'LfoModulation', parameter: @parameter, frequency: @frequency, depth: @depth, waveform: @waveform, technique: JSON.parse(@technique.to_js) }.to_json
        end
      end
    end
  end
end
