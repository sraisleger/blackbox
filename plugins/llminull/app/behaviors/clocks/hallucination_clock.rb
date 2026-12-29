# frozen_string_literal: true

module Llminull
  module Wired
    module Clocks
      class HallucinationClock
        attr_reader :last_fired_at

        def initialize(lucidity_dimension)
          @dimension = lucidity_dimension
          @last_fired_at = Time.now
        end

        def check
          @dimension.tick
          interval = @dimension.hallucination_interval
          elapsed = Time.now - @last_fired_at

          if elapsed >= interval
            @last_fired_at = Time.now
            return true
          end

          false
        end
      end
    end
  end
end
