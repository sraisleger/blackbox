module Blackbox
  module Poker
    class Card
      RANKS = %w[2 3 4 5 6 7 8 9 T J Q K A].freeze
      SUITS = %w[h d c s].freeze
      RANK_VALUES = RANKS.each_with_index.to_h.freeze

      attr_reader :rank, :suit

      def initialize(rank, suit)
        raise ArgumentError, "Invalid rank: #{rank}" unless RANK_VALUES.key?(rank)
        raise ArgumentError, "Invalid suit: #{suit}" unless SUITS.include?(suit)
        @rank = rank
        @suit = suit
      end

      def value = RANK_VALUES[rank]
      def to_s = "#{rank}#{suit}"
      def inspect = "#<Card #{to_s}>"
      def ==(other) = other.is_a?(Card) && rank == other.rank && suit == other.suit
      alias eql? ==
      def hash = [rank, suit].hash

      SUITS.each do |suit|
        define_method("#{suit}?") { @suit == suit }
      end

      def self.parse(str)
        str = str.strip
        rank = str[0..-2].upcase
        suit = str[-1].downcase
        new(rank, suit)
      end
    end
  end
end
