module Blackbox
  module Crownfall
    module Tool
      class EvaluateBoardState < Blackbox::Tool::BaseTool
        name "crownfall_evaluate_board_state"
        description "Evaluate your faction's overall strategic position on a 0-100 scale, " \
                    "factoring territory count, region control bonuses, treasury, and unit strength."

        parameter :faction_id, type: 'string', required: true,
          description: "Your faction ID"

        def self.execute(faction_id:, **)
          game = Blackbox::Crownfall::Tool.current_game
          map = Blackbox::Crownfall::Tool.current_map
          supply = Blackbox::Crownfall::Tool.current_supply

          return { error: 'No game context' } unless game && map && supply

          faction = game.factions.find { |f| f.id == faction_id }
          return { error: "Faction not found: #{faction_id}" } unless faction

          territory_count = faction.territories.size
          total_units = faction.territories.sum(&:units)
          treasury = supply.treasury_of(faction_id)

          score = compute_position_score(territory_count, total_units, treasury, faction, map)
          bonuses = region_bonuses_for(faction, map)

          {
            position_score: score,
            territory_count: territory_count,
            region_bonuses_held: bonuses,
            treasury: treasury,
            assessment: describe_position(score)
          }
        end

        def self.compute_position_score(territory_count, total_units, treasury, faction, map)
          t_score = (territory_count.to_f / 24 * 40).clamp(0, 40)
          u_score = (total_units.to_f / 200 * 30).clamp(0, 30)
          tr_score = (treasury.to_f / 1000 * 20).clamp(0, 20)
          r_bonus = region_bonuses_for(faction, map).sum { |r| r[:bonus] }
          r_score = (r_bonus.to_f / 50 * 10).clamp(0, 10)
          (t_score + u_score + tr_score + r_score).round(1)
        end

        def self.region_bonuses_for(faction, map)
          bonuses = []
          faction.territories.map(&:region).uniq.each do |region|
            if map.region_fully_controlled?(region, faction.id)
              bonuses << { region: region, bonus: map.region_bonus_for(region) }
            end
          end
          bonuses
        end

        def self.describe_position(score)
          case score
          when 0..25 then "Weak — consider consolidating or seeking a pact"
          when 26..50 then "Contested — roughly even footing"
          when 51..75 then "Strong — favorable position to press advantage"
          else "Dominant — well-positioned for aggressive expansion"
          end
        end
      end
    end
  end
end
