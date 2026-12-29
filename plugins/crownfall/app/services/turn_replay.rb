module Blackbox
  module Crownfall
    class TurnReplay
      def initialize
        @turns = []
        subscribe_to_events!
      end

      def replay
        @turns.map { |t| format_turn(t) }.join("\n\n")
      end

      def last_turn_summary
        return "No turns recorded" if @turns.empty?
        format_turn(@turns.last)
      end

      private

      def subscribe_to_events!
        Blackbox::EventBus.subscribe('crownfall.turn_started') do |e|
          @turns << { turn: e.data[:turn_number], era: e.data[:era], phases: {} }
        end

        Blackbox::EventBus.subscribe('crownfall.phase_started') do |e|
          turn = @turns.find { |t| t[:turn] == e.data[:turn_number] }
          turn[:phases][e.data[:phase]] = [] if turn
        end

        Blackbox::EventBus.subscribe('crownfall.diplomacy_action') do |e|
          add_to_phase(e.data[:turn_number], 'diplomacy', e.data)
        end

        Blackbox::EventBus.subscribe('crownfall.production') do |e|
          add_to_phase(e.data[:turn_number], 'production', e.data)
        end

        Blackbox::EventBus.subscribe('crownfall.combat') do |e|
          add_to_phase(e.data[:turn_number], 'movement_attack', e.data)
        end

        Blackbox::EventBus.subscribe('crownfall.territory_changed') do |e|
          add_to_phase(e.data[:turn_number], 'resolution', e.data)
        end

        Blackbox::EventBus.subscribe('crownfall.faction_eliminated') do |e|
          add_to_phase(e.data[:turn_number], 'resolution', e.data)
        end

        Blackbox::EventBus.subscribe('crownfall.era_advanced') do |e|
          turn = @turns.last
          turn[:era] = e.data[:era] if turn
        end
      end

      def add_to_phase(turn_number, phase, data)
        turn = @turns.find { |t| t[:turn] == turn_number }
        return unless turn
        (turn[:phases][phase] ||= []) << data
      end

      def format_turn(turn)
        lines = []
        lines << "=== Turn ##{turn[:turn]} — Era: #{turn[:era]&.capitalize} ==="

        if turn[:phases]['diplomacy']&.any?
          lines << "--- Diplomacy ---"
          turn[:phases]['diplomacy'].each do |d|
            lines << "  #{d[:faction_id]}: #{d[:action_type]} -> #{d[:target]}"
          end
        end

        if turn[:phases]['production']&.any?
          lines << "--- Production ---"
          turn[:phases]['production'].each do |p|
            lines << "  #{p[:faction_id]} built #{p[:units_built]} units (#{p[:cost]} gold)"
          end
        end

        if turn[:phases]['movement_attack']&.any?
          lines << "--- Combat ---"
          turn[:phases]['movement_attack'].each do |c|
            lines << "  #{c[:attacker_id]} attacked #{c[:defender_id]} at #{c[:territory_id]} — #{c[:result]} (A loss: #{c[:attacker_losses]}, D loss: #{c[:defender_losses]})"
          end
        end

        if turn[:phases]['resolution']&.any?
          lines << "--- Resolution ---"
          turn[:phases]['resolution'].each do |r|
            if r[:faction_id]
              lines << "  #{r[:faction_id]} eliminated!"
            elsif r[:territory_id]
              lines << "  #{r[:territory_id]}: #{r[:from]} -> #{r[:to]}"
            end
          end
        end

        lines.join("\n")
      end
    end
  end
end
