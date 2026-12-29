module Blackbox
  module Poker
    module Tool
      class GetStackInfo < Blackbox::Tool::BaseTool
        name "poker_get_stack_info"
        description "Get all player stack sizes, effective stack (smallest among active), " \
                    "and stack-to-pot ratio."

        parameter :players, type: :array, required: true,
          description: "Array of player info hashes with :id, :stack, :folded, :seat"
        parameter :pot_size, type: :number, required: true,
          description: "Current pot size"

        def self.execute(players:, pot_size:, **)
          active = players.reject { |p| p[:folded] }
          stacks = active.map { |p| p[:stack] }
          effective = stacks.min || 0
          spr = pot_size > 0 ? (effective.to_f / pot_size).round(2) : 0

          {
            players: players.map { |p| { id: p[:id], seat: p[:seat], stack: p[:stack], folded: p[:folded] } },
            active_players: active.size,
            effective_stack: effective,
            pot_size: pot_size,
            stack_to_pot_ratio: spr,
            description: spr_description(spr)
          }
        end

        private

        def self.spr_description(spr)
          case spr
          when 0..1 then "Low SPR — committed, rarely folding"
          when 1..3 then "Medium SPR — stack-off with strong hands"
          when 3..6 then "High SPR — play carefully, pot control with marginal hands"
          else "Very high SPR — deep stacked play, implied odds matter"
          end
        end
      end
    end
  end
end
