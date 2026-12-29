module Blackbox
  module VaultRace
    class TeamLog
      attr_reader :entries

      def initialize
        @entries = []
        @shared_clue_ids = []
      end

      def append(agent_id:, type:, **data)
        entry = { agent_id: agent_id, type: type, **data }
        @entries << entry
        if type == :clue_shared && data[:clue_id]
          @shared_clue_ids << data[:clue_id] unless @shared_clue_ids.include?(data[:clue_id])
        end
        entry
      end

      def shared_clue_ids
        @shared_clue_ids.dup
      end

      def last(n)
        @entries.last(n).map { |e| "[#{e[:agent_id]}] #{e[:type]}: #{e[:clue] || e[:result] || e[:target] || ''}" }
      end

      def size
        @entries.size
      end
    end

    class RoomEngine
      attr_reader :team_id, :tick, :lock_state, :inventory, :team_log,
                  :rooms, :puzzles, :clues, :discovered_clue_ids, :agent_positions

      def initialize(team_id, floor_plan)
        @team_id = team_id
        @rooms = floor_plan.build_rooms
        @puzzles = floor_plan.build_puzzles
        @clues = floor_plan.build_clues
        @lock_state = LockState.new
        @inventory = Inventory.new
        @team_log = TeamLog.new
        @tick = 0
        @rival_signal = { ahead_or_behind: :even, gap_estimate: :unknown }
        @failed_attempts = {}
        @discovered_clue_ids = []
        @agent_positions = {}
        @hint_tokens_remaining = 3
      end

      def tick!; @tick += 1; end

      def puzzle(id) = @puzzles[id.to_sym]
      def clue(id) = @clues[id.to_s] || @clues[id.to_sym]
      def room(id) = @rooms[id.to_sym]

      def set_rival_signal(direction, gap)
        @rival_signal = { ahead_or_behind: direction, gap_estimate: gap }
      end

      def rival_signal = @rival_signal

      def hints_available = @hint_tokens_remaining

      def known_clues_for_team
        @team_log.shared_clue_ids.map { |id| @clues[id] || @clues[id.to_sym] }.compact
      end

      def known_clue_ids_for_team
        @team_log.shared_clue_ids
      end

      def record_failed_attempt!(puzzle_id, agent_id)
        @failed_attempts[puzzle_id] ||= []
        @failed_attempts[puzzle_id] << { agent_id: agent_id, at_tick: @tick }
      end

      def newly_opened_exits(puzzle_id)
        opened = []
        @rooms.each_value do |room|
          room.exits.each do |exit|
            if exit[:locked_by_puzzle_id] == puzzle_id
              opened << "#{room.name} -> #{exit[:direction]} (now open)"
            end
          end
        end
        opened.empty? ? "New paths may be available." : opened.join("; ")
      end

      def discover_clue!(clue_id, agent_id)
        return { success: false, reason: "already discovered" } if @discovered_clue_ids.include?(clue_id)
        @discovered_clue_ids << clue_id
        clue = self.clue(clue_id)
        return { success: false, reason: "unknown clue" } unless clue

        if clue.text.include?("wire")
          @inventory.add("wire", holder: agent_id)
        elsif clue.text.include?("battery")
          @inventory.add("battery", holder: agent_id)
        elsif clue.text.include?("cloth")
          @inventory.add("cloth", holder: agent_id)
        end

        @team_log.append(agent_id: agent_id, type: :clue_found, clue_id: clue_id, clue: clue.text, tick: @tick)
        VaultRaceEvents.publish_clue_found(@team_id, agent_id, clue_id, @tick)
        { success: true, clue_id: clue_id, text: clue.text }
      end

      def share_clue!(clue_id, agent_id)
        clue = self.clue(clue_id)
        return { success: false, reason: "unknown clue" } unless clue
        @team_log.append(agent_id: agent_id, type: :clue_shared, clue_id: clue_id, clue: clue.text, tick: @tick)
        VaultRaceEvents.publish_clue_shared(@team_id, agent_id, clue_id, @tick)
        { success: true, clue_id: clue_id, broadcast_to: teammates_of(agent_id) }
      end

      def combine_items!(item_a, item_b, agent_id)
        result = @inventory.combine(item_a, item_b)
        if result[:success]
          @team_log.append(agent_id: agent_id, type: :items_combined, result: "#{item_a}+#{item_b} -> #{result[:produced]}", tick: @tick)
          VaultRaceEvents.publish_items_combined(@team_id, agent_id, item_a, item_b, result[:produced], @tick)
        end
        result
      end

      def attempt_puzzle!(puzzle_id, answer, agent_id)
        puzzle = self.puzzle(puzzle_id)
        return { success: false, reason: "no such puzzle" } unless puzzle

        unless puzzle.satisfiable?(@inventory, known_clues_for_team)
          return { success: false, reason: "missing required items or clues" }
        end

        if puzzle.check(answer)
          @lock_state.solve!(puzzle_id, solved_by: agent_id, tick: @tick)
          VaultRaceEvents.publish_puzzle_solved(@team_id, puzzle_id, agent_id, @tick)
          { success: true, message: "Solved! #{newly_opened_exits(puzzle_id)}" }
        else
          record_failed_attempt!(puzzle_id, agent_id)
          VaultRaceEvents.publish_puzzle_failed(@team_id, puzzle_id, agent_id, @tick)
          { success: false, reason: "incorrect" }
        end
      end

      def use_hint!(puzzle_id, agent_id)
        puzzle = self.puzzle(puzzle_id)
        return { error: "no such puzzle" } unless puzzle
        return { error: "no hint tokens remaining" } if @hint_tokens_remaining <= 0

        tier = @lock_state.hints_used(puzzle_id)
        return { error: "no more hints for this puzzle" } if tier >= puzzle.hint_tiers.size

        @lock_state.use_hint!(puzzle_id)
        @hint_tokens_remaining -= 1
        hint_text = puzzle.hint_tiers[tier]
        @team_log.append(agent_id: agent_id, type: :hint_used, clue: hint_text, tick: @tick)
        VaultRaceEvents.publish_hint_used(@team_id, puzzle_id, tier + 1, @tick)
        { success: true, tier: tier + 1, hint: hint_text }
      end

      def move_agent!(agent, direction)
        current_room = room(agent.current_room_id)
        return { success: false, reason: "no such room" } unless current_room

        exit = current_room.exits.find { |e| e[:direction] == direction.to_sym }
        return { success: false, reason: "no exit in that direction" } unless exit

        if exit[:locked_by_puzzle_id] && !@lock_state.solved?(exit[:locked_by_puzzle_id])
          return { success: false, reason: "exit is locked (puzzle: #{exit[:locked_by_puzzle_id]})" }
        end

        agent.current_room_id = exit[:target_room_id]
        @agent_positions[agent.id] = exit[:target_room_id]
        { success: true, new_room: exit[:target_room_id] }
      end

      def inspect_object!(object_id, agent_id)
        current_room = room(@agent_positions[agent_id])
        return { error: "agent not in a room" } unless current_room

        obj = current_room.objects.find { |o| o[:id] == object_id.to_s }
        return { error: "no such object here" } unless obj

        if obj[:inspectable] && obj[:clue_id]
          discover_clue!(obj[:clue_id], agent_id)
          clue = self.clue(obj[:clue_id])
          { success: true, clue_found: true, clue_id: obj[:clue_id], text: clue&.text }
        else
          { success: true, clue_found: false, description: "You see a #{obj[:name]}. Nothing special." }
        end
      end

      def teammates_of(agent_id)
        @agent_positions.keys - [agent_id]
      end

      def agents_in_room(room_id)
        @agent_positions.select { |_, r| r == room_id }.keys
      end

      def set_agent_position!(agent_id, room_id)
        @agent_positions[agent_id] = room_id
      end

      def active_puzzles_in(room_id)
        current_room = room(room_id)
        return [] unless current_room
        current_room.puzzle_ids.map { |pid| puzzle(pid) }.compact
      end

      def summary
        { solved: @lock_state.solved_count, final_tick: @tick,
          hints_used: @lock_state.hints_used_total,
          failed_attempts: @failed_attempts.values.flatten.size,
          hints_remaining: @hint_tokens_remaining }
      end
    end
  end
end
