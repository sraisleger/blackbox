# frozen_string_literal: true

module Llminull
  module Wired
    class PsychEngine
      attr_reader :workspace, :dimensions, :clocks, :active

      def initialize
        @active = false
      end

      def activate!(load_i18n: true)
        @dimensions = {
          rumination: Dimensions::RuminationDimension.new,
          lucidity: Dimensions::LucidityDimension.new,
          narrative: Dimensions::NarrativeDimension.new,
          progression: Dimensions::ProgressionDimension.new
        }
        @clocks = {
          rumination: Clocks::RuminationClock.new(@dimensions[:rumination]),
          hallucination: Clocks::HallucinationClock.new(@dimensions[:lucidity])
        }
        @active = true
        self
      end

      def active?
        @active
      end

      def register_narrator(narrator_agent)
        return unless @active
      end

      def current_state
        return {} unless @active
        {
          lucidity: @dimensions[:lucidity].value,
          rumination: @dimensions[:rumination].value,
          progression: @dimensions[:progression].trend,
          narrative_arc: @dimensions[:narrative].arc_progress,
          environment: environment_state
        }
      end

      def environment_state
        case @dimensions[:progression].trend
        when :increasing then :progressing
        when :decreasing then :regressing
        else :looping
        end
      end

      def reset_rumination!
        @dimensions[:rumination].reset! if @active
      end

      def pause_lucidity_decay!
        @dimensions[:lucidity].pause_decay! if @active
      end

      def heal_lucidity!(amount)
        @dimensions[:lucidity].heal!(amount) if @active
      end
    end
  end
end
