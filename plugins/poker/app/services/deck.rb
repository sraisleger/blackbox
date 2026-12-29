require_relative 'card'

module Blackbox
  module Poker
    class Deck
      attr_reader :cards

      def initialize(cards = nil)
        @cards = cards || build_standard_deck
      end

      def shuffle!
        @cards.shuffle!
        self
      end

      def deal(n)
        n.times.map { @cards.pop }.compact
      end

      def deal_one
        @cards.pop
      end

      def remaining
        @cards.size
      end

      def empty?
        @cards.empty?
      end

      def self.standard
        new.shuffle!
      end

      private

      def build_standard_deck
        Card::RANKS.product(Card::SUITS).map { |r, s| Card.new(r, s) }
      end
    end
  end
end
