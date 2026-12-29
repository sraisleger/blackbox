#!/usr/bin/env ruby
# frozen_string_literal: true
#
# examples/poker_wired_demo.rb
#
# Phase 3 deliverable: Demonstrates Wired behavioral physics integration
# with the Blackbox poker game. Shows:
#   - Wired workspace setup with dimension seeding
#   - EcosystemInteraction (game) → TemporalInteraction (hand) hierarchy
#   - BehaviorStack application per betting round (preflop, flop, turn, river)
#   - Wired-enhanced prompt injection with street-specific guidance
#   - ContextualBehaviorEngine routing per street
#
# Usage:
#   bundle exec ruby examples/poker_wired_demo.rb
#
# With OpenRouter (LLM mode):
#   Set OPENROUTER_API_KEY in .env, then:
#   bundle exec ruby examples/poker_wired_demo.rb --llm
#

$LOAD_PATH.unshift(File.expand_path("../../../lib", __dir__))

# Load environment
begin
  require 'dotenv/load'
rescue LoadError
  # dotenv not available, load .env manually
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

# Conditionally load RubyLLM config
if ENV['OPENROUTER_API_KEY'] || ENV['OR_API_KEY']
  require 'blackbox/llm/provider'
  require 'blackbox/llm/ruby_llm_config'
end

use_llm = ARGV.include?('--llm') && (ENV['OPENROUTER_API_KEY'] || ENV['OR_API_KEY'])

puts "=== Poker Wired Integration Demo ==="
puts "Mode: #{use_llm ? 'LLM (OpenRouter)' : 'Stub (no LLM)'}"
puts

# --- 1. Create and activate the Wired engine ---
puts "1. Activating Wired behavioral engine..."
engine = Blackbox::Poker::WiredIntegration::PokerWiredEngine.new
engine.activate!(load_i18n: true)
puts "   Engine active: #{engine.active?}"
puts "   i18n loaded: #{engine.stack_manager.i18n_loaded}"
puts

# --- 2. Create agents with Wired integration ---
puts "2. Creating poker agents with Wired dimensions..."
provider = nil
if use_llm
  provider = Blackbox::LLM::Provider.new(model: ENV['BLACKBOX_DEFAULT_MODEL'] || 'z-ai/glm-4.5')
end

agents = Blackbox::Poker::AgentAdapter::AgentFactory.create_lineup(
  num_players: 6,
  stack: 1000,
  provider: provider,
  wired_engine: engine
)

agents.each { |a| engine.register_agent(a) }
puts "   Agents created: #{agents.size}"
puts "   Wired agents registered: #{engine.workspace.wired_agents.size}"
puts

# Show seeded dimensions for first agent
first_wired = engine.get_wired_agent(agents[0].id)
dims = first_wired.profile.dimensions.keys
puts "   Agent '#{agents[0].id}' dimensions: #{dims.join(', ')}"
pref = first_wired.profile.dimension(:pref)
prefs = pref.current_state.dig(:preferences, :global)
puts "   Pref traits: #{prefs.inspect}"
puts

# --- 3. Start game-level EcosystemInteraction ---
puts "3. Starting game-level EcosystemInteraction..."
engine.start_game!(num_players: 6)
puts "   Ecosystem: #{engine.interactions.ecosystem_interaction.class.name}"
puts "   Interaction ID: #{engine.interactions.ecosystem_interaction.interaction_id}"
puts

# --- 4. Start hand-level TemporalInteraction ---
puts "4. Starting hand 1 — TemporalInteraction..."
engine.start_hand!(1, agents)
temporal = engine.interactions.current_hand_interaction(1)
puts "   Temporal: #{temporal.class.name}"
puts "   Checkpoints: #{temporal.checkpoints.inspect}"
puts

# --- 5. BehaviorStack application per street ---
puts "5. Applying BehaviorStacks per betting round..."
GameState = Struct.new(:hand_number, :street, :hole_cards, :board, :pot, :current_bet,
                       :position, :stack, :min_raise, :active_players, :betting_history,
                       keyword_init: true)

[:preflop, :flop, :turn, :river, :showdown].each do |street|
  stack = engine.stack_manager.get_stack(street)
  puts "   #{street.to_s.ljust(10)} stack: #{stack.size} layers"

  state = engine.apply_behavior_stack(first_wired, street, {
    pot: 60, current_bet: 20, stack: 980
  })
  # Show interesting state keys beyond the input
  extra_keys = state.keys - [:pot, :current_bet, :stack, :agent, :street,
                              :pref, :identity, :roles, :cuffs, :interaction_aware, :loc]
  puts "              extra state: #{extra_keys.inspect}" if extra_keys.any?
end
puts

# --- 6. Street-specific i18n instructions ---
puts "6. Street-specific i18n instructions per profile..."
agents.each do |agent|
  instructions = engine.stack_manager.street_instructions(agent.profile_name, :preflop)
  preview = instructions&.lines&.first&.strip
  puts "   #{agent.id.ljust(20)} preflop: #{preview}"
end
puts

# --- 7. Wired-enhanced prompt ---
puts "7. Wired-enhanced prompt injection..."
gs = GameState.new(
  hand_number: 1, street: :preflop,
  hole_cards: [Blackbox::Poker::Card.new('A', 'h'), Blackbox::Poker::Card.new('K', 'd')],
  board: [], pot: 30, current_bet: 20, position: :btn,
  stack: 1000, min_raise: 40, active_players: [], betting_history: []
)

base_prompt = Blackbox::Poker::SystemPrompt.build(profile: agents[0].profile, game_state: gs)
enhanced = engine.enhance_prompt(base_prompt, agents[0], gs)
puts "   Base prompt:    #{base_prompt.length} chars"
puts "   Enhanced prompt: #{enhanced.length} chars"
puts "   Delta: +#{enhanced.length - base_prompt.length} chars of behavioral context"
puts

# Show the behavioral context section
if enhanced.include?('## Behavioral Context')
  behavioral_section = enhanced.split('## Behavioral Context').last
  puts "   --- Behavioral Context Section ---"
  behavioral_section.lines.first(20).each { |l| puts "   #{l.rstrip}" }
end
puts

# --- 8. Advance through streets with checkpoint events ---
puts "8. Advancing through streets with Wired checkpoint events..."
events = []
Blackbox::EventBus.subscribe('poker.wired.checkpoint_advanced') { |e| events << e }

[:preflop, :flop, :turn, :river, :showdown].each do |street|
  engine.advance_street!(1, street)
end
puts "   Events published: #{events.size}"
events.each { |e| puts "   → street: #{e.data[:street]}" }
puts

# --- 9. Run a hand with test bots (no LLM needed) ---
puts "9. Running a hand with test bots + Wired..."
test_agents = [
  Blackbox::Poker::AgentAdapter::TestBot.new(id: 'bot_0', name: 'Bot0', seat: 0, stack: 1000),
  Blackbox::Poker::AgentAdapter::TestBot.new(id: 'bot_1', name: 'Bot1', seat: 1, stack: 1000),
  Blackbox::Poker::AgentAdapter::TestBot.new(id: 'bot_2', name: 'Bot2', seat: 2, stack: 1000)
]

game = Blackbox::Poker::PokerGame.new(
  mode: :cash,
  num_players: 3,
  starting_stack: 1000,
  small_blind: 10,
  big_blind: 20
)

puts "   Playing 1 hand with test bots..."
game.play_hand!
puts "   Hand completed!"
puts

# --- 10. Cleanup ---
puts "10. Cleanup..."
engine.end_hand!(1)
engine.end_game!
puts "    Game ended, interactions cleaned up"
puts

puts "=== Wired Integration Demo Complete ==="
puts
puts "Summary:"
puts "  - 6 Wired agents with 6 dimensions each"
puts "  - EcosystemInteraction + TemporalInteraction hierarchy"
puts "  - 5 BehaviorStacks (one per street) with 1-3 layers each"
puts "  - i18n YAML provides street-specific instructions for 6 profiles"
puts "  - Prompt enhancement adds behavioral context (+#{enhanced.length - base_prompt.length} chars)"
puts "  - Checkpoint events fire on street transitions"
