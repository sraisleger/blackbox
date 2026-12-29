# frozen_string_literal: true

module Llminull
  module GameEvents
    class << self
      def publish_game_started
        Blackbox::EventBus.publish("llminull.game_started", {})
      end

      def publish_awaiting_input
        Blackbox::EventBus.publish("llminull.awaiting_input", {})
      end

      def publish_narration(text)
        Blackbox::EventBus.publish("llminull.narrator_message", { text: text })
      end

      def publish_effect(effect_type)
        Blackbox::EventBus.publish("llminull.effect_triggered", { type: effect_type })
      end

      def publish_hook_inspected(room_id, hook_id, interaction)
        Blackbox::EventBus.publish("llminull.hook_inspected", {
          room_id: room_id,
          hook_id: hook_id,
          interaction: interaction
        })
      end

      def publish_room_entered(room_id)
        Blackbox::EventBus.publish("llminull.room_entered", { room_id: room_id })
      end

      def publish_room_exited(room_id)
        Blackbox::EventBus.publish("llminull.room_exited", { room_id: room_id })
      end

      def publish_hallway_transition(from, to)
        Blackbox::EventBus.publish("llminull.hallway_transition", { from: from, to: to })
      end

      def publish_environment_changed(state)
        Blackbox::EventBus.publish("llminull.environment_changed", { state: state })
      end

      def publish_strategy_judged(input, positive, response)
        Blackbox::EventBus.publish("llminull.strategy_judged", {
          input: input,
          positive: positive,
          response: response
        })
      end

      def publish_game_completed(result, narrative_arc)
        Blackbox::EventBus.publish("llminull.game_completed", {
          result: result,
          narrative_arc: narrative_arc
        })
      end
    end
  end
end
