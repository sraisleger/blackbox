module Blackbox
  module Crownfall
    class Map
      attr_reader :territories, :adjacency, :regions

      def initialize(territories:, adjacency:, region_bonuses:)
        @territories = territories.each_with_object({}) { |t, h| h[t.id] = t }
        @adjacency = adjacency
        @region_bonuses = region_bonuses
      end

      def neighbors_of(territory_id)
        @adjacency.fetch(territory_id.to_s, @adjacency.fetch(territory_id, []))
      end

      def owned_by(faction_id)
        @territories.values.select { |t| t.owner_id == faction_id }
      end

      def region_fully_controlled?(region, faction_id)
        region_territories = @territories.values.select { |t| t.region == region }
        region_territories.all? { |t| t.owner_id == faction_id }
      end

      def region_bonus_for(region)
        @region_bonuses.fetch(region, 0)
      end

      def capital_of(faction_id)
        @territories.values.find { |t| t.is_capital && t.owner_id == faction_id }
      end

      def all_capitals
        @territories.values.select(&:is_capital)
      end

      def clusters_for(faction_id)
        owned = owned_by(faction_id)
        return [] if owned.empty?

        visited = Set.new
        clusters = []

        owned.each do |territory|
          next if visited.include?(territory.id)

          cluster = []
          queue = [territory.id]
          visited << territory.id

          until queue.empty?
            tid = queue.shift
            t = @territories[tid.to_s] || @territories[tid]
            next unless t && t.owner_id == faction_id

            cluster << tid
            neighbors_of(tid).each do |nid|
              nt = @territories[nid.to_s] || @territories[nid]
              if nt && nt.owner_id == faction_id && !visited.include?(nid)
                visited << nid
                queue << nid
              end
            end
          end

          clusters << cluster
        end

        clusters
      end

      def regions_controlled_by(faction_id)
        @region_bonuses.keys.count do |region|
          region_fully_controlled?(region, faction_id)
        end
      end

      def territories_by_pp(faction_id)
        owned_by(faction_id).sort_by(&:production_points).reverse
      end
    end
  end
end
