module Blackbox
  module VaultRace
    class Inventory
      COMBINATIONS = {
        %w[wire battery] => "makeshift_key",
        %w[cloth oil]    => "torch"
      }.freeze

      def initialize
        @items = {}          # item_id => holder_agent_id
      end

      def item_ids = @items.keys
      def add(item_id, holder:) = @items[item_id] = holder
      def holder_of(item_id) = @items[item_id]

      def combine(item_a, item_b)
        key = [item_a, item_b].sort
        result = COMBINATIONS[key]
        return { success: false, reason: "no known combination" } unless result

        @items.delete(item_a)
        @items.delete(item_b)
        @items[result] = "team_pool"
        { success: true, produced: result }
      end
    end
  end
end
