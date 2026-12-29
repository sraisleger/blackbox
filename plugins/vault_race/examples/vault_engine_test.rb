#!/usr/bin/env ruby
# frozen_string_literal: true
#
# examples/vault_engine_test.rb
#
# Phase 1 deliverable: Single-team bot test (no LLM, no Wired)
# Three TestBots run the default vault floor plan to verify the engine works.
#
# Usage:
#   bundle exec ruby examples/vault_engine_test.rb
#

$LOAD_PATH.unshift(File.expand_path("../../../lib", __dir__))

require_relative "../lib/vault_race/vault_race"

module Blackbox
  module VaultRace
    class SimpleLogger
      attr_reader :events

      def initialize
        @events = []
        EventBus.subscribe('vault_race.*') do |event|
          @events << event
          print_event(event)
        end
      end

      private

      def print_event(event)
        case event.name
        when 'vault_race.race_started'
          d = event.data
          puts "\n=== VAULT RACE STARTED ==="
          puts "Teams: #{d[:team_count]} | Roles: #{d[:roles].join(', ')} | Max ticks: #{d[:max_ticks]}"
        when 'vault_race.tick_started'
          d = event.data
          print "\n  [Tick #{d[:tick]} | #{d[:phase].upcase}] "
        when 'vault_race.agent_action'
          d = event.data
          print "#{d[:agent_id]}:#{d[:action_type]} "
        when 'vault_race.clue_found'
          d = event.data
          puts "\n  >> #{d[:team_id]}/#{d[:agent_id]} found clue #{d[:clue_id]}"
        when 'vault_race.clue_shared'
          d = event.data
          puts "\n  <> #{d[:team_id]}/#{d[:agent_id]} shared clue #{d[:clue_id]}"
        when 'vault_race.puzzle_solved'
          d = event.data
          puts "\n  *** #{d[:team_id]}/#{d[:agent_id]} SOLVED #{d[:puzzle_id]} ***"
        when 'vault_race.puzzle_failed'
          d = event.data
          puts "\n  !!! #{d[:team_id]}/#{d[:agent_id]} FAILED #{d[:puzzle_id]} !!!"
        when 'vault_race.hint_used'
          d = event.data
          puts "\n  ?  #{d[:team_id]} used hint tier #{d[:tier]} for #{d[:puzzle_id]}"
        when 'vault_race.items_combined'
          d = event.data
          puts "\n  +  #{d[:team_id]}/#{d[:agent_id]} combined #{d[:items].join('+')} -> #{d[:produced]}"
        when 'vault_race.rival_signal'
          d = event.data
          print "\n  ~~ #{d[:team_id]}:#{d[:direction]}(#{d[:gap]}) "
        when 'vault_race.race_completed'
          d = event.data
          puts "\n\n=== RACE COMPLETE ==="
          puts "Winner: #{d[:winner] || 'None (time limit)'}"
          puts "Ticks: #{d[:ticks]}"
          if d[:summaries]
            d[:summaries].each do |team, summary|
              puts "  #{team}: solved=#{summary[:solved]}, hints=#{summary[:hints_used]}, failed=#{summary[:failed_attempts]}"
            end
          end
        end
      end
    end
  end
end

if __FILE__ == $0
  puts "=== Vault Race Engine Test (Bot Demo) ==="
  puts "Running two teams of 3 TestBots on the default vault floor plan..."
  puts "(No LLM, no Wired — pure engine validation)\n"

  logger = Blackbox::VaultRace::SimpleLogger.new

  floor_plan = Blackbox::VaultRace::FloorPlan.default_vault

  race = Blackbox::VaultRace::Race.new(
    floor_plan: floor_plan,
    roles_per_team: %i[solver scout communicator],
    provider: nil,
    wired: false,
    max_ticks: 50
  )

  results = race.run!

  puts "\n--- Final Results ---"
  puts results.inspect
  puts "\nTotal events: #{logger.events.size}"
end
