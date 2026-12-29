require 'stringio'

module Blackbox
  module Poker
    class HandReplay
      attr_reader :output

      def initialize
        @output = StringIO.new
      end

      def to_s
        @output.string
      end

      def write_to_file(path)
        File.write(path, to_s)
      end

      def game_header(mode:, num_players:, starting_stack:, blinds:)
        @output.puts "╔══════════════════════════════════════╗"
        @output.puts "║   POKER GAME — #{mode.to_s.upcase} MODE"
        @output.puts "║   #{num_players} players | #{starting_stack} chips | Blinds: #{blinds[:sb]}/#{blinds[:bb]}"
        @output.puts "╚══════════════════════════════════════╝"
        @output.puts
      end

      def hand_header(hand_number:, dealer_seat:, blinds:, players:)
        @output.puts "═══ Hand ##{hand_number} ═══"
        @output.puts "Blinds: #{blinds[:sb]}/#{blinds[:bb]} | Dealer: Seat #{dealer_seat}"
        cards_str = players.map do |p|
          cards = p[:hole_cards] ? p[:hole_cards].map(&:to_s).join(' ') : '? ?'
          "#{p[:name]}: #{cards}"
        end.join('] [')
        @output.puts "Hole Cards: [#{cards_str}]"
        @output.puts
      end

      def street_header(street:, board:, pot:)
        board_str = board.any? ? board.map(&:to_s).join(' ') : '(pre)'
        @output.puts "--- #{street.to_s.upcase}: #{board_str} | Pot: #{pot} ---"
      end

      def action(player_name:, action_type:, amount:, position: nil)
        amt = amount > 0 ? " #{amount}" : ''
        pos = position ? "#{position} " : ''
        @output.puts "  #{pos}#{player_name}: #{action_type.to_s.downcase}#{amt}"
      end

      def showdown(results)
        @output.puts "--- SHOWDOWN ---"
        results.each do |r|
          cards = r[:best_five]&.map(&:to_s)&.join(' ') || ''
          @output.puts "  #{r[:player_id]}: #{r[:hand_rank]} (#{cards})"
        end
      end

      def winner(player_id:, amount:)
        @output.puts "  >> #{player_id} wins #{amount} chips"
      end

      def hand_end(stacks)
        @output.puts "  Stacks: #{stacks.map { |k, v| "#{k}=#{v}" }.join(' ')}"
        @output.puts
      end

      def elimination(player_id:, hand_number:)
        @output.puts "  *** #{player_id} ELIMINATED (hand ##{hand_number}) ***"
        @output.puts
      end

      def blinds_increased(level:, sb:, bb:)
        @output.puts "  >>> BLINDS INCREASED: Level #{level} | #{sb}/#{bb} <<<"
        @output.puts
      end

      def game_end(results)
        @output.puts "═══ GAME COMPLETE ═══"
        results.each do |r|
          @output.puts "  #{r[:rank]}. #{r[:name]} (#{r[:profile]}) — #{r[:final_stack]} chips"
        end
      end
    end
  end
end
