#!/usr/bin/env ruby
# frozen_string_literal: true
#
# examples/poker_tournament.rb
#
# Phase 4 deliverable: Full tournament with increasing blinds,
# player elimination, heads-up mode, and results tracking.
#
# Usage:
#   bundle exec ruby examples/poker_tournament.rb
#
# With LLM agents (requires OPENROUTER_API_KEY):
#   bundle exec ruby examples/poker_tournament.rb --llm
#

$LOAD_PATH.unshift(File.expand_path("../../../lib", __dir__))

begin
  require 'dotenv/load'
rescue LoadError
  env_path = File.expand_path('../.env', __dir__)
  if File.exist?(env_path)
    File.readlines(env_path).each do |line|
      line = line.strip
      next if line.empty? || line.start_with?('#')
      key, val = line.split('=', 2)
      ENV[key] = val if key && val
    end
  end
end

require_relative "../lib/poker/poker"

if ENV['OPENROUTER_API_KEY'] || ENV['OR_API_KEY']
  require 'blackbox/llm/provider'
  require 'blackbox/llm/ruby_llm_config'
end

use_llm = ARGV.include?('--llm') && (ENV['OPENROUTER_API_KEY'] || ENV['OR_API_KEY'])

puts "=== Poker Tournament Demo ==="
puts "Mode: #{use_llm ? 'LLM (OpenRouter)' : 'Test Bots'}"
puts

BLIND_SCHEDULE = [
  { level: 1, sb: 10,  bb: 20,  hands: 10 },
  { level: 2, sb: 25,  bb: 50,  hands: 10 },
  { level: 3, sb: 50,  bb: 100, hands: 8 },
  { level: 4, sb: 100, bb: 200, hands: 6 },
  { level: 5, sb: 200, bb: 400, hands: 5 }
]

NUM_PLAYERS = 6
STARTING_STACK = 1000

# --- Setup event tracking ---
blind_increases = []
eliminations = []
heads_up_events = []
hand_completions = []

Blackbox::EventBus.subscribe('poker.blinds_increased') { |e| blind_increases << e.data }
Blackbox::EventBus.subscribe('poker.player_eliminated') { |e| eliminations << e.data }
Blackbox::EventBus.subscribe('poker.heads_up_started') { |e| heads_up_events << e.data }
Blackbox::EventBus.subscribe('poker.hand_completed') { |e| hand_completions << e.data }
Blackbox::EventBus.subscribe('poker.game_started') do |e|
  puts "Game started: #{e.data[:mode]} mode, #{e.data[:num_players]} players, starting stack #{e.data[:starting_stack]}"
end

# --- Create tournament ---
puts "1. Creating tournament: #{NUM_PLAYERS} players, #{STARTING_STACK} chips each"
puts "   Blind schedule: #{BLIND_SCHEDULE.size} levels"
BLIND_SCHEDULE.each do |lvl|
  puts "   Level #{lvl[:level]}: #{lvl[:sb]}/#{lvl[:bb]} for #{lvl[:hands]} hands"
end
puts

agent_factory = nil
if use_llm
  provider = Blackbox::LLM::Provider.new(model: ENV['BLACKBOX_DEFAULT_MODEL'] || 'z-ai/glm-4.5')
  agent_factory = ->(seat) {
    profiles = Blackbox::Poker::AgentAdapter::AgentFactory.method(:create)
    profile_mods = [
      Blackbox::Poker::Profiles::TightAggressive,
      Blackbox::Poker::Profiles::LooseAggressive,
      Blackbox::Poker::Profiles::GTOBalanced,
      Blackbox::Poker::Profiles::TightPassive,
      Blackbox::Poker::Profiles::LoosePassive,
      Blackbox::Poker::Profiles::Maniac
    ]
    profile = profile_mods[seat % profile_mods.size]
    Blackbox::Poker::AgentAdapter::AgentFactory.create(
      seat: seat, stack: STARTING_STACK, profile: profile,
      provider: provider, name: "#{profile::NAME}_#{seat}"
    )
  }
end

game = Blackbox::Poker::PokerGame.new(
  mode: :tournament,
  num_players: NUM_PLAYERS,
  starting_stack: STARTING_STACK,
  small_blind: 10,
  big_blind: 20,
  blind_schedule: BLIND_SCHEDULE,
  agent_factory: agent_factory
)

puts "2. Players:"
game.players.each do |p|
  puts "   Seat #{p.seat}: #{p.name} (#{p.adapter_type}) — #{p.stack} chips"
end
puts

# --- Run tournament ---
puts "3. Starting tournament..."
puts

game.play!

# --- Results ---
puts "4. Tournament complete!"
puts "   Total hands played: #{game.hand_count}"
puts "   Blind increases: #{blind_increases.size}"
blind_increases.each do |bi|
  puts "   → Level #{bi[:level]}: #{bi[:small_blind]}/#{bi[:big_blind]} at hand #{bi[:hand_number]}"
end
puts

puts "5. Eliminations (in order):"
eliminations.each_with_index do |e, i|
  player = game.players.find { |p| p.id == e[:player_id] }
  puts "   #{i + 1}. #{player&.name || e[:player_id]} eliminated at hand #{e[:hand_number]}"
end
puts

if heads_up_events.any?
  puts "6. Heads-up started at hand #{heads_up_events.first[:hand_number]}"
  hu_players = game.active_players
  puts "   #{hu_players.map(&:name).join(' vs ')}"
  puts
end

puts "7. Final Standings:"
results = game.final_results
results.each do |r|
  status = r[:eliminated_at] ? "eliminated (#{r[:hands_survived]} hands)" : "survived"
  puts "   #{r[:rank]}. #{r[:name]} — #{r[:final_stack]} chips [#{status}]"
end
puts

puts "=== Tournament Demo Complete ==="
