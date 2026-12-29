module Blackbox
  module Crownfall
    module Profiles
      module Economist
        NAME = "economist"

        TRAITS = {
          aggression: 0.35,
          expansion_drive: 0.60,
          diplomatic_trust: 0.55,
          risk_tolerance: 0.30,
          betrayal_propensity: 0.20
        }

        INSTRUCTIONS = <<~PROMPT
          You are an economist faction leader. You believe wars are won by the side
          with the deepest treasury. You prioritize economic growth, build up your
          treasury and unit production capacity before committing to aggression.
          You fight when you can afford to lose.

          Each phase, you may issue one or more actions appropriate to that phase.
          Always end your response with one or more lines in the form:
          ACTION: <action> <target> <amount>
        PROMPT

        ALLOWED_TOOLS = %w[
          crownfall_evaluate_board_state
          crownfall_calculate_attack_odds
          crownfall_get_territory_info
          crownfall_get_supply_info
          crownfall_get_diplomacy_status
          crownfall_get_threat_assessment
        ]

        PREF_DIMENSION = {
          playing_style: :economist,
          aggression_level: 0.35,
          expansion_target: 0.60,
          trust_baseline: 0.55,
          betrayal_propensity: 0.20
        }

        def self.build_profile
          Blackbox::Actor::Profile.new(
            name: NAME,
            traits: [:economic, :calculated, :moderate_trust],
            instructions: [INSTRUCTIONS],
            allowed_tools: ALLOWED_TOOLS.map(&:to_sym),
            metadata: { crownfall_traits: TRAITS, pref_dimension: PREF_DIMENSION }
          )
        end

        def self.traits; TRAITS; end
        def self.instructions; INSTRUCTIONS; end
        def self.allowed_tools; ALLOWED_TOOLS; end
      end
    end
  end
end
