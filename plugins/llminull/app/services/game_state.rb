# frozen_string_literal: true

module Llminull
  class GameState
    attr_reader :current_hallway, :hooks_found, :rooms_visited, :narrative_arc

    def initialize
      @current_hallway = "hallway_a"
      @hooks_found = []
      @rooms_visited = []
      @narrative_arc = 0.0
    end

    def discover_hook(hook_id)
      @hooks_found << hook_id unless @hooks_found.include?(hook_id)
    end

    def enter_room(room_id)
      @rooms_visited << room_id unless @rooms_visited.include?(room_id)
    end

    def exit_room
      @current_hallway = "hallway_#{@rooms_visited.length + 1}"
    end

    def advance_hallway
      @current_hallway = "hallway_#{@hooks_found.length + 1}"
    end

    def advance_arc(amount)
      @narrative_arc = [1.0, @narrative_arc + amount].min
    end

    def arc_complete?
      @narrative_arc >= 1.0
    end
  end
end
