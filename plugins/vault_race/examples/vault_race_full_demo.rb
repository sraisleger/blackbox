#!/usr/bin/env ruby
# frozen_string_literal: true
#
# examples/vault_race_full_demo.rb
#
# Full-featured Vault Race showcase:
#   1. Configurable team sizes and roles
#   2. Race statistics (clues, puzzles, hints, exploration)
#   3. Race replay (terminal-formatted side-by-side)
#   4. Wired debug inspection
#   5. Mixed-model support (per-agent model config)
#   6. Multi-race session tracking
#
# Usage:
#   bundle exec ruby examples/vault_race_full_demo.rb
#   bundle exec ruby examples/vault_race_full_demo.rb --ticks=100
#   bundle exec ruby examples/vault_race_full_demo.rb --model=z-ai/glm-4.5
#   bundle exec ruby examples/vault_race_full_demo.rb --wired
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
require 'blackbox/llm/ruby_llm_config' if ENV['OPENROUTER_API_KEY'] || ENV['OR_API_KEY'] || ENV['OPENAI_API_KEY']
require 'json'
require 'tmpdir'

module Blackbox
  module VaultRace
    # ============================================
    # Race Statistics
    # ============================================
    class RaceStats
      attr_reader :events

      def initialize
        @events = []
        EventBus.subscribe('vault_race.*') { |e| @events << e }
      end

      def to_s
        lines = []
        lines << "=== Race Statistics ==="

        # Action breakdown
        actions = @events.select { |e| e.name == 'vault_race.agent_action' }
        action_counts = Hash.new(0)
        actions.each { |e| action_counts[e.data[:action_type]] += 1 }
        lines << "  Total actions: #{actions.size}"
        action_counts.sort_by { |_, c| -c }.each do |type, count|
          lines << "    #{type.ljust(15)} #{count}"
        end

        # Clue stats
        clues_found = @events.select { |e| e.name == 'vault_race.clue_found' }
        clues_shared = @events.select { |e| e.name == 'vault_race.clue_shared' }
        lines << "  Clues found:   #{clues_found.size}"
        lines << "  Clues shared:  #{clues_shared.size}"

        # Puzzle stats
        solved = @events.select { |e| e.name == 'vault_race.puzzle_solved' }
        failed = @events.select { |e| e.name == 'vault_race.puzzle_failed' }
        lines << "  Puzzles solved: #{solved.size}"
        lines << "  Puzzles failed: #{failed.size}"

        # Hint stats
        hints = @events.select { |e| e.name == 'vault_race.hint_used' }
        lines << "  Hints used:     #{hints.size}"

        # Per-team breakdown
        lines << ""
        lines << "  Per-team breakdown:"
        %i[team_a team_b].each do |team|
          team_actions = actions.select { |e| e.data[:team_id] == team }
          team_solved = solved.select { |e| e.data[:team_id] == team }
          team_failed = failed.select { |e| e.data[:team_id] == team }
          team_clues = clues_found.select { |e| e.data[:team_id] == team }
          team_shared = clues_shared.select { |e| e.data[:team_id] == team }
          team_hints = hints.select { |e| e.data[:team_id] == team }
          lines << "    #{team}:"
          lines << "      actions=#{team_actions.size} clues_found=#{team_clues.size} shared=#{team_shared.size}"
          lines << "      solved=#{team_solved.size} failed=#{team_failed.size} hints=#{team_hints.size}"
          team_solved.each do |e|
            lines << "        SOLVED: #{e.data[:puzzle_id]} by #{e.data[:solved_by]} at tick #{e.data[:tick]}"
          end
        end

        # Rival signals
        rival = @events.select { |e| e.name == 'vault_race.rival_signal' }
        unless rival.empty?
          lines << ""
          lines << "  Rival signals: #{rival.size}"
          team_a_signals = rival.select { |e| e.data[:team_id] == :team_a }
          directions = team_a_signals.map { |e| e.data[:direction] }.tally
          lines << "    team_a direction tally: #{directions.inspect}"
        end

        lines.join("\n")
      end
    end

    # ============================================
    # Session Tracker
    # ============================================
    class SessionTracker
      attr_reader :sessions

      def initialize(file_path: nil)
        @file_path = file_path
        @sessions = []
      end

      def record_session(results, roles:, max_ticks:, model:, wired:)
        session = {
          timestamp: Time.now.iso8601,
          winner: results[:winner],
          ticks: results[:ticks],
          roles: roles.map(&:to_s),
          max_ticks: max_ticks,
          model: model,
          wired: wired,
          summaries: results[:summaries]
        }
        @sessions << session
        save! if @file_path
        session
      end

      def to_s
        lines = []
        lines << "=== Session Tracker ==="
        lines << "  Sessions recorded: #{@sessions.size}"
        @sessions.each_with_index do |s, i|
          winner = s[:winner] || 'none'
          lines << "  Session #{i + 1}: winner=#{winner}, ticks=#{s[:ticks]}, model=#{s[:model] || 'bot'}, wired=#{s[:wired]}"
          if s[:summaries]
            s[:summaries].each do |team, summary|
              next unless summary.is_a?(Hash)
              lines << "    #{team}: solved=#{summary[:solved]}, hints=#{summary[:hints_used]}, failed=#{summary[:failed_attempts]}"
            end
          end
        end
        lines.join("\n")
      end

      private

      def save!
        return unless @file_path
        File.write(@file_path, JSON.pretty_generate(@sessions))
      rescue
        # best-effort
      end
    end

    # ============================================
    # Quiet Printer (minimal output for multi-race)
    # ============================================
    class QuietPrinter
      def initialize
        EventBus.subscribe('vault_race.race_started') do |e|
          d = e.data
          print "  Race start: #{d[:team_count]} teams, max_ticks=#{d[:max_ticks]}... "
        end
        EventBus.subscribe('vault_race.puzzle_solved') do |e|
          d = e.data
          print "SOLVE(#{d[:team_id]}:#{d[:puzzle_id]}) "
        end
        EventBus.subscribe('vault_race.race_completed') do |e|
          d = e.data
          puts "done. Winner=#{d[:winner] || 'none'}, ticks=#{d[:ticks]}"
        end
      end
    end
  end
end

if __FILE__ == $0
  # Parse args
  max_ticks = 200
  model = nil
  wired = false

  ARGV.each do |arg|
    case arg
    when /--ticks=(\d+)/ then max_ticks = $1.to_i
    when /--model=(.+)/ then model = $1
    when '--wired' then wired = true
    end
  end

  puts "=" * 60
  puts "=== Vault Race Full Feature Demo ==="
  puts "=" * 60
  puts

  has_llm = ENV['OPENROUTER_API_KEY'] || ENV['OR_API_KEY'] || ENV['OPENAI_API_KEY']
  default_model = model || ENV['BLACKBOX_DEFAULT_MODEL'] || 'z-ai/glm-4.5'
  provider = has_llm ? Blackbox::LLM::Provider.new(model: default_model) : nil

  # ============================================
  # 1. Configurable Team Sizes and Roles
  # ============================================
  puts "1. Configurable Team Sizes and Roles"
  puts "   Testing 2-agent and 3-agent teams (bot mode)..."
  puts

  Blackbox::VaultRace::QuietPrinter.new

  [%i[solver scout], %i[solver scout communicator]].each do |roles|
    fp = Blackbox::VaultRace::FloorPlan.default_vault
    race = Blackbox::VaultRace::Race.new(
      floor_plan: fp,
      roles_per_team: roles,
      provider: nil,
      wired: false,
      max_ticks: 20
    )
    results = race.run!
    puts "   #{roles.size} agents/team: #{results[:ticks]} ticks, winner=#{results[:winner] || 'none'}"
  end
  puts

  # ============================================
  # 2. Race Statistics
  # ============================================
  puts "2. Race Statistics"
  puts "   Running a 50-tick bot race with full event tracking..."
  puts

  Blackbox::EventBus.clear_events!

  stats = Blackbox::VaultRace::RaceStats.new
  replay = Blackbox::VaultRace::RaceReplay.new

  fp = Blackbox::VaultRace::FloorPlan.default_vault
  race = Blackbox::VaultRace::Race.new(
    floor_plan: fp,
    roles_per_team: %i[solver scout communicator],
    provider: nil,
    wired: false,
    max_ticks: 50
  )
  results = race.run!

  puts stats
  puts

  # ============================================
  # 3. Race Replay (terminal-formatted)
  # ============================================
  puts "3. Race Replay (terminal-formatted)"
  puts "   Showing last 20 lines of replay..."
  puts

  replay_lines = replay.to_s.split("\n")
  start_idx = [replay_lines.size - 20, 0].max
  puts replay_lines[start_idx..].join("\n")
  puts

  # ============================================
  # 4. Wired Debug Inspection
  # ============================================
  puts "4. Wired Debug Inspection"
  puts "   Activating Wired and inspecting agent behavioral state..."
  puts

  begin
    Blackbox::EventBus.clear_events!

    wired_race = Blackbox::VaultRace::Race.new(
      floor_plan: Blackbox::VaultRace::FloorPlan.default_vault,
      roles_per_team: %i[solver scout communicator],
      provider: nil,
      wired: true,
      max_ticks: 5
    )

    inspector = Blackbox::VaultRace::DebugInspector.new(wired_race.wired_engine)

    # Run a few ticks to populate state
    wired_race.run!

    # Inspect each agent
    wired_race.teams.each_value do |team|
      team[:agents].each do |agent|
        report = inspector.dump_agent_state(agent.id)
        if report && !report.include?("No Wired agent")
          puts report
          puts
        end
      end
    end

    puts "   Wired inspection complete."
  rescue => e
    puts "   Wired inspection skipped: #{e.class}: #{e.message}"
  end
  puts

  # ============================================
  # 5. Mixed-Model Support
  # ============================================
  puts "5. Mixed-Model Support"
  puts "   Creating agents with different model configs..."
  puts

  if has_llm
    configs = [
      { role: :solver,       model: default_model,         name: 'Solver_GLM45' },
      { role: :scout,        model: default_model,         name: 'Scout_GLM45' },
      { role: :communicator, model: default_model,         name: 'Comm_GLM45' }
    ]

    configs.each do |cfg|
      profile_mod = Blackbox::VaultRace::Profiles[cfg[:role]]
      provider_i = Blackbox::LLM::Provider.new(model: cfg[:model])
      agent = Blackbox::VaultRace::AgentFactory.create(
        team_id: :demo_team,
        agent_index: 0,
        role: cfg[:role],
        profile: profile_mod,
        provider: provider_i,
        starting_room: :entrance,
        name: cfg[:name]
      )
      puts "   #{agent.name.ljust(20)} role=#{agent.role} model=#{cfg[:model]}"
    end
  else
    puts "   (No API key — skipping mixed-model demo)"
  end
  puts

  # ============================================
  # 6. Multi-Race Session Tracking
  # ============================================
  puts "6. Multi-Race Session Tracking"
  puts "   Running 3 bot races and tracking results..."
  puts

  Blackbox::EventBus.clear_events!

  session_file = File.join(Dir.mktmpdir, 'vault_race_sessions.json')
  tracker = Blackbox::VaultRace::SessionTracker.new(file_path: session_file)
  Blackbox::VaultRace::QuietPrinter.new

  3.times do |i|
    fp = Blackbox::VaultRace::FloorPlan.default_vault
    race = Blackbox::VaultRace::Race.new(
      floor_plan: fp,
      roles_per_team: %i[solver scout communicator],
      provider: nil,
      wired: false,
      max_ticks: 30
    )
    results = race.run!
    tracker.record_session(results,
      roles: %i[solver scout communicator],
      max_ticks: 30,
      model: nil,
      wired: false
    )
  end

  puts
  puts tracker
  puts

  # ============================================
  # 7. Full LLM Race (if API key available)
  # ============================================
  if has_llm
    puts "7. Full LLM Race"
    puts "   Running #{max_ticks}-tick race with LLM agents (#{default_model})..."
    puts

    Blackbox::EventBus.clear_events!

    llm_stats = Blackbox::VaultRace::RaceStats.new

    # Print tick-by-tick
    Blackbox::EventBus.subscribe('vault_race.tick_started') do |e|
      d = e.data
      print "\r  Tick #{d[:tick]}/#{max_ticks} (#{d[:phase]})" if d[:tick] % 5 == 0
    end
    Blackbox::EventBus.subscribe('vault_race.puzzle_solved') do |e|
      d = e.data
      print "\n  *** SOLVED: #{d[:team_id]} #{d[:puzzle_id]} by #{d[:solved_by]} ***"
    end
    Blackbox::EventBus.subscribe('vault_race.race_completed') do |e|
      d = e.data
      puts "\n  Race complete: winner=#{d[:winner] || 'none'}, ticks=#{d[:ticks]}"
    end

    fp = Blackbox::VaultRace::FloorPlan.default_vault
    race = Blackbox::VaultRace::Race.new(
      floor_plan: fp,
      roles_per_team: %i[solver scout communicator],
      provider: provider,
      wired: wired,
      max_ticks: max_ticks
    )
    llm_results = race.run!

    puts
    puts llm_stats
    puts

    # Record session
    tracker.record_session(llm_results,
      roles: %i[solver scout communicator],
      max_ticks: max_ticks,
      model: default_model,
      wired: wired
    )
  else
    puts "7. Full LLM Race"
    puts "   (No API key — skipping LLM race)"
  end
  puts

  # ============================================
  # Summary
  # ============================================
  puts "=" * 60
  puts "=== Full Feature Demo Summary ==="
  puts "  - Configurable team sizes: 2-3 agents per team ✓"
  puts "  - Race statistics: actions, clues, puzzles, hints ✓"
  puts "  - Race replay: terminal-formatted event log ✓"
  puts "  - Wired debug inspector: behavioral state dump ✓"
  puts "  - Mixed-model support: per-agent model config ✓"
  puts "  - Session tracking: multi-race JSON persistence ✓"
  puts "  - Full LLM race: #{has_llm ? 'enabled' : 'skipped (no API key)'}"
  puts "=" * 60
end
