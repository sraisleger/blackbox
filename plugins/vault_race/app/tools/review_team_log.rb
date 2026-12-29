module Blackbox
  module VaultRace
    module Tool
      class ReviewTeamLog < Blackbox::Tool::BaseTool
        name "escape_review_team_log"
        description "Read the team's shared discovery log to catch up on what teammates found."

        def self.execute(**)
          engine = current_engine
          {
            entries: engine.team_log.last(20),
            shared_clues: engine.known_clue_ids_for_team,
            total_entries: engine.team_log.size
          }
        end
      end
    end
  end
end
