module Blackbox
  module Poker
    module Tool
      class CalculatePotOdds < Blackbox::Tool::BaseTool
        name "poker_calculate_pot_odds"
        description "Calculate pot odds and required equity to make a profitable call."

        parameter :pot_size, type: :number, required: true,
          description: "Current total pot size"
        parameter :call_amount, type: :number, required: true,
          description: "Amount you need to call"

        def self.execute(pot_size:, call_amount:, **)
          return { error: "Call amount must be positive" } if call_amount <= 0

          pot_after_call = pot_size + call_amount
          pot_odds = call_amount.to_f / pot_after_call
          required_equity = pot_odds * 100

          {
            pot_odds: pot_odds.round(4),
            pot_odds_percent: (pot_odds * 100).round(1),
            required_equity_percent: required_equity.round(1),
            pot_after_call: pot_after_call,
            recommendation: required_equity < 50 ? "Profitable call if equity > #{required_equity.round(1)}%" : "Need strong hand"
          }
        end
      end
    end
  end
end
