module Blackbox
  module VaultRace
    Action = Struct.new(:type, :target, :args, :agent_id, keyword_init: true) do
      def self.move(exit_direction) = new(type: :move, target: exit_direction, args: nil)
      def self.inspect(object_id) = new(type: :inspect, target: object_id, args: nil)
      def self.combine(item_a, item_b) = new(type: :combine, target: "#{item_a}+#{item_b}", args: [item_a, item_b])
      def self.share_clue(clue_id) = new(type: :share_clue, target: clue_id, args: nil)
      def self.attempt(puzzle_id, answer) = new(type: :attempt, target: puzzle_id, args: answer)
      def self.request_hint(puzzle_id) = new(type: :request_hint, target: puzzle_id, args: nil)
      def self.wait = new(type: :wait, target: nil, args: nil)

      def to_s
        case type
        when :move          then "MOVE #{target}"
        when :inspect       then "INSPECT #{target}"
        when :combine       then "COMBINE #{args[0]} #{args[1]}"
        when :share_clue    then "SHARE_CLUE #{target}"
        when :attempt       then "ATTEMPT #{target} #{args}"
        when :request_hint  then "REQUEST_HINT #{target}"
        when :wait          then "WAIT"
        end
      end
    end
  end
end
