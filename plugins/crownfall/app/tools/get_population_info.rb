module Blackbox
  module Crownfall
    module Tool
      class GetPopulationInfo < Blackbox::Tool::BaseTool
        name "crownfall_get_population_info"
        description "Returns allegiance scores and population sentiment for your territories and visible rival territories."

        def self.execute(territory_id: nil, **_opts)
          map = current_map
          faction_id = current_faction_id

          return { error: "No game context" } unless map && faction_id

          if territory_id
            t = map.territories[territory_id.to_s] || map.territories[territory_id]
            return { error: "Territory not found" } unless t
            return territory_allegiance_detail(t, faction_id)
          end

          owned = map.owned_by(faction_id)
          {
            your_territories: owned.map do |t|
              {
                id: t.id,
                name: t.name,
                allegiance: t.allegiance_to(faction_id),
                allegiance_label: allegiance_label(t.allegiance_to(faction_id)),
                population: t.population,
                fortification: t.fortification_level,
                is_capital: t.is_capital,
                revolt_risk: t.allegiance_to(faction_id) < 0.2 ? "High" : "Low"
              }
            end
          }
        end

        def self.territory_allegiance_detail(t, faction_id)
          {
            id: t.id,
            name: t.name,
            owner: t.owner_id,
            allegiance_to_owner: t.allegiance_to(t.owner_id),
            your_allegiance: t.allegiance_to(faction_id),
            population: t.population,
            fortification: t.fortification_level,
            terrain: t.terrain_type,
            is_capital: t.is_capital
          }
        end

        def self.allegiance_label(score)
          return :loyal if score >= 0.8
          return :content if score >= 0.5
          return :restless if score >= 0.3
          :rebellious
        end
      end
    end
  end
end
