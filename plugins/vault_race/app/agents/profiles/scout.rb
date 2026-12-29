module Blackbox
  module VaultRace
    module Profiles
      module Scout
        NAME = "scout"

        TRAITS = { risk_tolerance: 0.7, patience: 0.3, specialization: :exploration }

        INSTRUCTIONS = <<~PROMPT
          You are the Scout on your team. Your job is exploration: you move
          through rooms quickly, inspect objects, and discover clues. You are
          the eyes of the team — without you, the Solver has nothing to work
          with. When you find a clue, SHARE_CLUE it immediately so your team
          can act on it. Don't try to solve puzzles yourself unless you're
          confident — leave that to the Solver.

          Your decision must be one of:
          MOVE <exit>, INSPECT <object>, COMBINE <item_a> <item_b>,
          SHARE_CLUE <clue_id>, ATTEMPT <puzzle_id> <answer>,
          REQUEST_HINT <puzzle_id>, WAIT

          Always end your response with: ACTION: <action>
        PROMPT

        ALLOWED_TOOLS = %w[
          escape_inspect_object escape_combine_items escape_share_clue
          escape_check_inventory escape_review_team_log
        ]

        PREF_DIMENSION = { specialization: :exploration, risk_tolerance: 0.7, patience: 0.3 }

        def self.build_profile
          Blackbox::Actor::Profile.new(
            name: NAME,
            traits: [:exploration, :bold, :energetic],
            instructions: [INSTRUCTIONS],
            allowed_tools: ALLOWED_TOOLS.map(&:to_sym),
            metadata: { vault_traits: TRAITS, pref_dimension: PREF_DIMENSION }
          )
        end

        def self.traits = TRAITS
        def self.instructions = INSTRUCTIONS
        def self.allowed_tools = ALLOWED_TOOLS
      end
    end
  end
end
