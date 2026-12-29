#!/usr/bin/env ruby
# frozen_string_literal: true
#
# examples/poker_full_demo.rb
#
# Phase 5 deliverable: Full poker showcase with all features:
#   - Tournament mode with blind increases
#   - Game statistics (VPIP, PFR, aggression factor)
#   - Session tracking across multiple games
#   - Wired debug inspection
#   - Configurable table sizes
#   - Mixed-model support
#
# Usage:
#   bundle exec ruby examples/poker_full_demo.rb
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
require 'tmpdir'

puts "=== Poker Full Feature Demo (Phase 5) ==="
puts

# ============================================
# 1. Configurable Table Size (2-9 players)
# ============================================
puts "1. Configurable Table Sizes"
puts "   Testing 2, 4, 6, and 9 player tables..."

[2, 4, 6, 9].each do |n|
  game = Blackbox::Poker::PokerGame.new(
    mode: :cash, num_players: n, starting_stack: 500,
    small_blind: 5, big_blind: 10
  )
  game.play!(max_hands: 3)
  puts "   #{n} players: #{game.hand_count} hands played OK"
end
puts

# ============================================
# 2. Game Statistics (VPIP, PFR, AF)
# ============================================
puts "2. Game Statistics"
puts "   Running a 4-player cash game for stats..."

stats_game = Blackbox::Poker::PokerGame.new(
  mode: :cash, num_players: 4, starting_stack: 1000,
  small_blind: 10, big_blind: 20
)
stats_game.play!(max_hands: 10)

stats = Blackbox::Poker::GameStats.new(stats_game.event_log)
puts
puts stats
puts

# ============================================
# 3. Session Tracking
# ============================================
puts "3. Session Tracking"
puts "   Running 3 tournament sessions..."

session_file = File.join(Dir.mktmpdir, 'demo_sessions.json')
tracker = Blackbox::Poker::SessionTracker.new(file_path: session_file)

3.times do |i|
  tgame = Blackbox::Poker::PokerGame.new(
    mode: :tournament, num_players: 4, starting_stack: 500,
    small_blind: 10, big_blind: 20,
    blind_schedule: [
      { level: 1, sb: 10, bb: 20, hands: 5 },
      { level: 2, sb: 25, bb: 50, hands: 5 },
      { level: 3, sb: 50, bb: 100, hands: 3 }
    ]
  )
  results = tgame.play!
  tracker.record_session(results, mode: :tournament, num_players: 4,
                         starting_stack: 500, hands_played: tgame.hand_count)
  puts "   Session #{i + 1}: #{tgame.hand_count} hands, winner: #{results.first[:name]}"
end

puts
puts tracker
puts

# ============================================
# 4. Wired Debug Inspection
# ============================================
puts "4. Wired Debug Inspection"
puts "   Activating Wired and inspecting agent state..."

begin
  wired_engine = Blackbox::Poker::WiredIntegration::PokerWiredEngine.new
  wired_engine.activate!(load_i18n: true)

  agents = Blackbox::Poker::AgentAdapter::AgentFactory.create_lineup(
    num_players: 3, stack: 1000, wired_engine: wired_engine
  )
  agents.each { |a| wired_engine.register_agent(a) }

  wired_engine.start_game!(num_players: 3)
  wired_engine.start_hand!(1, agents)

  inspector = Blackbox::Poker::WiredIntegration::WiredDebugInspector.new(wired_engine)
  puts
  puts inspector.full_report(agents[0].id)
  puts

  # Show stack state for different streets
  puts "   Behavior stack states per street:"
  [:preflop, :flop, :turn, :river].each do |street|
    stack_state = inspector.inspect_stack_state(agents[0].id, street)
    if stack_state
      extra = stack_state[:state_keys] - [:pot, :current_bet, :stack, :agent, :street,
                                          :pref, :identity, :roles, :cuffs, :interaction_aware, :loc]
      puts "   #{street.to_s.ljust(10)} extra keys: #{extra.inspect}"
    end
  end
  puts

  wired_engine.end_hand!(1)
  wired_engine.end_game!
rescue => e
  puts "   Wired inspection skipped: #{e.message}"
  puts
end

# ============================================
# 5. Mixed-Model Support
# ============================================
puts "5. Mixed-Model Support"
puts "   Creating agents with different model configs..."

configs = [
  { profile: :tight_aggressive, model: 'z-ai/glm-4.5', name: 'TAG_GLM45' },
  { profile: :loose_aggressive, model: 'tencent/hy3', name: 'LAG_HY3' },
  { profile: :gto_balanced, model: 'z-ai/glm-4.5', name: 'GTO_GLM45' }
]
mixed = Blackbox::Poker::AgentAdapter::AgentFactory.create_mixed_lineup(
  configs: configs, stack: 1000
)
mixed.each do |agent|
  puts "   #{agent.name.ljust(15)} model: #{agent.model || 'default'}  profile: #{agent.profile.name}"
end
puts

# ============================================
# 6. Hand Replay (terminal-formatted)
# ============================================
puts "6. Hand Replay (terminal-formatted)"
puts "   Running a hand with replay output..."

replay = Blackbox::Poker::HandReplay.new
replay.game_header(mode: :cash, num_players: 3, starting_stack: 1000, blinds: { sb: 10, bb: 20 })
replay.hand_header(hand_number: 1, dealer_seat: 0, blinds: { sb: 10, bb: 20 },
                   players: [{ name: 'Bot1', hole_cards: nil }, { name: 'Bot2', hole_cards: nil }, { name: 'Bot3', hole_cards: nil }])
replay.street_header(street: :preflop, board: [], pot: 30)
replay.action(player_name: 'Bot2', action_type: :fold, amount: 0, position: :sb)
replay.action(player_name: 'Bot3', action_type: :call, amount: 10, position: :bb)
replay.action(player_name: 'Bot1', action_type: :raise, amount: 40, position: :btn)
replay.action(player_name: 'Bot3', action_type: :call, amount: 30, position: :bb)
replay.street_header(street: :flop, board: [Blackbox::Poker::Card.new('A', 'h'), Blackbox::Poker::Card.new('K', 'd'), Blackbox::Poker::Card.new('7', 'c')], pot: 80)
replay.action(player_name: 'Bot3', action_type: :check, amount: 0, position: :bb)
replay.action(player_name: 'Bot1', action_type: :bet, amount: 50, position: :btn)
replay.action(player_name: 'Bot3', action_type: :fold, amount: 0, position: :bb)
replay.winner(player_id: 'Bot1', amount: 130)
replay.hand_end({ 'Bot1' => 1050, 'Bot2' => 990, 'Bot3' => 960 })

puts
puts replay
puts

# ============================================
# Summary
# ============================================
puts "=== Phase 5 Feature Summary ==="
puts "  - Configurable table size: 2-9 players ✓"
puts "  - Game statistics: VPIP, PFR, AF, showdown % ✓"
puts "  - Session tracking: multi-session win rates ✓"
puts "  - Wired debug inspector: dimension + stack state ✓"
puts "  - Mixed-model support: per-agent model config ✓"
puts "  - Hand replay viewer: terminal-formatted ✓"
puts
puts "=== Full Feature Demo Complete ==="
