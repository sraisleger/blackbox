require 'json'

module Blackbox
  module Poker
    class SessionTracker
      attr_reader :sessions, :file_path

      def initialize(file_path: 'poker_sessions.json')
        @file_path = file_path
        @sessions = load_sessions
      end

      def record_session(results, mode:, num_players:, starting_stack:, hands_played:)
        session = {
          timestamp: Time.now.utc.iso8601,
          mode: mode.to_s,
          num_players: num_players,
          starting_stack: starting_stack,
          hands_played: hands_played,
          results: results.map do |r|
            {
              rank: r[:rank],
              id: r[:id],
              name: r[:name],
              final_stack: r[:final_stack],
              eliminated_at: r[:eliminated_at],
              hands_survived: r[:hands_survived]
            }
          end
        }
        @sessions << session
        save!
        session
      end

      def player_win_rates
        rates = {}
        @sessions.each do |session|
          session[:results].each do |r|
            rates[r[:id]] ||= { wins: 0, total: 0, best_finishes: [], total_chips: 0 }
            rates[r[:id]][:total] += 1
            rates[r[:id]][:wins] += 1 if r[:rank] == 1
            rates[r[:id]][:best_finishes] << r[:rank]
            rates[r[:id]][:total_chips] += r[:final_stack]
          end
        end
        rates.map do |id, data|
          {
            player_id: id,
            sessions: data[:total],
            wins: data[:wins],
            win_rate: data[:total] > 0 ? (data[:wins].to_f / data[:total] * 100).round(1) : 0.0,
            avg_finish: data[:best_finishes].empty? ? 0 : (data[:best_finishes].sum.to_f / data[:best_finishes].size).round(2),
            avg_stack: data[:total] > 0 ? (data[:total_chips].to_f / data[:total]).round(0) : 0,
            best_finish: data[:best_finishes].min || 0
          }
        end.sort_by { |r| -r[:win_rate] }
      end

      def summary
        {
          total_sessions: @sessions.size,
          total_hands: @sessions.sum { |s| s[:hands_played] },
          modes: @sessions.group_by { |s| s[:mode] }.transform_values(&:size),
          player_win_rates: player_win_rates
        }
      end

      def to_s
        lines = []
        lines << "=== Session Tracker ==="
        lines << "Total sessions: #{@sessions.size}"
        lines << "Total hands: #{@sessions.sum { |s| s[:hands_played] }}"
        lines << ""
        lines << format("%-20s %8s %6s %8s %10s %8s", "Player", "Sessions", "Wins", "WinRate%", "AvgFinish", "AvgStack")
        lines << "-" * 70
        player_win_rates.each do |r|
          lines << format("%-20s %8d %6d %7.1f%% %10.2f %8d",
                          r[:player_id], r[:sessions], r[:wins], r[:win_rate], r[:avg_finish], r[:avg_stack])
        end
        lines.join("\n")
      end

      def clear!
        @sessions = []
        save!
      end

      private

      def load_sessions
        return [] unless File.exist?(@file_path)
        JSON.parse(File.read(@file_path), symbolize_names: true)
      rescue JSON::ParserError
        []
      end

      def save!
        File.write(@file_path, JSON.pretty_generate(@sessions))
      end
    end
  end
end
