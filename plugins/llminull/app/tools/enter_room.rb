# frozen_string_literal: true

module Llminull
  module Tool
    class EnterRoom
      def self.name = "enter_room"
      def self.description = "Enter a static room via portal or exit back to hallway"

      def self.execute(action:, room_id: nil, **)
        case action.to_sym
        when :enter then { action: :enter_room, room_id: room_id }
        when :exit then { action: :exit_room }
        else { error: "Unknown room action: #{action}" }
        end
      end
    end
  end
end
