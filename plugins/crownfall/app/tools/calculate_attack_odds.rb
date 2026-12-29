module Blackbox
  module Crownfall
    module Tool
      class CalculateAttackOdds < Blackbox::Tool::BaseTool
        name "crownfall_calculate_attack_odds"
        description "Estimate the probability of successfully capturing a target territory " \
                    "given your attacking force and the defender's known strength."

        parameter :territory_id, type: 'string', required: true, description: "Target territory ID"
        parameter :attacking_units, type: 'number', required: true, description: "Number of units you plan to attack with"

        def self.execute(territory_id:, attacking_units:, **)
          map = Blackbox::Crownfall::Tool.current_map
          game = Blackbox::Crownfall::Tool.current_game

          return { error: 'No game context' } unless map && game

          territory = map.territories[territory_id.to_s] || map.territories[territory_id]
          return { error: "Territory not found: #{territory_id}" } unless territory

          probability = CombatResolver.win_probability(
            attacker_units: attacking_units,
            defender_units: territory.units,
            defensibility: territory.defensibility,
            era_modifier: game.era_modifier
          )

          {
            win_probability: probability.round(3),
            win_probability_percent: (probability * 100).round(1),
            defender_units: territory.units,
            defensibility: territory.defensibility,
            recommendation: probability >= 0.6 ? "Favorable attack" : "Risky — consider reinforcing first"
          }
        end
      end
    end
  end
end
