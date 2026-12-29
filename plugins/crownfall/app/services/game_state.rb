module Blackbox
  module Crownfall
    class GameState
      attr_reader :turn_number, :phase, :era, :your_faction_id, :your_territories,
                  :your_units, :your_treasury, :visible_factions, :diplomacy_ledger,
                  :map_snapshot, :action_history, :your_tech_tier, :your_pp,
                  :your_cc, :your_capital_id, :diplomatic_channels,
                  :sub_commander_reports, :map

      def initialize(**attrs)
        attrs.each { |k, v| instance_variable_set("@#{k}", v) }
      end

      def to_prompt_hash
        {
          turn: @turn_number,
          step: @phase.to_s,
          era: @era.to_s,
          your_faction: @your_faction_id,
          your_territories: @your_territories&.map do |t|
            units = t.units.is_a?(Hash) ? t.units : { ground: t.units }
            { id: t.id, name: t.name, units: units, region: t.region,
              fortification: t.fortification_level, is_capital: t.is_capital,
              terrain: t.terrain_type, allegiance: t.allegiance_to(@your_faction_id) }
          end,
          your_treasury: @your_treasury,
          your_tech_tier: @your_tech_tier,
          your_production_points: @your_pp,
          your_command_capacity: @your_cc,
          your_capital: @your_capital_id,
          rivals: @visible_factions&.map do |f|
            { id: f[:id], territories: f[:territory_count],
              strength: f[:estimated_strength],
              at_war_with_you: f[:at_war_with]&.include?(@your_faction_id),
              tech_tier: f[:tech_tier], treasury: f[:treasury_estimate] }
          end,
          diplomacy: @diplomacy_ledger,
          diplomatic_channels: @diplomatic_channels,
          sub_commander_reports: @sub_commander_reports,
          map: @map_snapshot,
          recent_actions: @action_history&.last(10)
        }
      end
    end
  end
end
