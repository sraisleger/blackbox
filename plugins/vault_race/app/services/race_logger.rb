module Blackbox
  module VaultRace
    class RaceLogger
      def initialize(log_file:)
        @log_file = log_file
        @entries = []
        subscribe_to_events!
      end

      private

      def subscribe_to_events!
        EventBus.subscribe('vault_race.tick_started') { |e| @current_tick = e.data }
        EventBus.subscribe('vault_race.agent_action') { |e| @entries << e.data }
        EventBus.subscribe('vault_race.clue_found') { |e| @entries << e.data }
        EventBus.subscribe('vault_race.clue_shared') { |e| @entries << e.data }
        EventBus.subscribe('vault_race.puzzle_solved') { |e| @entries << e.data }
        EventBus.subscribe('vault_race.puzzle_failed') { |e| @entries << e.data }
        EventBus.subscribe('vault_race.hint_used') { |e| @entries << e.data }
        EventBus.subscribe('vault_race.rival_signal') { |e| @entries << e.data }
        EventBus.subscribe('vault_race.items_combined') { |e| @entries << e.data }
        EventBus.subscribe('vault_race.narrative') { |e| @entries << e.data }
      end
    end
  end
end
