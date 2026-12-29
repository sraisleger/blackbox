module Blackbox
  module Crownfall
    module Tool
      class GetSupplyInfo < Blackbox::Tool::BaseTool
        name "crownfall_get_supply_info"
        description "Get your faction's supply info: treasury, upkeep, projected income, unit cap headroom."

        parameter :faction_id, type: 'string', required: true,
          description: "Your faction ID"

        def self.execute(faction_id:, **)
          supply = Blackbox::Crownfall::Tool.current_supply
          game = Blackbox::Crownfall::Tool.current_game

          return { error: "No game context available" } unless supply && game

          treasury = supply.treasury_of(faction_id)
          unit_cap = supply.unit_cap_for(faction_id)

          faction = game.factions.find { |f| f.id == faction_id }
          total_units = faction ? faction.territories.sum(&:units) : 0

          income = faction ? faction.territories.sum(&:base_yield) : 0
          upkeep = total_units * (supply.upkeep_rates[faction_id] || 1)

          {
            treasury: treasury,
            total_units: total_units,
            unit_cap: unit_cap,
            cap_headroom: unit_cap - total_units,
            projected_income: income,
            upkeep_cost: upkeep,
            net_income: income - upkeep
          }
        end
      end
    end
  end
end
