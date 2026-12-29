module Blackbox
  module VaultRace
    class Room
      attr_reader :id, :name, :objects, :exits, :puzzle_ids

      def initialize(id:, name:, objects:, exits:, puzzle_ids: [])
        @id = id
        @name = name
        @objects = objects       # [{ id:, name:, inspectable:, clue_id: }]
        @exits = exits           # [{ direction:, target_room_id:, locked_by_puzzle_id: }]
        @puzzle_ids = puzzle_ids
      end

      def locked_exits(lock_state) = exits.select { |e| e[:locked_by_puzzle_id] && !lock_state.solved?(e[:locked_by_puzzle_id]) }
      def open_exits(lock_state) = exits - locked_exits(lock_state)
    end
  end
end
