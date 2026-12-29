require_relative '../services/card'
require_relative '../services/hand_evaluator'

module Blackbox
  module Poker
    module Tool
      class EvaluateHand < Blackbox::Tool::BaseTool
        name "poker_evaluate_hand"
        description "Evaluate your current poker hand strength on a 0-100 scale. " \
                    "Pass your hole cards and the community board cards."

        parameter :hole_cards, type: :array, required: true,
          description: "Your two hole cards, e.g. ['Ah', 'Kd']"
        parameter :board_cards, type: :array, required: false, default: [],
          description: "Community cards on the board, e.g. ['Tc', '7s', '2h']"

        def self.execute(hole_cards:, board_cards: [], **)
          all_cards = (Array(hole_cards) + Array(board_cards)).map { |c| parse_card(c) }
          return { error: "Need at least 5 cards to evaluate (have #{all_cards.size})" } if all_cards.size < 5

          result = HandEvaluator.evaluate(all_cards)
          {
            hand_rank: result.rank_name.to_s,
            score: result.score,
            best_five: result.best_five.map(&:to_s),
            description: describe_hand(result)
          }
        end

        private

        def self.parse_card(str)
          str = str.to_s
          rank = str[0..-2].upcase
          suit = str[-1].downcase
          Card.new(rank, suit)
        end

        def self.describe_hand(result)
          case result.rank_name
          when :royal_flush then "Royal Flush!"
          when :straight_flush then "Straight Flush"
          when :four_of_a_kind then "Four of a Kind"
          when :full_house then "Full House"
          when :flush then "Flush"
          when :straight then "Straight"
          when :three_of_a_kind then "Three of a Kind"
          when :two_pair then "Two Pair"
          when :pair then "Pair"
          else "High Card"
          end
        end
      end
    end
  end
end
