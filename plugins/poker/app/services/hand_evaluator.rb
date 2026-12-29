require_relative 'card'

module Blackbox
  module Poker
    class HandEvaluator
      HAND_NAMES = %i[
        high_card pair two_pair three_of_a_kind straight flush
        full_house four_of_a_kind straight_flush royal_flush
      ].freeze

      Result = Struct.new(:rank_name, :rank_value, :tiebreakers, :best_five, :score) do
        def <=>(other)
          cmp = rank_value <=> other.rank_value
          cmp == 0 ? tiebreakers <=> other.tiebreakers : cmp
        end

        def wins_against?(other)
          (self <=> other) > 0
        end

        def ties?(other)
          (self <=> other) == 0
        end
      end

      def self.evaluate(cards)
        raise ArgumentError, "Need at least 5 cards" if cards.size < 5
        raise ArgumentError, "Too many cards (max 7)" if cards.size > 7

        best = nil
        cards.combination(5).each do |combo|
          result = evaluate_five(combo)
          best = result if best.nil? || (result <=> best) > 0
        end
        best
      end

      def self.compare(hand_a, hand_b)
        hand_a <=> hand_b
      end

      def self.evaluate_five(cards)
        ranks = cards.map(&:value).sort.reverse
        suits = cards.map(&:suit)
        rank_counts = ranks.tally.sort_by { |v, c| [-c, -v] }
        flush = suits.uniq.size == 1
        straight = straight?(ranks)
        wheel = wheel?(ranks)

        if flush && straight && ranks.first == 12 && ranks.last == 8
          return build_result(:royal_flush, 9, [12], cards)
        elsif flush && (straight || wheel)
          tb = wheel ? [3] : [ranks.first]
          return build_result(:straight_flush, 8, tb, cards)
        elsif rank_counts.first[1] == 4
          quad = rank_counts.first[0]
          kicker = rank_counts.find { |_, c| c == 1 }[0]
          return build_result(:four_of_a_kind, 7, [quad, kicker], cards)
        elsif rank_counts.first[1] == 3 && rank_counts[1][1] >= 2
          trip = rank_counts.first[0]
          pair = rank_counts[1][0]
          return build_result(:full_house, 6, [trip, pair], cards)
        elsif flush
          return build_result(:flush, 5, ranks, cards)
        elsif straight || wheel
          tb = wheel ? [3] : [ranks.first]
          return build_result(:straight, 4, tb, cards)
        elsif rank_counts.first[1] == 3
          trip = rank_counts.first[0]
          kickers = rank_counts.select { |_, c| c == 1 }.map(&:first).sort.reverse
          return build_result(:three_of_a_kind, 3, [trip] + kickers, cards)
        elsif rank_counts.first[1] == 2 && rank_counts[1][1] == 2
          high_pair = rank_counts.first[0]
          low_pair = rank_counts[1][0]
          kicker = rank_counts.find { |_, c| c == 1 }[0]
          return build_result(:two_pair, 2, [high_pair, low_pair, kicker], cards)
        elsif rank_counts.first[1] == 2
          pair = rank_counts.first[0]
          kickers = rank_counts.select { |_, c| c == 1 }.map(&:first).sort.reverse
          return build_result(:pair, 1, [pair] + kickers, cards)
        else
          return build_result(:high_card, 0, ranks, cards)
        end
      end

      def self.straight?(sorted_desc)
        return false unless sorted_desc.size == 5
        sorted_desc.each_cons(2).all? { |a, b| a - b == 1 }
      end

      def self.wheel?(sorted_desc)
        sorted_desc == [12, 3, 2, 1, 0]
      end

      def self.build_result(name, value, tiebreakers, cards)
        score = (value * 100_000 + tiebreakers.sum { |t| t * (10 ** (tiebreakers.index(t))) }).to_f / 1_000_000
        score = (value * 10 + (tiebreakers.first.to_f / 13)).round(2)
        Result.new(name, value, tiebreakers, cards, score)
      end
    end
  end
end
