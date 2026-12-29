module Blackbox
  module Poker
    class GameStats
      attr_reader :player_stats

      def initialize(event_log = nil)
        @player_stats = {}
        @event_log = event_log
        @current_hand_vpip = Set.new
        @current_hand_pfr = Set.new
        @current_hand_number = nil
        analyze! if event_log
      end

      def analyze!(event_log = @event_log)
        return unless event_log

        event_log.each { |event| process_event(event) }
        compute_derived_stats!
        self
      end

      def for_player(player_id)
        @player_stats[player_id] || init_player(player_id)
      end

      def summary
        @player_stats.map do |id, stats|
          {
            player_id: id,
            hands_played: stats[:hands_dealt],
            vpip: stats[:vpip],
            pfr: stats[:pfr],
            aggression_factor: stats[:aggression_factor],
            hands_won: stats[:hands_won],
            total_won: stats[:total_won],
            showdowns: stats[:showdowns],
            showdowns_won: stats[:showdowns_won]
          }
        end.sort_by { |s| -s[:total_won] }
      end

      def to_s
        lines = []
        lines << "=== Game Statistics ==="
        lines << format("%-20s %6s %6s %6s %8s %6s %8s %8s",
                        "Player", "VPIP%", "PFR%", "AF", "Won", "Hands", "Showdown", "SD_Won")
        lines << "-" * 80
        summary.each do |s|
          lines << format("%-20s %5.1f%% %5.1f%% %6.2f %8d %6d %8d %8d",
                          s[:player_id],
                          s[:vpip] || 0,
                          s[:pfr] || 0,
                          s[:aggression_factor] || 0,
                          s[:total_won] || 0,
                          s[:hands_played] || 0,
                          s[:showdowns] || 0,
                          s[:showdowns_won] || 0)
        end
        lines.join("\n")
      end

      private

      def init_player(id)
        @player_stats[id] = {
          hands_dealt: 0,
          vpip_hands: 0,
          pfr_hands: 0,
          bets: 0,
          raises: 0,
          calls: 0,
          checks: 0,
          folds: 0,
          hands_won: 0,
          total_won: 0,
          showdowns: 0,
          showdowns_won: 0,
          vpip: 0.0,
          pfr: 0.0,
          aggression_factor: 0.0
        }
      end

      def process_event(event)
        name = event[:event] || event[:name]
        data = event[:data] || event

        case name
        when 'poker.hand_started'
          @current_hand_vpip = Set.new
          @current_hand_pfr = Set.new
          @current_hand_number = data[:hand_number]
          data[:players].each { |p| for_player(p[:id])[:hands_dealt] += 1 }

        when 'poker.action'
          stats = for_player(data[:player_id])
          track_action(stats, data[:action_type], data[:street], data[:player_id])

        when 'poker.pot_awarded'
          data[:winners].each do |w|
            stats = for_player(w[:player_id])
            stats[:hands_won] += 1
            stats[:total_won] += w[:amount]
          end

        when 'poker.showdown'
          data[:results].each { |r| for_player(r[:player_id])[:showdowns] += 1 }

        when 'poker.hand_completed'
          @current_hand_vpip.clear
          @current_hand_pfr.clear
        end
      end

      def track_action(stats, action_type, street, player_id)
        case action_type
        when 'fold'
          stats[:folds] += 1
        when 'call'
          stats[:calls] += 1
          if street == 'preflop' && !@current_hand_vpip.include?(player_id)
            @current_hand_vpip.add(player_id)
            stats[:vpip_hands] += 1
          end
        when 'raise'
          stats[:raises] += 1
          if street == 'preflop'
            if !@current_hand_vpip.include?(player_id)
              @current_hand_vpip.add(player_id)
              stats[:vpip_hands] += 1
            end
            if !@current_hand_pfr.include?(player_id)
              @current_hand_pfr.add(player_id)
              stats[:pfr_hands] += 1
            end
          end
        when 'bet'
          stats[:bets] += 1
          if street == 'preflop' && !@current_hand_pfr.include?(player_id)
            @current_hand_pfr.add(player_id)
            stats[:pfr_hands] += 1
          end
        when 'check'
          stats[:checks] += 1
        end
      end

      def compute_derived_stats!
        @player_stats.each_value do |stats|
          dealt = stats[:hands_dealt]
          stats[:vpip] = dealt > 0 ? (stats[:vpip_hands].to_f / dealt * 100).round(1) : 0.0
          stats[:pfr] = dealt > 0 ? (stats[:pfr_hands].to_f / dealt * 100).round(1) : 0.0
          aggressive = stats[:bets] + stats[:raises]
          passive = stats[:calls]
          stats[:aggression_factor] = passive > 0 ? (aggressive.to_f / passive).round(2) : aggressive.to_f
        end
      end
    end
  end
end
