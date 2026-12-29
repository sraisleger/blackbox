module Blackbox
  module Crownfall
    class GameLogger
      def initialize(log_file:)
        @log_file = log_file
        @current_turn = {}
        subscribe_to_events!
      end

      private

      def subscribe_to_events!
        Blackbox::EventBus.subscribe('crownfall.turn_started') { |e| @current_turn = { turn: e.data[:turn_number], era: e.data[:era] } }
        Blackbox::EventBus.subscribe('crownfall.diplomacy_action') { |e| (@current_turn[:diplomacy] ||= []) << e.data }
        Blackbox::EventBus.subscribe('crownfall.production') { |e| (@current_turn[:production] ||= []) << e.data }
        Blackbox::EventBus.subscribe('crownfall.combat') { |e| (@current_turn[:combats] ||= []) << e.data }
        Blackbox::EventBus.subscribe('crownfall.territory_changed') { |e| (@current_turn[:territory_changes] ||= []) << e.data }
        Blackbox::EventBus.subscribe('crownfall.faction_eliminated') { |e| (@current_turn[:eliminations] ||= []) << e.data }
        Blackbox::EventBus.subscribe('crownfall.era_advanced') { |e| @current_turn[:era] = e.data[:era] }
        Blackbox::EventBus.subscribe('crownfall.diplomatic_cable') { |e| (@current_turn[:cables] ||= []) << e.data }
        Blackbox::EventBus.subscribe('crownfall.game_completed') do |e|
          @current_turn[:final_results] = e.data[:final_results]
          flush!
        end
      end

      def flush!
        return if @current_turn.empty?
        require 'json'
        File.open(@log_file, 'a') { |f| f.puts(JSON.generate(@current_turn)) }
        @current_turn = {}
      end
    end
  end
end
