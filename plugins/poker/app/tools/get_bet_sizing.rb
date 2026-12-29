module Blackbox
  module Poker
    module Tool
      class GetBetSizing < Blackbox::Tool::BaseTool
        name "poker_get_bet_sizing"
        description "Get recommended bet sizing based on pot size and your stack. " \
                    "Returns multiple sizing options with rationale."

        parameter :pot_size, type: :number, required: true,
          description: "Current pot size"
        parameter :your_stack, type: :number, required: true,
          description: "Your remaining chip stack"
        parameter :current_bet, type: :number, required: false, default: 0,
          description: "Current bet to call (0 if no bet)"

        def self.execute(pot_size:, your_stack:, current_bet: 0, **)
          sizings = []

          third = (pot_size / 3.0).round
          half = (pot_size / 2.0).round
          full = pot_size
          overbet = (pot_size * 1.5).round

          sizings << { name: "1/3 pot", amount: third, rationale: "Small bet — keeps range wide, good for c-betting dry boards" } if third <= your_stack
          sizings << { name: "1/2 pot", amount: half, rationale: "Medium bet — balanced value/bluff sizing" } if half <= your_stack
          sizings << { name: "Pot-sized", amount: full, rationale: "Large bet — polarized range, strong hands or big bluffs" } if full <= your_stack
          sizings << { name: "Overbet (1.5x pot)", amount: overbet, rationale: "Very polarized — use sparingly for max fold equity or nut hands" } if overbet <= your_stack

          {
            pot_size: pot_size,
            your_stack: your_stack,
            current_bet: current_bet,
            recommended_sizings: sizings,
            all_in_amount: your_stack + current_bet,
            recommendation: sizings.first&.fetch(:name, "All in")
          }
        end
      end
    end
  end
end
