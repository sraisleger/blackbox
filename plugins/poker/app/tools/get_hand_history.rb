module Blackbox
  module Poker
    module Tool
      class GetHandHistory < Blackbox::Tool::BaseTool
        name "poker_get_hand_history"
        description "Get formatted betting actions in the current hand — all actions " \
                    "across all streets with player IDs and amounts."

        parameter :actions, type: :array, required: true,
          description: "Array of action hashes with :street, :player_id, :action_type, :amount"

        def self.execute(actions:, **)
          return { actions: [], description: "No actions yet this hand" } if actions.nil? || actions.empty?

          by_street = actions.group_by { |a| a[:street] }
          formatted = by_street.map do |street, street_actions|
            {
              street: street,
              actions: street_actions.map do |a|
                amt = a[:amount] && a[:amount] > 0 ? " #{a[:amount]}" : ""
                "#{a[:player_id]}: #{a[:action_type].upcase}#{amt}"
              end
            }
          end

          {
            total_actions: actions.size,
            streets: formatted,
            description: summarize(actions)
          }
        end

        private

        def self.summarize(actions)
          streets = actions.map { |a| a[:street] }.uniq
          raises = actions.count { |a| a[:action_type].to_s == 'raise' || a[:action_type].to_s == 'bet' }
          folds = actions.count { |a| a[:action_type].to_s == 'fold' }
          calls = actions.count { |a| a[:action_type].to_s == 'call' }
          "#{streets.size} street(s) played, #{raises} raise(s)/bet(s), #{calls} call(s), #{folds} fold(s)"
        end
      end
    end
  end
end
