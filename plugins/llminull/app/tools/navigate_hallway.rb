# frozen_string_literal: true

module Llminull
  module Tool
    class NavigateHallway
      def self.name = "navigate_hallway"
      def self.description = "Move through the current hallway or turn at an intersection"

      def self.execute(direction:, **)
        case direction.to_sym
        when :forward then { action: :move_forward }
        when :turn_left then { action: :turn, direction: :left }
        when :turn_right then { action: :turn, direction: :right }
        when :turn_around then { action: :turn, direction: :around }
        when :stop then { action: :stop }
        else { error: "Unknown direction: #{direction}" }
        end
      end
    end
  end
end
