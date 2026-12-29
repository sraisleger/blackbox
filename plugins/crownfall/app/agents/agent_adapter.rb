module Blackbox
  module Crownfall
    module AgentAdapter
      class Base
        attr_reader :id, :name, :seat, :adapter_type
        attr_accessor :treasury, :territories, :units, :at_war_with,
                      :active_pacts, :eliminated, :wired_agent,
                      :sub_commanders, :capital_territory_id

        def initialize(id:, name:, seat:, adapter_type: :base, **opts)
          @id = id
          @name = name
          @seat = seat
          @adapter_type = adapter_type
          @treasury = opts[:starting_treasury] || 0
          @territories = []
          @units = {}
          @at_war_with = Set.new
          @active_pacts = {}
          @eliminated = false
          @sub_commanders = []
          @capital_territory_id = nil
          @opts = opts
        end

        def decide(game_state)
          raise NotImplementedError, "#{self.class} must implement #decide"
        end

        def active?
          !@eliminated && @territories.any?
        end

        def can_act?
          !@eliminated && @territories.any?
        end

        def reset_for_new_turn!
        end

        def to_h
          { id: @id, name: @name, seat: @seat, treasury: @treasury,
            territories: @territories.size, adapter_type: @adapter_type,
            sub_commanders: @sub_commanders&.map(&:id) || [] }
        end
      end
    end
  end
end
