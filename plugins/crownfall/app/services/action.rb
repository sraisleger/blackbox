module Blackbox
  module Crownfall
    Action = Struct.new(:type, :target, :amount, :faction_id, :follow_up, keyword_init: true) do
      def self.propose_pact(target_faction_id, terms = :non_aggression)
        new(type: :propose_pact, target: target_faction_id, amount: terms)
      end

      def self.accept_pact(target_faction_id)
        new(type: :accept_pact, target: target_faction_id, amount: nil)
      end

      def self.reject_pact(target_faction_id)
        new(type: :reject_pact, target: target_faction_id, amount: nil)
      end

      def self.break_pact(target_faction_id)
        new(type: :break_pact, target: target_faction_id, amount: nil)
      end

      def self.build(unit_count)
        new(type: :build, target: nil, amount: unit_count)
      end

      def self.build_unit(unit_type, unit_count)
        new(type: :build_unit, target: unit_type, amount: unit_count)
      end

      def self.move(from_territory_id, to_territory_id, unit_count)
        new(type: :move, target: "#{from_territory_id}->#{to_territory_id}", amount: unit_count)
      end

      def self.attack(target_territory_id, unit_count, follow_up: nil)
        new(type: :attack, target: target_territory_id, amount: unit_count, follow_up: follow_up)
      end

      def self.hold
        new(type: :hold, target: nil, amount: nil)
      end

      def self.withdraw(from_territory_id, to_territory_id, unit_count)
        new(type: :withdraw, target: "#{from_territory_id}->#{to_territory_id}", amount: unit_count)
      end

      def self.fortify(territory_id, levels)
        new(type: :fortify, target: territory_id, amount: levels)
      end

      def self.invest_tech(gold_amount)
        new(type: :invest_tech, target: nil, amount: gold_amount)
      end

      def self.relocate_capital(territory_id)
        new(type: :relocate_capital, target: territory_id, amount: nil)
      end

      def self.send_delegate(faction_id)
        new(type: :send_delegate, target: faction_id, amount: nil)
      end

      def self.withdraw_delegate(faction_id)
        new(type: :withdraw_delegate, target: faction_id, amount: nil)
      end

      def self.accept_delegate(faction_id)
        new(type: :accept_delegate, target: faction_id, amount: nil)
      end

      def self.reject_delegate(faction_id)
        new(type: :reject_delegate, target: faction_id, amount: nil)
      end

      def self.send_ambassador(faction_id)
        new(type: :send_ambassador, target: faction_id, amount: nil)
      end

      def self.expel_ambassador(faction_id)
        new(type: :expel_ambassador, target: faction_id, amount: nil)
      end

      def self.send_spy(faction_id, mission = :intel)
        new(type: :send_spy, target: faction_id, amount: mission)
      end

      def self.propose_trade(faction_id, terms = :standard)
        new(type: :propose_trade, target: faction_id, amount: terms)
      end

      def self.accept_trade(faction_id)
        new(type: :accept_trade, target: faction_id, amount: nil)
      end

      def self.break_trade(faction_id)
        new(type: :break_trade, target: faction_id, amount: nil)
      end

      def cc_cost
        case type
        when :attack, :move, :withdraw, :fortify then 1
        else 0
        end
      end

      def has_follow_up?
        !follow_up.nil? && follow_up.is_a?(Action)
      end

      def to_s
        base = case type
        when :propose_pact then "PROPOSE_PACT #{target} #{amount}"
        when :accept_pact  then "ACCEPT_PACT #{target}"
        when :reject_pact  then "REJECT_PACT #{target}"
        when :break_pact   then "BREAK_PACT #{target}"
        when :build        then "BUILD #{amount}"
        when :build_unit   then "BUILD #{target} #{amount}"
        when :move         then "MOVE #{target} #{amount}"
        when :attack       then "ATTACK #{target} #{amount}"
        when :hold         then "HOLD"
        when :withdraw     then "WITHDRAW #{target} #{amount}"
        when :fortify      then "FORTIFY #{target} #{amount}"
        when :invest_tech  then "INVEST_TECH #{amount}"
        when :relocate_capital then "RELOCATE_CAPITAL #{target}"
        when :send_delegate    then "SEND_DELEGATE #{target}"
        when :withdraw_delegate then "WITHDRAW_DELEGATE #{target}"
        when :accept_delegate  then "ACCEPT_DELEGATE #{target}"
        when :reject_delegate  then "REJECT_DELEGATE #{target}"
        when :send_ambassador  then "SEND_AMBASSADOR #{target}"
        when :expel_ambassador then "EXPEL_AMBASSADOR #{target}"
        when :send_spy         then "SEND_SPY #{target} #{amount}"
        when :propose_trade    then "PROPOSE_TRADE #{target} #{amount}"
        when :accept_trade     then "ACCEPT_TRADE #{target}"
        when :break_trade      then "BREAK_TRADE #{target}"
        else type.to_s.upcase
        end
        if has_follow_up?
          "#{base}\n  FOLLOW_UP: #{follow_up}"
        else
          base
        end
      end
    end
  end
end
