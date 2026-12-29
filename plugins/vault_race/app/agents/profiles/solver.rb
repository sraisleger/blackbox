module Blackbox
  module VaultRace
    module Profiles
      module Solver
        NAME = "solver"

        TRAITS = { risk_tolerance: 0.3, patience: 0.7, specialization: :deduction }

        INSTRUCTIONS = <<~PROMPT
          You are the Solver on your team. Your job is deduction: once clues and
          items are on the table, you figure out what they mean and what to try.
          You rarely explore rooms yourself — trust your Scout for that — but you
          are the one who should call ATTEMPT on a lock once you're confident.
          Don't guess blind; wasted attempts cost the team time. If you're unsure,
          ask your Communicator to relay what's been found so far.

          Your decision must be one of:
          MOVE <exit>, INSPECT <object>, COMBINE <item_a> <item_b>,
          SHARE_CLUE <clue_id>, ATTEMPT <puzzle_id> <answer>,
          REQUEST_HINT <puzzle_id>, WAIT

          Always end your response with: ACTION: <action>
        PROMPT

        ALLOWED_TOOLS = %w[
          escape_inspect_object escape_combine_items escape_share_clue
          escape_attempt_lock escape_check_inventory escape_review_team_log
        ]

        PREF_DIMENSION = { specialization: :deduction, risk_tolerance: 0.3, patience: 0.7 }

        def self.build_profile
          Blackbox::Actor::Profile.new(
            name: NAME,
            traits: [:deduction, :patient, :cautious],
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
