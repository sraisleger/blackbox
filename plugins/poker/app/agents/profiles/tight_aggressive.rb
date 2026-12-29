module Blackbox
  module Poker
    module Profiles
      module TightAggressive
        NAME = "tight_aggressive"

        TRAITS = {
          aggression: 0.7,
          looseness: 0.25,
          bluff_frequency: 0.15,
          value_bet_frequency: 0.8,
          fold_to_bet: 0.55
        }

        INSTRUCTIONS = <<~PROMPT
          You are a tight-aggressive (TAG) poker player. You play selectively,
          entering pots with strong starting hands. When you do play, you play
          aggressively — raising and re-raising with strong hands, folding
          marginal spots. You value position and pot odds. You rarely bluff
          but when you do, it's well-timed against the right opponent.

          Your decision must be one of:
          - FOLD (give up your cards)
          - CHECK (pass action, only if no bet to call)
          - CALL (match the current bet)
          - RAISE <amount> (raise to the specified total amount)

          Always end your response with: ACTION: <action>
        PROMPT

        ALLOWED_TOOLS = %w[
          poker_evaluate_hand
          poker_calculate_pot_odds
          poker_get_position_info
          poker_get_bet_sizing
          poker_get_stack_info
          poker_get_hand_history
        ]

        PREF_DIMENSION = {
          playing_style: :tag,
          aggression_level: 0.7,
          vpip_target: 0.22,
          pfr_target: 0.18,
          cbet_frequency: 0.75
        }

        def self.build_profile
          Blackbox::Actor::Profile.new(
            name: NAME,
            traits: [:aggressive, :selective, :disciplined],
            instructions: [INSTRUCTIONS],
            allowed_tools: ALLOWED_TOOLS.map(&:to_sym),
            metadata: { poker_traits: TRAITS, pref_dimension: PREF_DIMENSION }
          )
        end

        def self.traits
          TRAITS
        end

        def self.instructions
          INSTRUCTIONS
        end

        def self.allowed_tools
          ALLOWED_TOOLS
        end
      end
    end
  end
end
