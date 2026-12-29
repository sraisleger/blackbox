module Blackbox
  module Poker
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
        sections.join("\n\n---\n\n")
      end

      def self.role_section(profile)
        instructions = profile.respond_to?(:instructions) ? profile.instructions : profile.metadata[:instructions]
        traits = profile.respond_to?(:traits) ? profile.traits : profile.metadata[:poker_traits]

        <<~PROMPT
          ## Your Role
          #{instructions}

          ## Your Playing Style
          #{format_traits(traits)}
        PROMPT
      end

      def self.game_rules_section
        <<~PROMPT
          ## Game Rules
          - Texas Hold'em poker, 6-max table
          - You receive 2 hole cards, 5 community cards are dealt (flop: 3, turn: 1, river: 1)
          - Make the best 5-card hand from your 7 cards
          - Betting rounds: preflop → flop → turn → river → showdown
          - You can fold, check (if no bet), call, or raise
        PROMPT
      end

      def self.current_situation_section(gs)
        <<~PROMPT
          ## Current Situation
          - Hand ##{gs.hand_number}
          - Street: #{gs.street.to_s.upcase}
          - Your cards: #{gs.hole_cards.map(&:to_s).join(' ')}
          - Board: #{gs.board.any? ? gs.board.map(&:to_s).join(' ') : '(empty)'}
          - Pot: #{gs.pot}
          - Current bet to call: #{gs.current_bet}
          - Your position: #{gs.position.to_s.upcase}
          - Your stack: #{gs.stack}

          ## Players at Table
          #{format_players(gs.active_players)}

          ## Actions This Hand
          #{format_history(gs.betting_history)}
        PROMPT
      end

      def self.available_actions_section(gs)
        actions = []
        actions << "FOLD" if gs.current_bet > 0
        actions << "CHECK" if gs.current_bet == 0
        actions << "CALL #{gs.current_bet}" if gs.current_bet > 0
        actions << "RAISE <amount> (min: #{gs.min_raise})"
        <<~PROMPT
          ## Available Actions
          #{actions.join("\n")}

          You MUST end your response with exactly: ACTION: <your_action>
          For raises, specify the total amount: ACTION: RAISE 150
        PROMPT
      end

      def self.tool_guidance_section(profile)
        tools = profile.respond_to?(:allowed_tools) ? profile.allowed_tools : []
        <<~PROMPT
          ## Available Tools
          You can call these tools to help your decision:
          #{Array(tools).map { |t| "- #{t}" }.join("\n")}

          Use tools strategically — you don't need to call them every hand.
          Trust your reads on simple decisions, use tools for close spots.
        PROMPT
      end

      def self.output_format_section
        <<~PROMPT
          ## Output Format
          First, explain your reasoning briefly (2-4 sentences).
          Then end with your action on a new line:
          ACTION: fold|check|call|raise <amount>
        PROMPT
      end

      private

      def self.format_traits(traits)
        return "Balanced play style" unless traits
        if traits.is_a?(Hash)
          traits.map { |k, v| "- #{k}: #{v}" }.join("\n")
        else
          Array(traits).map { |t| "- #{t}" }.join("\n")
        end
      end

      def self.format_players(players)
        players.map do |p|
          "  - Seat #{p[:seat]}: #{p[:id]} (stack: #{p[:stack]}, bet: #{p[:current_bet]}, #{p[:folded] ? 'folded' : 'active'})"
        end.join("\n")
      end

      def self.format_history(history)
        return "  (no actions yet)" if history.nil? || history.empty?
        history.map do |h|
          amt = h[:amount] && h[:amount] > 0 ? " #{h[:amount]}" : ""
          "  #{h[:street].to_s.upcase}: #{h[:player_id]} #{h[:action_type]}#{amt}"
        end.join("\n")
      end
    end
  end
end
