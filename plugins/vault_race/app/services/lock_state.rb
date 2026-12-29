module Blackbox
  module VaultRace
    class LockState
      attr_reader :solved, :hint_tokens_used

      def initialize
        @solved = {}
        @hint_tokens_used = {}
      end

      def solved?(puzzle_id) = @solved.key?(puzzle_id)
      def solve!(puzzle_id, solved_by:, tick:) = @solved[puzzle_id] = { solved_by: solved_by, at_tick: tick }
      def hints_used(puzzle_id) = @hint_tokens_used[puzzle_id] || 0
      def use_hint!(puzzle_id) = @hint_tokens_used[puzzle_id] = hints_used(puzzle_id) + 1
      def solved_count = @solved.size
      def hints_used_total = @hint_tokens_used.values.sum
    end
  end
end
