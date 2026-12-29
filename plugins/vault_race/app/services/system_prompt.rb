module Blackbox
  module VaultRace
    class SystemPrompt
      def self.build(profile:, room_state:)
        [
          role_section(profile),
          game_rules_section,
          current_situation_section(room_state),
          available_actions_section,
          tool_guidance_section(profile),
          output_format_section
        ].join("\n\n---\n\n")
      end

      def self.role_section(profile)
        instructions = if profile.respond_to?(:instructions)
                         Array(profile.instructions).join("\n\n")
                       else
                         profile::INSTRUCTIONS
                       end
        <<~PROMPT
          ## Your Role
          #{instructions}
        PROMPT
      end

      def self.game_rules_section
        <<~PROMPT
          ## Game Rules
          - You and two teammates are in a shared escape room. A rival team is
            racing through the same layout in a separate instance.
          - Doors unlock when their linked puzzle is solved.
          - Items can be combined; some combinations produce new tools.
          - Clues you find are private until you SHARE_CLUE — teammates can't
            act on what they don't know.
          - The team that solves the final vault door first wins.
        PROMPT
      end

      def self.current_situation_section(rs)
        room = rs.current_room
        objects_list = room&.objects&.map { |o| "  - #{o[:id]} (#{o[:name]})" }&.join("\n") || "  (none)"
        exits_list = room&.exits&.map do |e|
          locked = e[:locked_by_puzzle_id] && !rs.lock_state&.solved?(e[:locked_by_puzzle_id])
          status = locked ? "LOCKED (puzzle: #{e[:locked_by_puzzle_id]})" : "open"
          "  - #{e[:direction]} -> #{e[:target_room_id]} [#{status}]"
        end&.join("\n") || "  (none)"
        puzzles_list = rs.active_puzzles&.map { |p| "  - #{p.id}: #{p.description}" }&.join("\n") || "  (none)"

        <<~PROMPT
          ## Current Situation
          - Tick ##{rs.tick} | Phase: #{rs.phase.to_s.upcase}
          - Room: #{room&.name || 'unknown'}
          - Teammates here: #{rs.teammates_in_room.join(', ')}
          - Team inventory: #{rs.team_inventory.item_ids.join(', ')}
          - Known clues (shared by team): #{rs.known_clues.map { |c| "[#{c.id}] #{c.text}" }.join('; ')}
          - Your discovered clues (use SHARE_CLUE <clue_id> to share): #{(rs.discovered_clues || []).map { |c| "[#{c.id}] #{c.text}" }.join('; ')}
          - Your role: #{rs.your_role.to_s.upcase}
          - Hint tokens available: #{rs.hints_available}
          - Rival signal: #{rs.rival_pressure[:ahead_or_behind]} (gap: #{rs.rival_pressure[:gap_estimate]})

          ### Objects in this room (use INSPECT with the id):
          #{objects_list}

          ### Exits (use MOVE with the direction):
          #{exits_list}

          ### Puzzles here (use ATTEMPT with the puzzle id):
          #{puzzles_list}

          ## Recent Team Log
          #{rs.team_log.last(5).join("\n")}
        PROMPT
      end

      def self.available_actions_section
        <<~PROMPT
          ## Available Actions
          MOVE <exit>, INSPECT <object>, COMBINE <item_a> <item_b>,
          SHARE_CLUE <clue_id>, ATTEMPT <puzzle_id> <answer>,
          REQUEST_HINT <puzzle_id>, WAIT

          You MUST end your response with exactly: ACTION: <your_action>
        PROMPT
      end

      def self.tool_guidance_section(profile)
        tools = if profile.respond_to?(:allowed_tools)
                  profile.allowed_tools == :all ? :all : Array(profile.allowed_tools)
                else
                  []
                end
        tool_list = tools == :all ? "All registered tools" : tools.map { |t| "- #{t}" }.join("\n")
        <<~PROMPT
          ## Available Tools
          #{tool_list}

          Coordinate through SHARE_CLUE and REVIEW_TEAM_LOG rather than acting alone —
          a teammate may already have what you need.
        PROMPT
      end

      def self.output_format_section
        <<~PROMPT
          ## Output Format
          Briefly explain your reasoning (2-4 sentences), then end with:
          ACTION: <action>
        PROMPT
      end
    end
  end
end
