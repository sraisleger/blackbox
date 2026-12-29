#!/usr/bin/env ruby
# Crownfall v2 Skirmish — 6 LLM-powered factions play a 10-round skirmish
# Requires OPENROUTER_API_KEY environment variable

STDOUT.sync = true

$LOAD_PATH.unshift(File.expand_path("../../../lib", __dir__))
require_relative "../lib/crownfall/crownfall"

if ENV['OPENROUTER_API_KEY'] || ENV['OR_API_KEY']
  require 'blackbox/llm/snazzy_config'
  require 'blackbox/llm/snazzy_provider'
end

module Blackbox
  module Crownfall
    Tool.register_all!
  end
end

puts "=== Crownfall v2 Skirmish (LLM Demo) ==="
puts "6 LLM factions, 10 rounds, simultaneous turns"
puts ""

unless ENV['OPENROUTER_API_KEY']
  puts "WARNING: OPENROUTER_API_KEY not set. Falling back to bot mode."
  puts "Set OPENROUTER_API_KEY to run with LLM agents."
  puts ""
end

begin
  if defined?(Blackbox::LLM::SnazzyProvider) && (ENV['OPENROUTER_API_KEY'] || ENV['OR_API_KEY'])
    provider = Blackbox::LLM::SnazzyProvider.new
    puts "LLM provider: Snazzy (primary: #{Blackbox::LLM::SnazzyProvider::PRIMARY_MODEL}, backup: #{Blackbox::LLM::SnazzyProvider::BACKUP_MODEL})"
  else
    provider = Blackbox::LLM::Provider.default
    puts "LLM provider: RubyLLM (#{provider.inspect})"
  end
rescue => e
  puts "Could not initialize LLM provider: #{e.message}"
  puts "Falling back to bot mode for demonstration."
  provider = nil
end

replay = Blackbox::Crownfall::TurnReplay.new
log_file = File.expand_path('../../tmp/crownfall_skirmish_v2.jsonl', __dir__)
FileUtils.mkdir_p(File.dirname(log_file)) if defined?(FileUtils)
logger = Blackbox::Crownfall::GameLogger.new(log_file: log_file) if defined?(FileUtils)

Blackbox::EventBus.subscribe('crownfall.turn_started') do |e|
  puts "\n--- Round #{e.data[:round_number]} (Era: #{e.data[:era]}) ---"
end

Blackbox::EventBus.subscribe('crownfall.phase_started') do |e|
  puts "  Step: #{e.data[:phase]}"
end

Blackbox::EventBus.subscribe('crownfall.diplomacy_action') do |e|
  puts "  DIPLOMACY: #{e.data[:faction_id]} #{e.data[:action_type]} -> #{e.data[:target]}"
end

Blackbox::EventBus.subscribe('crownfall.production') do |e|
  puts "  PRODUCTION: #{e.data[:faction_id]} built #{e.data[:units_built]} units (#{e.data[:cost]} gold)"
end

Blackbox::EventBus.subscribe('crownfall.combat') do |e|
  puts "  COMBAT: #{e.data[:attacker_id]} attacked #{e.data[:defender_id]} at #{e.data[:territory_id]} — #{e.data[:result]} (A loss: #{e.data[:attacker_losses]}, D loss: #{e.data[:defender_losses]})"
end

Blackbox::EventBus.subscribe('crownfall.territory_changed') do |e|
  puts "  TERRITORY: #{e.data[:territory_id]} changed from #{e.data[:from]} to #{e.data[:to]}"
end

Blackbox::EventBus.subscribe('crownfall.faction_eliminated') do |e|
  puts "  ELIMINATED: #{e.data[:faction_id]} eliminated on round #{e.data[:round_number]}"
end

Blackbox::EventBus.subscribe('crownfall.era_advanced') do |e|
  puts "  ERA ADVANCED: #{e.data[:era]} (modifier: #{e.data[:era_modifier]})"
end

Blackbox::EventBus.subscribe('crownfall.tech_upgraded') do |e|
  puts "  TECH: #{e.data[:faction_id]} upgraded to tier #{e.data[:new_tier]}"
end

Blackbox::EventBus.subscribe('crownfall.fortified') do |e|
  puts "  FORTIFY: #{e.data[:faction_id]} fortified #{e.data[:territory_id]} to level #{e.data[:level]}"
end

Blackbox::EventBus.subscribe('crownfall.faction_absorbed') do |e|
  puts "  ABSORBED: #{e.data[:absorbed]} absorbed by #{e.data[:victor]} on round #{e.data[:round_number]}"
end

Blackbox::EventBus.subscribe('crownfall.capital_held') do |e|
  puts "  CAPITAL HELD: #{e.data[:holder]} holds #{e.data[:territory_id]} (#{e.data[:rounds_held]}/3 rounds)"
end

Blackbox::EventBus.subscribe('crownfall.revolt') do |e|
  puts "  REVOLT: #{e.data[:territory_id]} revolted from #{e.data[:from]} to #{e.data[:to]}"
end

Blackbox::EventBus.subscribe('crownfall.agent_error') do |e|
  puts "  AGENT ERROR: #{e.data[:faction_id]} — #{e.data[:error]}"
end

Blackbox::EventBus.subscribe('crownfall.action_invalid') do |e|
  puts "  INVALID: #{e.data[:faction_id]} tried #{e.data[:attempted_action]} — #{e.data[:errors].join(', ')}"
end

game = Blackbox::Crownfall::CrownfallGame.new(
  mode: :skirmish,
  num_factions: 6,
  starting_treasury: 500,
  provider: provider,
  wired: false
)

puts "Factions: #{game.factions.map { |f| f.name }.join(', ')}"
puts ""

results = game.play!(max_rounds: 10)

puts ""
puts "=== Final Results ==="
results.each do |r|
  status = r[:eliminated] ? "ELIMINATED" : "ACTIVE"
  subs = r[:sub_commanders]&.any? ? " [Sub-commanders: #{r[:sub_commanders].join(', ')}]" : ""
  puts "  ##{r[:rank]} #{r[:name]} (#{r[:profile]}) — #{r[:territories_held]} territories, #{r[:treasury]} gold, tech tier #{r[:tech_tier]} [#{status}]#{subs}"
end

puts ""
puts "=== Round Replay (Last Round) ==="
puts replay.last_turn_summary

puts ""
puts "Skirmish complete!"
puts "Log file: #{log_file}" if defined?(FileUtils)
