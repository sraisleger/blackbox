module Blackbox
  module VaultRace
    module Tool
      class ShareClue < Blackbox::Tool::BaseTool
        name "escape_share_clue"
        description "Broadcast a clue you've discovered to the rest of your team's shared log."

        parameter :clue_id, type: 'string', required: true,
          description: "The clue ID to share with your team"

        def self.execute(clue_id:, **)
          engine = current_engine
          agent_id = current_agent_id

          clue = engine.clue(clue_id)
          return { error: "unknown clue" } unless clue

          engine.team_log.append(agent_id: agent_id, type: :clue_shared, clue: clue.text, tick: engine.tick)
          VaultRaceEvents.publish_clue_shared(engine.team_id, agent_id, clue_id, engine.tick)
          { success: true, broadcast_to: engine.teammates_of(agent_id) }
        end
      end
    end
  end
end
