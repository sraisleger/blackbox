module Blackbox
  module Poker
    class PotManager
      Pot = Struct.new(:amount, :eligible_players, :is_side_pot, keyword_init: true)

      attr_reader :pots, :contributions, :round_contributions

      def initialize
        @pots = [Pot.new(amount: 0, eligible_players: [], is_side_pot: false)]
        @contributions = {}
        @round_contributions = {}
      end

      def add_bet(player_id, amount)
        @contributions[player_id] = (@contributions[player_id] || 0) + amount
        @round_contributions[player_id] = (@round_contributions[player_id] || 0) + amount
        @pots.first.amount += amount
      end

      def total_pot
        @pots.sum(&:amount)
      end

      def current_bet
        return 0 if @round_contributions.empty?
        @round_contributions.values.max
      end

      def contribution_for(player_id)
        @round_contributions[player_id] || 0
      end

      def total_contribution_for(player_id)
        @contributions[player_id] || 0
      end

      def amount_to_call(player_id)
        current_bet - contribution_for(player_id)
      end

      def reset!
        @pots = [Pot.new(amount: 0, eligible_players: [], is_side_pot: false)]
        @contributions = {}
        @round_contributions = {}
      end

      def reset_round!
        @round_contributions = {}
      end

      def collect_side_pots!(players)
        return if @contributions.empty?

        all_in_amounts = players
          .select { |p| p[:all_in] }
          .map { |p| @contributions[p[:id]] }
          .sort
          .uniq

        return if all_in_amounts.empty?

        max_contribution = @contributions.values.max
        levels = [0] + all_in_amounts
        levels << max_contribution if max_contribution > all_in_amounts.last

        @pots = []
        levels.each_cons(2) do |prev_level, level|
          pot_amount = 0
          eligible = []

          @contributions.each do |pid, total|
            next unless total > prev_level
            contribution_in_level = [total, level].min - prev_level
            pot_amount += contribution_in_level
            player = players.find { |p| p[:id] == pid }
            eligible << pid if player && !player[:folded] && total >= level
          end

          if pot_amount > 0
            @pots << Pot.new(
              amount: pot_amount,
              eligible_players: eligible,
              is_side_pot: prev_level > 0
            )
          end
        end
      end

      def distribute!(showdown_results)
        results = []
        @pots.each do |pot|
          next if pot.amount == 0
          eligible_results = if pot.eligible_players.empty?
            showdown_results
          else
            showdown_results.select { |r| pot.eligible_players.include?(r[:player_id]) }
          end
          next if eligible_results.empty?

          best = eligible_results.map { |r| r[:hand] }.max
          winners = eligible_results.select { |r| (r[:hand] <=> best) == 0 }
          share = pot.amount / winners.size

          winners.each do |w|
            results << { player_id: w[:player_id], amount: share, pot: pot }
          end
        end
        results
      end

      def distribute_uncontested(winner_id)
        results = [{ player_id: winner_id, amount: total_pot, pot: @pots.first }]
        @pots.each { |p| p.amount = 0 }
        results
      end
    end
  end
end
