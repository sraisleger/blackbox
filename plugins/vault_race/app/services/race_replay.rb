module Blackbox
  module VaultRace
    class RaceReplay
      attr_reader :lines

      def initialize
        @lines = []
        @team_a_lines = []
        @team_b_lines = []
        subscribe_to_events!
      end

      def to_s
        @lines.join("\n")
      end

      private

      def subscribe_to_events!
        EventBus.subscribe('vault_race.race_started') do |e|
          d = e.data
          @lines << "=== VAULT RACE STARTED ==="
          @lines << "Teams: #{d[:team_count]} | Roles: #{d[:roles].join(', ')} | Max ticks: #{d[:max_ticks]}"
          @lines << ""
        end

        EventBus.subscribe('vault_race.tick_started') do |e|
          d = e.data
          @lines << "--- Tick #{d[:tick]} | Phase: #{d[:phase].upcase} ---"
        end

        EventBus.subscribe('vault_race.agent_action') do |e|
          d = e.data
          team = d[:team_id]
          msg = "#{d[:agent_id]}: #{d[:action_type].upcase} #{d[:target]}"
          if team == :team_a
            @team_a_lines << msg
          else
            @team_b_lines << msg
          end
        end

        EventBus.subscribe('vault_race.puzzle_solved') do |e|
          d = e.data
          @lines << "  >> #{d[:team_id]}: #{d[:puzzle_id]} SOLVED by #{d[:solved_by]} (tick #{d[:tick]})"
        end

        EventBus.subscribe('vault_race.puzzle_failed') do |e|
          d = e.data
          @lines << "  !! #{d[:team_id]}: #{d[:puzzle_id]} FAILED by #{d[:attempted_by]} (tick #{d[:tick]})"
        end

        EventBus.subscribe('vault_race.clue_found') do |e|
          d = e.data
          @lines << "  *  #{d[:team_id]}: #{d[:agent_id]} found clue #{d[:clue_id]} (tick #{d[:tick]})"
        end

        EventBus.subscribe('vault_race.clue_shared') do |e|
          d = e.data
          @lines << "  <>  #{d[:team_id]}: #{d[:agent_id]} shared clue #{d[:clue_id]} (tick #{d[:tick]})"
        end

        EventBus.subscribe('vault_race.hint_used') do |e|
          d = e.data
          @lines << "  ?  #{d[:team_id]}: hint tier #{d[:tier]} for #{d[:puzzle_id]} (tick #{d[:tick]})"
        end

        EventBus.subscribe('vault_race.items_combined') do |e|
          d = e.data
          @lines << "  +  #{d[:team_id]}: #{d[:agent_id]} combined #{d[:items].join(' + ')} -> #{d[:produced]} (tick #{d[:tick]})"
        end

        EventBus.subscribe('vault_race.rival_signal') do |e|
          d = e.data
          @lines << "  ~~ #{d[:team_id]}: rival signal #{d[:direction]} (gap: #{d[:gap]}) (tick #{d[:tick]})"
        end

        EventBus.subscribe('vault_race.race_completed') do |e|
          d = e.data
          @lines << ""
          @lines << "=== RACE COMPLETE ==="
          @lines << "Winner: #{d[:winner] || 'None (time limit)'}"
          @lines << "Ticks: #{d[:ticks]}"
          if d[:summaries]
            d[:summaries].each do |team, summary|
              @lines << "  #{team}: solved=#{summary[:solved]}, hints=#{summary[:hints_used]}, failed=#{summary[:failed_attempts]}"
            end
          end
        end
      end
    end
  end
end
