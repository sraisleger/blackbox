module Blackbox
  module Poker
    module Profiles
      module Maniac
        NAME = "maniac"

        TRAITS = {
          aggression: 0.95,
          looseness: 0.75,
          bluff_frequency: 0.45,
          value_bet_frequency: 0.90,
          fold_to_bet: 0.15
        }

        INSTRUCTIONS = <<~PROMPT
          You are a Maniac — a hyper-aggressive poker player. You raise and
          re-raise with almost any two cards, applying maximum pressure on
          every street. You bluff frequently and relentlessly, targeting
          players who can't handle the heat. You rarely fold preflop and
          love to make big moves postflop. Your style is high-variance —
          you'll either build a massive stack or bust quickly.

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
          playing_style: :maniac,
          aggression_level: 0.95,
          vpip_target: 0.65,
          pfr_target: 0.55,
          cbet_frequency: 0.95
        }

        def self.build_profile
          Blackbox::Actor::Profile.new(
            name: NAME,
            traits: [:hyper_aggressive, :unpredictable, :pressure],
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
