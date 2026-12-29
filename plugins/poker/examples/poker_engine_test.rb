require_relative "../lib/poker/poker"
require_relative "../lib/poker/game"

module Blackbox
  module Poker
    class GameLogger
      attr_reader :events

      def initialize
        @events = []
        EventBus.subscribe('poker.*') do |event|
          @events << event
          print_event(event)
        end
      end

      private

      def print_event(event)
        case event.name
        when 'poker.game_started'
          d = event.data
          puts "\n=== POKER GAME STARTED ==="
          puts "Mode: #{d[:mode]} | Players: #{d[:num_players]} | Stacks: #{d[:starting_stack]} | Blinds: #{d[:small_blind]}/#{d[:big_blind]}"
        when 'poker.hand_started'
          d = event.data
          puts "\n--- Hand ##{d[:hand_number]} | Dealer: Seat #{d[:dealer_seat]} | Blinds: #{d[:small_blind]}/#{d[:big_blind]} ---"
        when 'poker.hole_cards_dealt'
          # Don't print hole cards in summary mode
        when 'poker.street_started'
          d = event.data
          board = d[:board].any? ? d[:board].join(' ') : '(empty)'
          puts "  Street: #{d[:street].upcase} | Board: #{board} | Pot: #{d[:pot]}"
        when 'poker.action'
          d = event.data
          amt = d[:amount] > 0 ? " #{d[:amount]}" : ''
          puts "    #{d[:player_id]}: #{d[:action_type].upcase}#{amt}"
        when 'poker.action_invalid'
          d = event.data
          puts "    #{d[:player_id]}: INVALID #{d[:attempted_action]} -> forced fold (#{d[:errors].first})"
        when 'poker.showdown'
          d = event.data
          puts "  SHOWDOWN:"
          d[:results].each do |r|
            puts "    #{r[:player_id]}: #{r[:hand_rank]} (#{r[:best_five]&.join(' ')})"
          end
        when 'poker.pot_awarded'
          d = event.data
          d[:winners].each { |w| puts "  >> #{w[:player_id]} wins #{w[:amount]}" }
        when 'poker.hand_completed'
          d = event.data
          stacks = d[:final_stacks].map { |s| "#{s[:player_id]}=#{s[:stack]}" }.join(' ')
          puts "  Stacks: #{stacks}"
        when 'poker.player_eliminated'
          d = event.data
          puts "  *** #{d[:player_id]} ELIMINATED (hand ##{d[:hand_number]}) ***"
        when 'poker.blinds_increased'
          d = event.data
          puts "  >>> BLINDS INCREASED: Level #{d[:level]} | #{d[:small_blind]}/#{d[:big_blind]} <<<"
        when 'poker.game_completed'
          d = event.data
          puts "\n=== GAME COMPLETE ==="
          d[:final_results].each do |r|
            puts "  #{r[:rank]}. #{r[:name]} (#{r[:adapter_type]}) - #{r[:final_stack]} chips"
          end
        end
      end
    end
  end
end

if __FILE__ == $0
  factory = ->(seat) {
    Blackbox::Poker::AgentAdapter::TestBot.new(
      id: "bot_#{seat}",
      name: "Bot #{seat + 1}",
      seat: seat,
      stack: 1000,
      style: %i[random fold_call raise_always random fold_call][seat % 5],
      seed: seat + 1
    )
  }

  logger = Blackbox::Poker::GameLogger.new

  puts "=== Cash Game: 6 bots, 100 hands ==="
  game = Blackbox::Poker::PokerGame.new(
    mode: :cash,
    num_players: 6,
    starting_stack: 1000,
    small_blind: 10,
    big_blind: 20,
    agent_factory: factory,
    event_log: false
  )
  results = game.play!(max_hands: 100)
  puts "\nFinal standings:"
  results.each { |r| puts "  #{r[:rank]}. #{r[:name]} - #{r[:final_stack]} chips" }
  puts "\nTotal events captured: #{logger.events.size}"
end
