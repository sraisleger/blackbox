module Blackbox
  module Crownfall
    class Templates
      def self.diplomacy_phase
        <<~TMPL
          ## Diplomacy Phase
          You may propose, accept, reject, or break pacts with other factions.
          Pacts are non-binding — betrayal is a valid strategy.
          Actions: PROPOSE_PACT <faction_id>, ACCEPT_PACT <faction_id>, REJECT_PACT <faction_id>, BREAK_PACT <faction_id>, or HOLD
        TMPL
      end

      def self.production_phase
        <<~TMPL
          ## Production Phase
          You may build units (cost: 20 gold each) or save your treasury.
          Actions: BUILD <count>, or HOLD to save
        TMPL
      end

      def self.movement_attack_phase
        <<~TMPL
          ## Movement & Attack Phase
          You may move units between your territories, attack adjacent enemy territories, or hold position.
          Actions: MOVE <from_id>-><to_id> <count>, ATTACK <territory_id> <count>, WITHDRAW <from_id>-><to_id> <count>, or HOLD
        TMPL
      end

      def self.resolution_phase
        <<~TMPL
          ## Resolution Phase
          Combat results are being resolved. No actions available this phase.
        TMPL
      end

      def self.for_phase(phase)
        case phase
        when :diplomacy then diplomacy_phase
        when :production then production_phase
        when :movement_attack then movement_attack_phase
        when :resolution then resolution_phase
        end
      end
    end
  end
end
