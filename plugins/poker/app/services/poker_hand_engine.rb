require_relative 'deck'
require_relative 'hand_evaluator'
require_relative 'pot_manager'
require_relative 'bet_validator'
require_relative 'game_state'
require_relative 'action'
require_relative 'poker_game_events'

module Blackbox
  module Poker
    class HandEngine
      attr_reader :hand_number, :board, :pot, :betting_history, :winners, :showdown_results

      def initialize(game, players, dealer_seat, hand_number, small_blind, big_blind)
        @game = game
        @players = players
        @dealer_seat = dealer_seat
        @hand_number = hand_number
        @small_blind = small_blind
        @big_blind = big_blind
        @deck = Deck.new.shuffle!
        @pot = PotManager.new
        @board = []
        @betting_history = []
        @street = :preflop
        @winners = nil
        @showdown_results = nil
        @active_players = players.select { |p| p.stack > 0 }
      end

      def execute!
        GameEvents.publish_hand_started(@hand_number, @dealer_seat, { sb: @small_blind, bb: @big_blind }, @active_players)

        reset_players!
        post_blinds!
        deal_hole_cards!
        betting_round!(:preflop)
        return award_pot_uncontested! if active_count <= 1

        deal_flop!
        betting_round!(:flop)
        return award_pot_uncontested! if active_count <= 1

        deal_turn!
        betting_round!(:turn)
        return award_pot_uncontested! if active_count <= 1

        deal_river!
        betting_round!(:river)
        return award_pot_uncontested! if active_count <= 1

        showdown!
        award_pot!
      end

      private

      def reset_players!
        @players.each(&:reset_for_new_hand!)
      end

      def active_count
        @active_players.count { |p| !p.folded }
      end

      def post_blinds!
        seats = @active_players.map(&:seat).sort
        dealer_idx = seats.index(@dealer_seat) || 0
        sb_idx = (dealer_idx + 1) % seats.size
        bb_idx = (dealer_idx + 2) % seats.size

        sb_player = find_player(seats[sb_idx])
        bb_player = find_player(seats[bb_idx])

        sb_amount = [@small_blind, sb_player.stack].min
        bb_amount = [@big_blind, bb_player.stack].min

        sb_player.stack -= sb_amount
        sb_player.current_bet = sb_amount
        @pot.add_bet(sb_player.id, sb_amount)
        sb_player.all_in = true if sb_player.stack == 0

        bb_player.stack -= bb_amount
        bb_player.current_bet = bb_amount
        @pot.add_bet(bb_player.id, bb_amount)
        bb_player.all_in = true if bb_player.stack == 0

        record_action(sb_player.id, :post_sb, sb_amount, :preflop)
        record_action(bb_player.id, :post_bb, bb_amount, :preflop)
      end

      def deal_hole_cards!
        2.times do
          @active_players.each do |player|
            card = @deck.deal_one
            player.hole_cards ||= []
            player.hole_cards << card
          end
        end
        @active_players.each do |player|
          GameEvents.publish_hole_cards_dealt(@hand_number, player.id, player.hole_cards)
        end
      end

      def deal_flop!
        @deck.deal_one
        3.times { @board << @deck.deal_one }
        @street = :flop
        GameEvents.publish_street_started(@hand_number, :flop, @board, @pot.total_pot)
      end

      def deal_turn!
        @deck.deal_one
        @board << @deck.deal_one
        @street = :turn
        GameEvents.publish_street_started(@hand_number, :turn, @board, @pot.total_pot)
      end

      def deal_river!
        @deck.deal_one
        @board << @deck.deal_one
        @street = :river
        GameEvents.publish_street_started(@hand_number, :river, @board, @pot.total_pot)
      end

      def betting_round!(street)
        @street = street
        @pot.reset_round! unless street == :preflop
        @active_players.each { |p| p.reset_for_new_round! if p.can_act? }
        @active_players.each { |p| p.current_bet = 0 } unless street == :preflop

        seats = @active_players.map(&:seat).sort
        seat_index = first_acting_index(street, seats)
        iterations = 0
        max_iterations = @active_players.size * 4 + 10

        loop do
          break if iterations >= max_iterations
          iterations += 1

          seat = seats[seat_index % seats.size]
          player = find_player(seat)
          break if player.nil?

          seat_index = (seat_index + 1) % seats.size

          next unless player.can_act?

          game_state = build_game_state(player)
          action = player.decide(game_state)

          validator = BetValidator.new
          if validator.validate(action, player, @pot, @active_players, @big_blind)
            normalized = validator.normalized_action(action, player, @pot)
            apply_action!(player, normalized, street)
            player.has_acted_this_round = true

            GameEvents.publish_action(@hand_number, street, player.id, normalized)

            if normalized.raise? || normalized.bet?
              @active_players.each do |p|
                p.has_acted_this_round = false if p.can_act? && p.id != player.id
              end
              player.has_acted_this_round = true
            end
          else
            GameEvents.publish_action_invalid(@hand_number, street, player.id, action, validator.errors)
            forced = Action.fold
            apply_action!(player, forced, street)
            player.has_acted_this_round = true
            GameEvents.publish_action(@hand_number, street, player.id, forced)
          end

          break if active_count <= 1
          break if round_complete?
        end

        collect_side_pots_if_needed!
      end

      def round_complete?
        active_can_act = @active_players.select { |p| p.can_act? }
        return true if active_can_act.empty?
        return false unless active_can_act.all? { |p| p.has_acted_this_round }

        active_can_act.all? do |p|
          @pot.contribution_for(p.id) == @pot.current_bet || p.all_in
        end
      end

      def first_acting_index(street, seats)
        if street == :preflop
          bb_idx = seats.index(@dealer_seat) || 0
          bb_idx = (bb_idx + 2) % seats.size
          (bb_idx + 1) % seats.size
        else
          dealer_idx = seats.index(@dealer_seat) || 0
          (dealer_idx + 1) % seats.size
        end
      end

      def find_player(seat)
        @active_players.find { |p| p.seat == seat }
      end

      def apply_action!(player, action, street)
        case action.type
        when :fold
          player.folded = true
          record_action(player.id, :fold, 0, street)

        when :check
          record_action(player.id, :check, 0, street)

        when :call
          to_call = @pot.amount_to_call(player.id)
          actual = [to_call, player.stack].min
          player.stack -= actual
          player.current_bet += actual
          @pot.add_bet(player.id, actual)
          player.all_in = true if player.stack == 0
          record_action(player.id, :call, actual, street)

        when :raise
          target_total = action.amount
          current_contrib = @pot.contribution_for(player.id)
          additional = [target_total - current_contrib, player.stack].min
          player.stack -= additional
          player.current_bet = current_contrib + additional
          @pot.add_bet(player.id, additional)
          player.all_in = true if player.stack == 0
          record_action(player.id, :raise, player.current_bet, street)

        when :bet
          amount = [action.amount, player.stack].min
          player.stack -= amount
          player.current_bet = amount
          @pot.add_bet(player.id, amount)
          player.all_in = true if player.stack == 0
          record_action(player.id, :bet, amount, street)
        end
      end

      def record_action(player_id, action_type, amount, street)
        @betting_history << BettingAction.new(
          player_id: player_id,
          action_type: action_type,
          amount: amount,
          street: street,
          hand_number: @hand_number
        )
      end

      def build_game_state(player)
        GameState.new(
          hand_number: @hand_number,
          street: @street,
          board: @board.dup,
          pot: @pot.total_pot,
          current_bet: @pot.current_bet,
          min_raise: @big_blind,
          big_blind: @big_blind,
          dealer_seat: @dealer_seat,
          active_players: @active_players.map do |p|
            PlayerSnapshot.new(
              id: p.id, name: p.name, stack: p.stack, position: p.position,
              current_bet: p.current_bet, folded: p.folded, all_in: p.all_in,
              seat: p.seat
            )
          end,
          hole_cards: player.hole_cards.dup,
          position: player.position,
          stack: player.stack,
          betting_history: @betting_history.dup,
          to_act_seat: player.seat
        )
      end

      def collect_side_pots_if_needed!
        players_with_all_in = @active_players.any? { |p| p.all_in }
        return unless players_with_all_in

        player_data = @active_players.map do |p|
          { id: p.id, folded: p.folded, all_in: p.all_in }
        end
        @pot.collect_side_pots!(player_data)
      end

      def showdown!
        contenders = @active_players.reject(&:folded)
        @showdown_results = contenders.map do |player|
          cards = player.hole_cards + @board
          hand = HandEvaluator.evaluate(cards)
          { player_id: player.id, hand: hand }
        end

        GameEvents.publish_showdown(@hand_number, @showdown_results)
      end

      def award_pot!
        if @showdown_results
          collect_side_pots_if_needed!
          @winners = @pot.distribute!(@showdown_results)
        else
          winner = @active_players.reject(&:folded).first
          @winners = @pot.distribute_uncontested(winner.id)
        end

        @winners.each do |w|
          player = @players.find { |p| p.id == w[:player_id] }
          player.stack += w[:amount] if player
        end

        GameEvents.publish_pot_awarded(@hand_number, @winners)
        publish_hand_completed!
      end

      def award_pot_uncontested!
        winner = @active_players.reject(&:folded).first
        if winner
          @winners = @pot.distribute_uncontested(winner.id)
          winner.stack += @winners.first[:amount]
          GameEvents.publish_pot_awarded(@hand_number, @winners)
        end
        publish_hand_completed!
      end

      def publish_hand_completed!
        final_stacks = @players.map { |p| { player_id: p.id, stack: p.stack } }
        GameEvents.publish_hand_completed(@hand_number, final_stacks)
      end
    end
  end
end
