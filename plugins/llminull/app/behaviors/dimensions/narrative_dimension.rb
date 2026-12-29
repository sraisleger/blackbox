# frozen_string_literal: true

module Llminull
  module Wired
    module Dimensions
      class NarrativeDimension
        attr_reader :arc_progress

        def initialize
          @arc_progress = 0.0
        end

        def process_story_event(type:, input:, response:)
          case type
          when :strategy_judged
            @arc_progress = [1.0, @arc_progress + 0.05].min
          when :hook_discovered
            @arc_progress = [1.0, @arc_progress + 0.1].min
          end
        end

        def current_state
          { arc_progress: @arc_progress }
        end
      end
    end
  end
end
