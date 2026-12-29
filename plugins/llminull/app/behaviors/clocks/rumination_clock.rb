# frozen_string_literal: true

module Llminull
  module Wired
    module Clocks
      class RuminationClock
        THRESHOLDS = { 1 => 30.0, 2 => 60.0, 3 => 90.0 }.freeze

        attr_reader :last_stage_fired

        def initialize(rumination_dimension)
          @dimension = rumination_dimension
          @last_stage_fired = 0
        end

        def check
          @dimension.tick
          value = @dimension.value

          THRESHOLDS.each do |stage, threshold|
            if value >= threshold && stage > @last_stage_fired
              @last_stage_fired = stage
              return stage
            end
          end

          nil
        end

        def reset!
          @last_stage_fired = 0
        end
      end
    end
  end
end
