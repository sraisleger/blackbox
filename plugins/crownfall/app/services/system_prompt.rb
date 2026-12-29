module Blackbox
  module Crownfall
    class SystemPrompt
      def self.build(profile:, game_state:)
        sections = [
          role_section(profile),
          game_rules_section,
          current_situation_section(game_state),
          available_actions_section(game_state),
          tool_guidance_section(profile),
          output_format_section
        ]
        sections << sub_commander_section(game_state) if game_state.sub_commander_reports&.any?
        sections.join("\n\n---\n\n")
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

          ## Your Doctrine
          #{format_traits(profile)}
        PROMPT
      end

      def self.game_rules_section
        <<~PROMPT
          ## Game Rules (Crownfall v2)
          - Simultaneous-turn territorial conquest: all factions act at the same time
          - Each round has 4 steps: Review → Diplomacy → Command → Resolution
          - Commands are locked in before any resolution occurs — no one sees your commands before committing
          - Command Capacity (CC) limits how many move/attack/fortify commands you can issue per round
            - Base 4, +2 per fully controlled region, +1 if you hold your capital, -1 per disconnected cluster
            - Build, diplomacy, and tech investment do NOT cost CC
          - Unit types: Ground (20g, 1PP), Air (50g, 3PP, needs tech tier 2+), Naval (40g, 2PP, coastal only), Autonomous (80g, 5PP, needs tech tier 3+)
          - Technology: Invest gold to increase your tech tier (1-5), which multiplies all combat power
          - Eras advance for all factions: Bronze (1.0x) → Iron (1.3x) → Steel (1.6x)
          - Fortification: Spend 30g per level (max 5) to increase territory defensibility (+0.1 per level)
          - Fog of war: You see exact units only in border territories; distant territories show "Unknown"
            - Delegates and spies reduce fog, revealing more about rival territories
          - Capital territories: If your capital is captured and held for 3 rounds, your faction is ABSORBED
            - You can relocate your capital (costs 200g, -0.1 allegiance everywhere)
          - Population allegiance affects production and defense — keep your people loyal
          - Diplomatic channels: Send delegates (50g) to open communication, then ambassadors (100g) for pacts/trade
            - Spies (150g + 10g/round) provide intelligence or sabotage, but risk detection
          - Follow-up commands: Each attack/move can have ONE follow-up that executes only if the primary succeeds
          - You lose when you hold zero territories. Skirmish ends at round limit; Conquest ends when one faction remains
        PROMPT
      end

      def self.current_situation_section(gs)
        <<~PROMPT
          ## Current Situation
          - Round ##{gs.turn_number} | Step: #{gs.phase.to_s.upcase} | Era: #{gs.era.to_s.upcase}
          - Your treasury: #{gs.your_treasury} gold | Tech tier: #{gs.your_tech_tier || 1} | Production points: #{gs.your_pp || 0}
          - Command capacity: #{gs.your_cc || 'Unknown'} | Capital: #{gs.your_capital_id || 'None'}

          ## Your Territories
          #{format_territories(gs.your_territories, gs.your_faction_id)}

          ## Rivals
          #{format_rivals(gs.visible_factions)}

          ## Diplomatic Status
          #{format_diplomacy(gs.diplomacy_ledger)}
          #{format_channels(gs.diplomatic_channels)}

          ## Map Overview
          #{format_map(gs.map_snapshot)}

          ## Recent Actions
          #{format_history(gs.action_history)}
        PROMPT
      end

      def self.available_actions_section(gs)
        actions = case gs.phase
                  when :diplomacy then [
                    "SEND_DELEGATE <faction_id> - Open channel (50g)",
                    "ACCEPT_DELEGATE <faction_id> - Accept incoming delegate",
                    "REJECT_DELEGATE <faction_id> - Reject incoming delegate",
                    "WITHDRAW_DELEGATE <faction_id> - Close channel",
                    "SEND_AMBASSADOR <faction_id> - Upgrade to friendly relations (100g, needs delegate)",
                    "EXPEL_AMBASSADOR <faction_id> - Expel foreign ambassador",
                    "SEND_SPY <faction_id> <mission> - Send spy (150g, missions: intel/sabotage_production/sabotage_fortification/siphon_gold)",
                    "PROPOSE_PACT <faction_id> <terms> - Propose non-aggression pact",
                    "ACCEPT_PACT <faction_id> - Accept proposed pact",
                    "REJECT_PACT <faction_id> - Reject proposed pact",
                    "BREAK_PACT <faction_id> - Break existing pact (penalties!)",
                    "PROPOSE_TRADE <faction_id> - Propose trade agreement",
                    "ACCEPT_TRADE <faction_id> - Accept trade proposal",
                    "HOLD - Take no diplomatic action"
                  ]
                  when :command then [
                    "BUILD <count> - Build ground units (20g, 1PP each)",
                    "BUILD <type> <count> - Build specific unit type (ground/air/naval/autonomous)",
                    "ATTACK <territory_id> <count> - Attack enemy territory",
                    "MOVE <from_id>-><to_id> <count> - Move units between your territories",
                    "WITHDRAW <from_id>-><to_id> <count> - Withdraw from contested territory",
                    "FORTIFY <territory_id> <levels> - Increase defensibility (30g per level, max 5)",
                    "INVEST_TECH <amount> - Invest gold in technology",
                    "RELOCATE_CAPITAL <territory_id> - Move capital (200g)",
                    "HOLD - Take no action",
                    "",
                    "Follow-up commands (optional, attached to ATTACK or MOVE):",
                    "  FOLLOW_UP: ATTACK <territory_id> <count>",
                    "  FOLLOW_UP: MOVE <from_id>-><to_id> <count>"
                  ]
                  when :review then ["No actions during review — observe the board state."]
                  when :resolution then ["No actions during resolution — wait for results."]
                  else ["HOLD"]
                  end
        <<~PROMPT
          ## Available Actions This Step (#{gs.phase.to_s.upcase})
          #{actions.join("\n")}

          You may issue multiple ACTION lines this step if applicable.
          You MUST end your response with at least one line: ACTION: <action> <target> <amount>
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

          Use tools strategically for close calls — you don't need to call them
          every step. Trust your doctrine on straightforward decisions.
        PROMPT
      end

      def self.output_format_section
        <<~PROMPT
          ## Output Format
          First, explain your reasoning briefly (2-4 sentences).
          Then end with one or more action lines:
          ACTION: <action> <target> <amount>
          Optionally add a follow-up on the next line:
            FOLLOW_UP: <action> <target> <amount>
        PROMPT
      end

      def self.sub_commander_section(gs)
        reports = gs.sub_commander_reports.map do |r|
          "### #{r[:faction_id]} (#{r[:profile]})\n" +
            "Territories: " + r[:territories].map { |t| "#{t[:id]} (#{t[:units]} units)" }.join(", ")
        end.join("\n\n")
        <<~PROMPT
          ## Sub-Commander Reports
          Your absorbed factions provide intelligence from their sectors:
          #{reports}
        PROMPT
      end

      def self.format_traits(profile)
        traits = if profile.respond_to?(:metadata)
          profile.metadata&.dig(:crownfall_traits) || profile.metadata&.dig(:crownfall_traits)
        elsif profile.respond_to?(:traits)
          profile.traits
        else
          {}
        end
        return "No doctrine data" if traits.nil? || traits.empty?
        if traits.is_a?(Hash)
          traits.map { |k, v| "- #{k}: #{v}" }.join("\n")
        else
          traits.map { |t| "- #{t}" }.join("\n")
        end
      end

      def self.format_territories(territories, faction_id)
        return "No territories" unless territories&.any?
        territories.map do |t|
          units = t.units.is_a?(Hash) ? t.units : { ground: t.units }
          unit_str = units.map { |type, n| "#{n} #{type}" if n > 0 }.compact.join(", ")
          cap = t.is_capital ? " ★ CAPITAL" : ""
          fort = t.fortification_level && t.fortification_level > 0 ? " [Fort: #{t.fortification_label}]" : ""
          alleg = t.allegiance_to(faction_id).round(2) if t.respond_to?(:allegiance_to)
          "- #{t.id} (#{t.name}, #{t.region}, #{t.terrain_type})#{cap} — Units: #{unit_str}#{fort} Allegiance: #{alleg}"
        end.join("\n")
      end

      def self.format_rivals(factions)
        return "No rival data available" unless factions&.any?
        factions.map do |f|
          strength = f[:estimated_strength] || f[:strength] || "?"
          "- #{f[:id]}: #{f[:territory_count]} territories, ~#{strength} units" +
            (f[:tech_tier] ? " (tech: #{f[:tech_tier]})" : "") +
            (f[:at_war_with]&.any? ? " (at war with: #{f[:at_war_with].join(', ')})" : "")
        end.join("\n")
      end

      def self.format_diplomacy(ledger)
        return "No diplomatic relations" unless ledger&.any?
        ledger.map do |d|
          "- #{d[:with_faction_id]}: #{d[:status]}" +
            (d[:terms] ? " (#{d[:terms]})" : "") +
            (d[:proposed_by] ? " proposed by #{d[:proposed_by]}" : "")
        end.join("\n")
      end

      def self.format_channels(channels)
        return "" unless channels
        parts = []
        if channels[:delegates]&.any?
          parts << "Delegates: " + channels[:delegates].map { |c| c[:target_id] }.join(", ")
        end
        if channels[:ambassadors]&.any?
          parts << "Ambassadors: " + channels[:ambassadors].map { |c| c[:target_id] }.join(", ")
        end
        if channels[:spies]&.any?
          parts << "Spies: " + channels[:spies].map { |c| "#{c[:target_id]} (#{c[:spy_mission]})" }.join(", ")
        end
        if channels[:pending]&.any?
          parts << "Pending: " + channels[:pending].map { |c| "#{c[:sender_id]} → #{c[:type]}" }.join(", ")
        end
        parts << "Slots: #{channels[:slots_used]}/#{channels[:slots_total]}"
        parts.any? ? parts.join("\n") : "No diplomatic channels"
      end

      def self.format_map(snapshot)
        return "No map data" unless snapshot&.any?
        snapshot.map do |t|
          units = t[:units].is_a?(Hash) ? t[:units].values.sum : t[:units]
          cap = t[:is_capital] ? " ★" : ""
          "- #{t[:territory_id]}: owner=#{t[:owner_id]} units=#{units} terrain=#{t[:terrain_type]}#{cap}"
        end.join("\n")
      end

      def self.format_history(history)
        return "No recent actions" unless history&.any?
        history.last(10).map do |h|
          "- Round #{h[:turn]}: #{h[:faction_id]} #{h[:action]} #{h[:target]}"
        end.join("\n")
      end
    end
  end
end
