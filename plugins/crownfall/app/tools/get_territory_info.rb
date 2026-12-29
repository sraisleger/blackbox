module Blackbox
  module Crownfall
    module Tool
      class GetTerritoryInfo < Blackbox::Tool::BaseTool
        name "crownfall_get_territory_info"
        description "Get details about a specific territory: adjacency, resource yield, " \
                    "defensibility rating, current owner and unit count."

        parameter :territory_id, type: 'string', required: true,
          description: "Territory ID to inspect"

        def self.execute(territory_id:, **)
          map = Blackbox::Crownfall::Tool.current_map
          territory = map&.territories&.dig(territory_id.to_s) || map&.territories&.dig(territory_id)

          return { error: "Territory not found: #{territory_id}" } unless territory

          {
            territory_id: territory.id,
            name: territory.name,
            region: territory.region,
            owner: territory.owner_id || "unclaimed",
            units: territory.units,
            base_yield: territory.base_yield,
            defensibility: territory.defensibility,
            neighbors: map.neighbors_of(territory.id).map(&:to_s)
          }
        end
      end
    end
  end
end
