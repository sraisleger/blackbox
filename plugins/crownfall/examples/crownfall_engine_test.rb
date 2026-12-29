#!/usr/bin/env ruby
# Crownfall v2 Engine Test — 6 bot factions play 20 rounds (no LLM, no Wired)
# Verifies v2 mechanics: simultaneous rounds, combat, production, tech, fortification,
# population allegiance, diplomatic channels, faction absorption, capital holds

$LOAD_PATH.unshift(File.expand_path("../../../lib", __dir__))
require_relative "../lib/crownfall/crownfall"

module Blackbox
  module Crownfall
    Tool.register_all!
  end
end

puts "=== Crownfall v2 Engine Test ==="
puts "6 bot factions, 20 rounds, no LLM, no Wired"
puts ""

Blackbox::EventBus.subscribe('crownfall.turn_started') do |e|
  puts "\n--- Round #{e.data[:round_number]} (Era: #{e.data[:era]}) ---"
end

Blackbox::EventBus.subscribe('crownfall.phase_started') do |e|
  puts "  Step: #{e.data[:phase]}"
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

Blackbox::EventBus.subscribe('crownfall.production') do |e|
  puts "  PRODUCTION: #{e.data[:faction_id]} built #{e.data[:units_built]} units (#{e.data[:cost]} gold)"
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

Blackbox::EventBus.subscribe('crownfall.diplomacy_action') do |e|
  puts "  DIPLOMACY: #{e.data[:faction_id]} #{e.data[:action_type]} -> #{e.data[:target]}"
end

Blackbox::EventBus.subscribe('crownfall.action_invalid') do |e|
  puts "  INVALID: #{e.data[:faction_id]} tried #{e.data[:attempted_action]} — #{e.data[:errors].join(', ')}"
end

game = Blackbox::Crownfall::CrownfallGame.new(
  mode: :skirmish,
  num_factions: 6,
  starting_treasury: 500,
  provider: nil,
  wired: false
)

puts "Factions: #{game.factions.map { |f| "#{f.name} (#{f.territories.size} territories, capital: #{f.capital_territory_id})" }.join(', ')}"
puts ""

results = game.play!(max_rounds: 20)

puts ""
puts "=== Final Results ==="
results.each do |r|
  status = r[:eliminated] ? "ELIMINATED" : "ACTIVE"
  subs = r[:sub_commanders]&.any? ? " [Sub-commanders: #{r[:sub_commanders].join(', ')}]" : ""
  puts "  ##{r[:rank]} #{r[:name]} (#{r[:profile]}) — #{r[:territories_held]} territories, #{r[:treasury]} gold, tech tier #{r[:tech_tier]} [#{status}]#{subs}"
end

total_territories = game.factions.sum { |f| f.territories.size }
puts ""
puts "Conservation checks:"
puts "  Total territories held: #{total_territories} (expected 24)"
puts "  Total factions: #{game.factions.size} (expected 6)"
puts "  Rounds played: #{game.round_count}"
puts ""
puts "Engine test complete!"
