module Blackbox
  module Crownfall
    module Tool
      class GetTechInfo < Blackbox::Tool::BaseTool
        name "crownfall_get_tech_info"
        description "Returns your faction's tech tier, tech investment progress, current era, and era modifier."

        def self.execute(**_opts)
          game = current_game
          supply = current_supply
          faction_id = current_faction_id

          return { error: "No game context" } unless game && supply && faction_id

          {
            your_tech_tier: supply.tech_tier_for(faction_id),
            tech_multiplier: supply.tech_multiplier_for(faction_id),
            tech_investment: supply.tech_investments[faction_id] || 0,
            next_tier_cost: SupplyManager::TECH_COSTS[supply.tech_tier_for(faction_id) + 1],
            current_era: game.era.to_s,
            era_modifier: game.era_modifier,
            production_points: supply.pp_of(faction_id)
          }
        end
      end
    end
  end
end
