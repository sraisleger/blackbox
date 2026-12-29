module Blackbox
  module Poker
    class BetValidator
      attr_reader :errors

      def initialize
        @errors = []
      end

      def validate(action, player, pot, active_players, big_blind)
        @errors = []

        case action.type
        when :fold
          valid_fold?(player)
        when :check
          valid_check?(player, pot)
        when :call
          valid_call?(action, player, pot)
        when :raise
          valid_raise?(action, player, pot, big_blind)
        when :bet
          valid_bet?(action, player, pot, big_blind)
        else
          @errors << "Unknown action type: #{action.type}"
          false
        end
      end

      def self.validate(action, player, pot, active_players, big_blind)
        new.validate(action, player, pot, active_players, big_blind)
      end

      def normalized_action(action, player, pot)
        case action.type
        when :call
          to_call = pot.amount_to_call(player.id)
          actual = [to_call, player.stack].min
          Action.new(type: :call, amount: actual)
        when :raise
          to_call = pot.amount_to_call(player.id)
          total = action.amount
          actual_total = [total, player.stack + pot.contribution_for(player.id)].min
          Action.new(type: :raise, amount: actual_total)
        when :bet
          actual = [action.amount, player.stack].min
          Action.new(type: :bet, amount: actual)
        else
          action
        end
      end

      private

      def valid_fold?(player)
        true
      end

      def valid_check?(player, pot)
        to_call = pot.amount_to_call(player.id)
        if to_call > 0
          @errors << "Cannot check, #{to_call} to call"
          false
        else
          true
        end
      end

      def valid_call?(action, player, pot)
        to_call = pot.amount_to_call(player.id)
        if to_call <= 0
          @errors << "Nothing to call, use check instead"
          false
        elsif player.stack <= 0
          @errors << "No chips to call"
          false
        else
          true
        end
      end

      def valid_raise?(action, player, pot, big_blind)
        to_call = pot.amount_to_call(player.id)
        min_total = current_bet_for_raise(pot, big_blind)
        total = action.amount

        if total < min_total && total < player.stack + pot.contribution_for(player.id)
          @errors << "Raise must be at least #{min_total} (min raise: #{big_blind})"
          false
        elsif total >= player.stack + pot.contribution_for(player.id)
          true
        else
          true
        end
      end

      def valid_bet?(action, player, pot, big_blind)
        if pot.current_bet > 0
          @errors << "Cannot bet when there's already a bet, use raise"
          false
        elsif action.amount < big_blind && action.amount < player.stack
          @errors << "Bet must be at least #{big_blind}"
          false
        elsif player.stack <= 0
          @errors << "No chips to bet"
          false
        else
          true
        end
      end

      def current_bet_for_raise(pot, big_blind)
        pot.current_bet + big_blind
      end
    end
  end
end
