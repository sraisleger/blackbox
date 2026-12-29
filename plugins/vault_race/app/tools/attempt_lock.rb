module Blackbox
  module VaultRace
    module Tool
      class AttemptLock < Blackbox::Tool::BaseTool
        name "escape_attempt_lock"
        description "Attempt to solve a puzzle/lock with a proposed answer. " \
                    "Wrong attempts don't eliminate you but do cost race time."

        parameter :puzzle_id, type: 'string', required: true,
          description: "The puzzle/lock ID to attempt"
        parameter :answer, type: 'string', required: true,
          description: "Your proposed answer to the puzzle"

        def self.execute(puzzle_id:, answer:, **)
          engine = current_engine
          agent_id = current_agent_id

          puzzle = engine.puzzle(puzzle_id)
          return { error: "no such puzzle" } unless puzzle

          unless puzzle.satisfiable?(engine.inventory, engine.known_clues_for_team)
            return { success: false, reason: "missing required items or clues" }
          end

          if puzzle.check(answer)
            engine.lock_state.solve!(puzzle_id, solved_by: agent_id, tick: engine.tick)
            VaultRaceEvents.publish_puzzle_solved(engine.team_id, puzzle_id, agent_id, engine.tick)
            { success: true, message: "Solved! #{engine.newly_opened_exits(puzzle_id)}" }
          else
            engine.record_failed_attempt!(puzzle_id, agent_id)
            VaultRaceEvents.publish_puzzle_failed(engine.team_id, puzzle_id, agent_id, engine.tick)
            { success: false, reason: "incorrect" }
          end
        end
      end
    end
  end
end
