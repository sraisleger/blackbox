module Blackbox
  module VaultRace
    class Puzzle
      attr_reader :id, :room_id, :description, :required_items, :required_clues, :solution, :hint_tiers

      def initialize(id:, room_id:, description:, required_items: [], required_clues: [], solution:, hint_tiers: [])
        @id = id
        @room_id = room_id
        @description = description
        @required_items = required_items
        @required_clues = required_clues
        @solution = solution
        @hint_tiers = hint_tiers
      end

      def satisfiable?(inventory, known_clues)
        (required_items - inventory.item_ids).empty? &&
          (required_clues - known_clues).empty?
      end

      def check(attempt) = normalize(attempt) == normalize(solution)

      private
      def normalize(s) = s.to_s.strip.downcase.gsub(/\s+/, " ")
    end
  end
end
