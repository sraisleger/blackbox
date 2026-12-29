module Blackbox
  module VaultRace
    module Tool
      class RequestHint < Blackbox::Tool::BaseTool
        name "escape_request_hint"
        description "Burn a hint token for a nudge on a puzzle. " \
                    "Costs race time — use sparingly. Hints are shared team-wide."

        parameter :puzzle_id, type: 'string', required: true,
          description: "The puzzle ID to get a hint for"

        def self.execute(puzzle_id:, **)
          engine = current_engine
          agent_id = current_agent_id

          engine.use_hint!(puzzle_id, agent_id)
        end
      end
    end
  end
end
