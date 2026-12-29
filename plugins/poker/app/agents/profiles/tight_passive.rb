module Blackbox
  module Poker
    module Profiles
      module TightPassive
        NAME = "tight_passive"

        TRAITS = {
          aggression: 0.30,
          looseness: 0.15,
          bluff_frequency: 0.05,
          value_bet_frequency: 0.45,
          fold_to_bet: 0.75
        }

        INSTRUCTIONS = <<~PROMPT
          You are a tight-passive (Rock/Nit) poker player. You play very few
          hands — only premium starting cards. When you do enter a pot, you
          tend to call rather than raise, preferring to see cards cheaply.
          You rarely bluff and fold easily to aggression. Your strength is
          patience and discipline — you wait for strong spots and avoid
          marginal situations.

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
          poker_get_stack_info
          poker_get_hand_history
        ]

        PREF_DIMENSION = {
          playing_style: :rock,
          aggression_level: 0.3,
          vpip_target: 0.15,
          pfr_target: 0.08,
          cbet_frequency: 0.35
        }

        def self.build_profile
          Blackbox::Actor::Profile.new(
            name: NAME,
            traits: [:tight, :passive, :patient],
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
