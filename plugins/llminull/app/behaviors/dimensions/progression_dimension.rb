# frozen_string_literal: true

module Llminull
  module Wired
    module Dimensions
      class ProgressionDimension
        HISTORY_SIZE = 5

        attr_reader :trend

        def initialize
          @history = []
          @trend = :stable
        end

        def register_positive
          @history << 1
          trim_history
          update_trend
        end

        def register_negative
          @history << -1
          trim_history
          update_trend
        end

        def register_neutral
          @history << 0
          trim_history
          update_trend
        end

        def current_state
          { trend: @trend }
        end

        private

        def trim_history
          @history = @history.last(HISTORY_SIZE) if @history.length > HISTORY_SIZE
        end

        def update_trend
          return if @history.empty?
          sum = @history.sum
          @trend = if sum > 0 then :increasing
                    elsif sum < 0 then :decreasing
                    else :stable
                    end
        end
      end
    end
  end
end
