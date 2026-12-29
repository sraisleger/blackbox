module Blackbox
  module Crownfall
    module Tool
      class GetDiplomacyStatus < Blackbox::Tool::BaseTool
        name "crownfall_get_diplomacy_status"
        description "Get your diplomatic status with all other factions: active pacts, pending proposals, betrayal history."

        parameter :faction_id, type: 'string', required: true,
          description: "Your faction ID"

        def self.execute(faction_id:, **)
          game = Blackbox::Crownfall::Tool.current_game

          return { error: "No game context available" } unless game

          faction = game.factions.find { |f| f.id == faction_id }
          return { error: "Faction not found: #{faction_id}" } unless faction

          statuses = game.factions.reject { |f| f.id == faction_id }.map do |other|
            pact = faction.active_pacts[other.id]
            at_war = faction.at_war_with.include?(other.id)

            {
              faction_id: other.id,
              name: other.name,
              status: pact ? 'pact' : (at_war ? 'at_war' : 'neutral'),
              pact_terms: pact,
              at_war: at_war
            }
          end

          { diplomacy_status: statuses }
        end
      end
    end
  end
end
