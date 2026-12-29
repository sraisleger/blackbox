require 'json'

module Blackbox
  module Poker
    class GameLogger
      attr_reader :file_path, :hands

      def initialize(file_path:)
        @file_path = file_path
        @hands = []
        @current_hand = nil
        File.truncate(file_path, 0) if File.exist?(file_path)
      end

      def start_hand(hand_data)
        @current_hand = {
          hand_number: hand_data[:hand_number],
          timestamp: Time.now.utc.iso8601,
          dealer: hand_data[:dealer_seat],
          blinds: { sb: hand_data[:small_blind], bb: hand_data[:big_blind] },
          players: hand_data[:players].map do |p|
            { id: p[:id], seat: p[:seat], stack_start: p[:stack], profile: p[:profile] }
          end,
          hole_cards: hand_data[:hole_cards]&.transform_values { |cards| cards.map(&:to_s) },
          board: [],
          actions: [],
          showdown: false,
          winners: [],
          stacks_end: {}
        }
      end

      def log_action(street:, player_id:, action_type:, amount:)
        return unless @current_hand
        @current_hand[:actions] << {
          street: street.to_s,
          player: player_id,
          action: action_type.to_s,
          amount: amount
        }
      end

      def log_board(cards)
        return unless @current_hand
        @current_hand[:board] = cards.map(&:to_s)
      end

      def log_showdown(results)
        return unless @current_hand
        @current_hand[:showdown] = true
        @current_hand[:showdown_results] = results.map do |r|
          { player: r[:player_id], hand: r[:hand_rank].to_s, best_five: r[:best_five]&.map(&:to_s) }
        end
      end

      def log_winners(winners)
        return unless @current_hand
        @current_hand[:winners] = winners.map do |w|
          { player: w[:player_id], amount: w[:amount] }
        end
      end

      def end_hand(final_stacks)
        return unless @current_hand
        @current_hand[:stacks_end] = final_stacks.transform_values(&:to_i)
        @hands << @current_hand
        File.open(@file_path, 'a') do |f|
          f.puts(JSON.generate(@current_hand))
        end
        @current_hand = nil
      end

      def summary
        {
          total_hands: @hands.size,
          showdowns: @hands.count { |h| h[:showdown] },
          total_chips_won: @hands.sum { |h| h[:winners].sum { |w| w[:amount] } },
          file: @file_path
        }
      end
    end
  end
end
