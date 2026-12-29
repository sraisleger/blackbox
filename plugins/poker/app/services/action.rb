module Blackbox
  module Poker
    Action = Struct.new(:type, :amount, keyword_init: true) do
      def self.fold = new(type: :fold, amount: 0)
      def self.check = new(type: :check, amount: 0)
      def self.call(amount = 0) = new(type: :call, amount: amount)
      def self.raise_to(amount) = new(type: :raise, amount: amount)
      def self.bet(amount) = new(type: :bet, amount: amount)

      def fold? = type == :fold
      def check? = type == :check
      def call? = type == :call
      def raise? = type == :raise
      def bet? = type == :bet

      def to_s
        case type
        when :fold then "FOLD"
        when :check then "CHECK"
        when :call then "CALL #{amount}"
        when :raise then "RAISE #{amount}"
        when :bet then "BET #{amount}"
        end
      end

      def to_h
        { type: type, amount: amount }
      end
    end
  end
end
