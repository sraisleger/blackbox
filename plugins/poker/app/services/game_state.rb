require_relative 'card'

module Blackbox
  module Poker
    PlayerSnapshot = Struct.new(
      :id, :name, :stack, :position, :current_bet, :folded, :all_in, :seat,
      keyword_init: true
    ) do
      def to_h
        { id: id, name: name, stack: stack, position: position.to_s,
          current_bet: current_bet, folded: folded, all_in: all_in, seat: seat }
      end
    end

    BettingAction = Struct.new(
      :player_id, :action_type, :amount, :street, :hand_number,
      keyword_init: true
    ) do
      def to_h
        { player_id: player_id, action: action_type.to_s, amount: amount,
          street: street.to_s, hand_number: hand_number }
      end
    end

    GameState = Struct.new(
      :hand_number, :street, :board, :pot, :current_bet, :min_raise,
      :big_blind, :dealer_seat, :active_players, :hole_cards, :position,
      :stack, :betting_history, :to_act_seat,
      keyword_init: true
    ) do
      def to_prompt_hash
        {
          hand_number: hand_number,
          street: street.to_s,
          board: board.map(&:to_s),
          pot: pot,
          current_bet: current_bet,
          min_raise: min_raise,
          big_blind: big_blind,
          your_cards: hole_cards.map(&:to_s),
          your_position: position.to_s.upcase,
          your_stack: stack,
          players: active_players.map(&:to_h),
          actions_this_hand: betting_history.map(&:to_h),
          to_act: to_act_seat
        }
      end

      def frozen_copy
        dup
      end
    end
  end
end
