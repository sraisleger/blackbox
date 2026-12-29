module Blackbox
  module VaultRace
    module AgentAdapter
      class Base
        attr_reader :id, :name, :role, :team_id, :adapter_type
        attr_accessor :current_room_id, :held_items, :wired_agent

        def initialize(id:, name:, role:, team_id:, current_room_id:, adapter_type: :base, **opts)
          @id = id
          @name = name
          @role = role
          @team_id = team_id
          @current_room_id = current_room_id
          @adapter_type = adapter_type
          @held_items = []
          @opts = opts
        end

        def decide(room_state)
          raise NotImplementedError, "#{self.class} must implement #decide"
        end

        def active? = true
        def can_act? = true

        def to_h
          { id: @id, name: @name, role: @role, team_id: @team_id,
            current_room: @current_room_id, adapter_type: @adapter_type }
        end
      end
    end
  end
end
