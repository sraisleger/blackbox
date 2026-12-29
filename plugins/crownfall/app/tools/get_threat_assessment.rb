module Blackbox
  module Crownfall
    module Tool
      class GetThreatAssessment < Blackbox::Tool::BaseTool
        name "crownfall_get_threat_assessment"
        description "Rank all rival factions by threat level based on proximity, strength, and recent aggression."

        parameter :faction_id, type: 'string', required: true,
          description: "Your faction ID"

        def self.execute(faction_id:, **)
          game = Blackbox::Crownfall::Tool.current_game
          map = Blackbox::Crownfall::Tool.current_map

          return { error: "No game context available" } unless game

          faction = game.factions.find { |f| f.id == faction_id }
          return { error: "Faction not found: #{faction_id}" } unless faction

          owned_ids = faction.territories.map(&:id).map(&:to_s)

          threats = game.factions.reject { |f| f.id == faction_id || f.eliminated }.map do |other|
            other_owned = other.territories.map(&:id).map(&:to_s)
            adjacent = other_owned.any? do |tid|
              map&.neighbors_of(tid)&.any? { |n| owned_ids.include?(n.to_s) }
            end
            strength = other.territories.sum(&:units)
            territory_count = other.territories.size

            threat_score = (strength * 0.5) + (territory_count * 10) + (adjacent ? 30 : 0)

            {
              faction_id: other.id,
              name: other.name,
              territory_count: territory_count,
              estimated_strength: strength,
              is_adjacent: adjacent,
              threat_score: threat_score.round(1),
              threat_level: threat_level(threat_score)
            }
          end.sort_by { |t| -t[:threat_score] }

          { threats: threats }
        end

        def self.threat_level(score)
          case score
          when 0..20 then 'low'
          when 21..50 then 'moderate'
          when 51..80 then 'high'
          else 'critical'
          end
        end
      end
    end
  end
end
