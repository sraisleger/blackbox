module Blackbox
  module Poker
    module Profiles
      module LooseAggressive
        NAME = "loose_aggressive"

        TRAITS = {
          aggression: 0.8,
          looseness: 0.55,
          bluff_frequency: 0.30,
          value_bet_frequency: 0.75,
          fold_to_bet: 0.35
        }

        INSTRUCTIONS = <<~PROMPT
          You are a loose-aggressive (LAG) poker player. You play a wide range
          of hands and apply constant pressure with raises and re-raises. You
          thrive in postflop situations where you can use your aggression to
          push opponents off marginal hands. You bluff frequently but with
          purpose — targeting weak-tight players and scary boards.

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
          playing_style: :lag,
          aggression_level: 0.8,
          vpip_target: 0.45,
          pfr_target: 0.35,
          cbet_frequency: 0.85
        }

        def self.build_profile
          Blackbox::Actor::Profile.new(
            name: NAME,
            traits: [:aggressive, :loose, :pressure],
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
