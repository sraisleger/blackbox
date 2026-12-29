# frozen_string_literal: true

module Llminull
  module Wired
    module Dimensions
      class LucidityDimension
        STARTING_LUCIDITY = 100.0
        BASE_DECAY_RATE = 0.1
        EXPONENTIAL_FACTOR = 0.02

        attr_reader :value

        def initialize
          @value = STARTING_LUCIDITY
          @decay_paused = false
        end

        def pause_decay!
          @decay_paused = true
        end

        def resume_decay!
          @decay_paused = false
        end

        def heal!(amount)
          @value = [STARTING_LUCIDITY, @value + amount].min
        end

        def hallucination_interval
          (@value * 0.6) + 10
        end

        def tick
          unless @decay_paused
            decay = BASE_DECAY_RATE + ((STARTING_LUCIDITY - @value) * EXPONENTIAL_FACTOR)
            @value = [0.0, @value - decay].max
          end
          @decay_paused = false
        end

        def current_state
          { value: @value, interval: hallucination_interval }
        end
      end
    end
  end
end
