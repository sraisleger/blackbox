module Blackbox
  module VaultRace
    class TestBot < EscapeAgent
      def initialize(id:, name:, role:, team_id:, current_room_id:)
        super(id: id, name: name, role: role, team_id: team_id,
              current_room_id: current_room_id,
              profile: nil, provider: nil, profile_name: 'test_bot')
      end

      def decide(room_state)
        case room_state.phase
        when :exploration
          if rand < 0.5
            obj = room_state.current_room&.objects&.sample
            obj ? [Action.inspect(obj[:id])] : [Action.wait]
          else
            exits = room_state.current_room&.open_exits(room_state.lock_state) || []
            exits.empty? ? [Action.wait] : [Action.move(exits.sample[:direction])]
          end
        when :deduction, :time_pressure, :endgame
          puzzle = room_state.active_puzzles&.sample
          if puzzle && rand < 0.3
            [Action.attempt(puzzle.id, "test_answer")]
          else
            [Action.wait]
          end
        else
          [Action.wait]
        end
      end
    end
  end
end
