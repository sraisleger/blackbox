module Blackbox
  module Poker
    module Profiles
      module LoosePassive
        NAME = "loose_passive"

        TRAITS = {
          aggression: 0.20,
          looseness: 0.60,
          bluff_frequency: 0.08,
          value_bet_frequency: 0.35,
          fold_to_bet: 0.30
        }

        INSTRUCTIONS = <<~PROMPT
          You are a loose-passive (Calling Station) poker player. You play a
          wide range of hands and love to see flops. You call frequently,
          rarely folding to bets, hoping to hit something big. You rarely
          raise or bluff — you prefer to let opponents do the betting and
          just call them down. Your weakness is calling too much, but your
          unpredictability can sometimes pay off.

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
          playing_style: :station,
          aggression_level: 0.2,
          vpip_target: 0.50,
          pfr_target: 0.10,
          cbet_frequency: 0.25
        }

        def self.build_profile
          Blackbox::Actor::Profile.new(
            name: NAME,
            traits: [:loose, :passive, :caller],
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
