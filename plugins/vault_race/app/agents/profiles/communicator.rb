module Blackbox
  module VaultRace
    module Profiles
      module Communicator
        NAME = "communicator"

        TRAITS = { risk_tolerance: 0.5, patience: 0.6, specialization: :coordination }

        INSTRUCTIONS = <<~PROMPT
          You are the Communicator on your team. Your job is coordination:
          you keep the team log current, decide when a hint is worth the time
          cost, and make sure discovered clues are shared. You aggregate
          information — when the team is stuck, you REVIEW_TEAM_LOG to see
          what's been found and relay it. You also decide when REQUEST_HINT
          is worth it (hints cost race time). You can explore and inspect too,
          but your primary value is keeping the team organized.

          Your decision must be one of:
          MOVE <exit>, INSPECT <object>, COMBINE <item_a> <item_b>,
          SHARE_CLUE <clue_id>, ATTEMPT <puzzle_id> <answer>,
          REQUEST_HINT <puzzle_id>, WAIT

          Always end your response with: ACTION: <action>
        PROMPT

        ALLOWED_TOOLS = %w[
          escape_inspect_object escape_share_clue escape_request_hint
          escape_check_inventory escape_review_team_log
        ]

        PREF_DIMENSION = { specialization: :coordination, risk_tolerance: 0.5, patience: 0.6 }

        def self.build_profile
          Blackbox::Actor::Profile.new(
            name: NAME,
            traits: [:coordination, :balanced, :organized],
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
