#!/usr/bin/env ruby
# frozen_string_literal: true
#
# examples/vault_race_demo.rb
#
# Phase 2 deliverable: Two-team LLM race demo
# Two teams of 3 LLM agents race through the same vault floor plan.
#
# Usage:
#   bundle exec ruby examples/vault_race_demo.rb
#   bundle exec ruby examples/vault_race_demo.rb --ticks=30
#   bundle exec ruby examples/vault_race_demo.rb --model=z-ai/glm-4.5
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

require_relative "../lib/vault_race/vault_race"
require 'blackbox/llm/ruby_llm_config'

module Blackbox
  module VaultRace
    class RacePrinter
      def initialize
        EventBus.subscribe('vault_race.*') do |event|
          print_event(event)
        end
      end

      private

      def print_event(event)
        case event.name
        when 'vault_race.race_started'
          d = event.data
          puts "\n#{'=' * 60}"
          puts "=== VAULT RACE STARTED ==="
          puts "Teams: #{d[:team_count]} | Roles: #{d[:roles].join(', ')} | Max ticks: #{d[:max_ticks]}"
          puts "#{'=' * 60}"
        when 'vault_race.tick_started'
          d = event.data
          puts "\n--- Tick #{d[:tick]} | Phase: #{d[:phase].upcase} ---"
        when 'vault_race.agent_action'
          d = event.data
          puts "  [#{d[:team_id]}] #{d[:agent_id]}: #{d[:action_type].upcase} #{d[:target]}"
        when 'vault_race.action_result'
          d = event.data
          result_str = d[:result][:success] ? "OK" : (d[:result][:error] || d[:result][:reason] || "done")
          puts "       -> #{result_str}"
        when 'vault_race.clue_found'
          d = event.data
          puts "  >> [#{d[:team_id]}] #{d[:agent_id]} found clue #{d[:clue_id]}"
        when 'vault_race.clue_shared'
          d = event.data
          puts "  <> [#{d[:team_id]}] #{d[:agent_id]} shared clue #{d[:clue_id]}"
        when 'vault_race.puzzle_solved'
          d = event.data
          puts "  *** [#{d[:team_id]}] #{d[:agent_id]} SOLVED #{d[:puzzle_id]} ***"
        when 'vault_race.puzzle_failed'
          d = event.data
          puts "  !!! [#{d[:team_id]}] #{d[:agent_id]} FAILED #{d[:puzzle_id]} !!!"
        when 'vault_race.hint_used'
          d = event.data
          puts "  ?  [#{d[:team_id]}] hint tier #{d[:tier]} for #{d[:puzzle_id]}"
        when 'vault_race.items_combined'
          d = event.data
          puts "  +  [#{d[:team_id]}] #{d[:agent_id]} combined #{d[:items].join(' + ')} -> #{d[:produced]}"
        when 'vault_race.rival_signal'
          d = event.data
          puts "  ~~ [#{d[:team_id]}] rival: #{d[:direction]} (gap: #{d[:gap]})"
        when 'vault_race.race_completed'
          d = event.data
          puts "\n#{'=' * 60}"
          puts "=== RACE COMPLETE ==="
          puts "Winner: #{d[:winner] || 'None (time limit)'}"
          puts "Ticks: #{d[:ticks]}"
          if d[:summaries]
            d[:summaries].each do |team, summary|
              next unless summary.is_a?(Hash)
              puts "  #{team}: solved=#{summary[:solved]}, hints_used=#{summary[:hints_used]}, failed=#{summary[:failed_attempts]}, hints_remaining=#{summary[:hints_remaining]}"
            end
          end
          puts "#{'=' * 60}"
        end
      end
    end
  end
end

if __FILE__ == $0
  # Parse args
  max_ticks = 100
  model = nil
  wired = false

  ARGV.each do |arg|
    case arg
    when /--ticks=(\d+)/ then max_ticks = $1.to_i
    when /--model=(.+)/ then model = $1
    when '--wired' then wired = true
    end
  end

  puts "=== Vault Race LLM Demo ==="
  puts "Model: #{model || 'default'} | Max ticks: #{max_ticks} | Wired: #{wired}"

  # Load .env for API key
  unless ENV['OPENROUTER_API_KEY'] || ENV['OPENAI_API_KEY'] || ENV['GEMINI_API_KEY']
    puts "\nWARNING: No API key found. Set OPENROUTER_API_KEY in .env"
    puts "Falling back to bot-only mode (no LLM).\n"
  end

  provider = if ENV['OPENROUTER_API_KEY'] || ENV['OR_API_KEY'] || ENV['OPENAI_API_KEY']
    Blackbox::LLM::Provider.new(model: model || ENV['BLACKBOX_DEFAULT_MODEL'] || 'z-ai/glm-4.5')
  else
    nil
  end

  if provider.nil?
    puts "No LLM provider available — using TestBots instead."
    puts "Two teams of 3 bots will race.\n"
  end

  printer = Blackbox::VaultRace::RacePrinter.new

  floor_plan = Blackbox::VaultRace::FloorPlan.default_vault

  race = Blackbox::VaultRace::Race.new(
    floor_plan: floor_plan,
    roles_per_team: %i[solver scout communicator],
    provider: provider,
    wired: wired,
    max_ticks: max_ticks
  )

  results = race.run!

  puts "\n--- Final Results ---"
  puts results.inspect
end
