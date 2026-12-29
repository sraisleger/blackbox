module Blackbox
  module VaultRace
    class RoomState
      attr_reader :tick, :phase, :current_room, :teammates_in_room, :team_inventory,
                  :known_clues, :discovered_clues, :active_puzzles, :your_role, :hints_available,
                  :team_log, :rival_pressure, :lock_state

      def initialize(**attrs)
        attrs.each { |k, v| instance_variable_set("@#{k}", v) }
      end

      def to_prompt_hash
        {
          tick: @tick, phase: @phase.to_s,
          current_room: @current_room.name,
          teammates_here: @teammates_in_room,
          team_inventory: @team_inventory.item_ids,
          known_clues: @known_clues.map(&:text),
          active_puzzles: @active_puzzles.map { |p| { id: p.id, description: p.description } },
          your_role: @your_role.to_s.upcase,
          hints_available: @hints_available,
          recent_team_log: @team_log.last(5),
          rival_signal: @rival_pressure
        }
      end
    end
  end
end
