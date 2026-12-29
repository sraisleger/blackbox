#!/usr/bin/env ruby
# Poker Cash Game — 6 LLM agents play a cash game
# Phase 2 Deliverable
#
# Usage:
#   bundle exec ruby examples/poker_cash_game.rb
#   bundle exec ruby examples/poker_cash_game.rb --hands 5 --model anthropic/claude-haiku-4.5
#
# Without API keys, agents default to fold (stub mode).
# With OPENROUTER_API_KEY set, agents use LLM for decisions.

require_relative "../lib/poker/poker"

# Auto-load .env and RubyLLM config
require 'dotenv'
Dotenv.load(File.join(__dir__, '..', '.env'))
require_relative "../../../lib/blackbox/llm/ruby_llm_config" if ENV['OPENROUTER_API_KEY'] || ENV['OR_API_KEY']

require 'optparse'

options = { hands: 10, model: nil, log_file: 'poker_cash_game.jsonl', replay_file: 'poker_cash_game_replay.txt' }
OptionParser.new do |opts|
  opts.banner = "Usage: ruby examples/poker_cash_game.rb [options]"
  opts.on('--hands N', Integer, 'Number of hands to play') { |v| options[:hands] = v }
  opts.on('--model MODEL', String, 'LLM model to use') { |v| options[:model] = v }
  opts.on('--log FILE', String, 'JSONL log file') { |v| options[:log_file] = v }
  opts.on('--replay FILE', String, 'Replay output file') { |v| options[:replay_file] = v }
end.parse!

puts "=== Poker Cash Game — Phase 2 Deliverable ==="
puts "Players: 6 | Starting Stack: 1000 | Blinds: 10/20"
puts "Hands: #{options[:hands]}"
puts "Model: #{options[:model] || 'default (stub mode — no LLM calls)'}"
puts

# Build LLM provider if API key is available
provider = nil
if defined?(RubyLLM)
  model = options[:model] || RubyLLM.configuration.default_model
  provider = Blackbox::LLM::Provider.new(model: model)
  puts "LLM Provider: RubyLLM (model: #{model})"
else
  puts "LLM Provider: None (agents will fold by default)"
end
puts

# Create agent factory using AgentFactory with profiles
factory = ->(seat) {
  profile_mod = Blackbox::Poker::Profiles::ALL_PROFILES[seat]
  Blackbox::Poker::AgentAdapter::AgentFactory.create(
    seat: seat,
    stack: 1000,
    profile: profile_mod,
    provider: provider,
    model: options[:model]
  )
}

# Create game logger and hand replay
logger = Blackbox::Poker::GameLogger.new(file_path: options[:log_file])
replay = Blackbox::Poker::HandReplay.new

replay.game_header(mode: :cash, num_players: 6, starting_stack: 1000, blinds: { sb: 10, bb: 20 })

# Subscribe to events for logging and replay
Blackbox::EventBus.subscribe('poker.hand_started') do |event|
  data = event.data
  players = data[:players].map do |p|
    {
      name: p[:id],
      seat: p[:seat],
      hole_cards: p[:hole_cards],
      profile: p[:adapter_type].to_s
    }
  end
  replay.hand_header(
    hand_number: data[:hand_number],
    dealer_seat: data[:dealer_seat],
    blinds: { sb: data[:small_blind], bb: data[:big_blind] },
    players: players
  )
  logger.start_hand(
    hand_number: data[:hand_number],
    dealer_seat: data[:dealer_seat],
    small_blind: data[:small_blind],
    big_blind: data[:big_blind],
    players: data[:players].map { |p| { id: p[:id], seat: p[:seat], stack: p[:stack], profile: p[:adapter_type].to_s } },
    hole_cards: data[:players].each_with_object({}) { |p, h| h[p[:id]] = p[:hole_cards] if p[:hole_cards] }
  )
end

Blackbox::EventBus.subscribe('poker.action') do |event|
  data = event.data
  replay.action(
    player_name: data[:player_id],
    action_type: data[:action_type],
    amount: data[:amount],
    position: nil
  )
  logger.log_action(
    street: data[:street],
    player_id: data[:player_id],
    action_type: data[:action_type],
    amount: data[:amount]
  )
end

Blackbox::EventBus.subscribe('poker.street_started') do |event|
  data = event.data
  replay.street_header(street: data[:street], board: data[:board] || [], pot: data[:pot])
  logger.log_board(data[:board] || [])
end

Blackbox::EventBus.subscribe('poker.showdown') do |event|
  data = event.data
  replay.showdown(data[:results] || [])
  logger.log_showdown(data[:results] || [])
end

Blackbox::EventBus.subscribe('poker.pot_awarded') do |event|
  data = event.data
  data[:winners].each do |w|
    replay.winner(player_id: w[:player_id], amount: w[:amount])
  end
  logger.log_winners(data[:winners])
end

Blackbox::EventBus.subscribe('poker.hand_completed') do |event|
  data = event.data
  stacks_arr = data[:final_stacks] || []
  stacks = stacks_arr.each_with_object({}) { |s, h| h[s[:player_id]] = s[:stack] }
  replay.hand_end(stacks)
  logger.end_hand(stacks)
end

Blackbox::EventBus.subscribe('poker.player_eliminated') do |event|
  data = event.data
  replay.elimination(player_id: data[:player_id], hand_number: data[:hand_number])
end

Blackbox::EventBus.subscribe('poker.blinds_increased') do |event|
  data = event.data
  replay.blinds_increased(level: data[:level], sb: data[:small_blind], bb: data[:big_blind])
end

# Create and run the game
game = Blackbox::Poker::PokerGame.new(
  mode: :cash,
  num_players: 6,
  starting_stack: 1000,
  small_blind: 10,
  big_blind: 20,
  agent_factory: factory,
  event_log: true
)

puts "Starting game..."
puts

results = game.play!(max_hands: options[:hands])

# Print final results
replay.game_end(results.map { |r| { rank: r[:rank], name: r[:name], profile: r[:adapter_type].to_s, final_stack: r[:final_stack] } })

puts replay.to_s

# Write replay to file
replay.write_to_file(options[:replay_file])
puts "Replay written to: #{options[:replay_file]}"
puts "Game log written to: #{options[:log_file]}"
puts

# Print summary stats
summary = logger.summary
puts "=== Game Summary ==="
puts "Total hands: #{summary[:total_hands]}"
puts "Showdowns: #{summary[:showdowns]}"
puts "Total chips won: #{summary[:total_chips_won]}"
puts
puts "=== Final Standings ==="
results.each do |r|
  puts "  #{r[:rank]}. #{r[:name]} (#{r[:adapter_type]}) — #{r[:final_stack]} chips"
end

# Verify chip conservation
total_chips = results.sum { |r| r[:final_stack] }
puts
puts "Chip conservation: #{total_chips} / 6000 (#{total_chips == 6000 ? 'OK' : 'MISMATCH'})"
