# frozen_string_literal: true

module Llminull
  module Wired
    module Dimensions
      class RuminationDimension
        attr_reader :value

        def initialize
          @value = 0.0
          @last_interaction_at = Time.now
        end

        def reset!
          @value = 0.0
          @last_interaction_at = Time.now
        end

        def tick
          @value = (Time.now - @last_interaction_at).to_f
        end

        def current_state
          { value: @value, seconds_idle: @value }
        end
      end
    end
  end
end
