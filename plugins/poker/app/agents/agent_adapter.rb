module Blackbox
  module Poker
    module AgentAdapter
      class Base
        attr_reader :id, :name, :seat, :adapter_type
        attr_accessor :stack, :hole_cards, :current_bet, :folded, :all_in,
                      :position, :has_acted_this_round

        def initialize(id:, name:, seat:, stack:, adapter_type: :base, **opts)
          @id = id
          @name = name
          @seat = seat
          @stack = stack
          @adapter_type = adapter_type
          @hole_cards = nil
          @current_bet = 0
          @folded = false
          @all_in = false
          @position = nil
          @has_acted_this_round = false
          @opts = opts
        end

        def decide(game_state)
          raise NotImplementedError, "#{self.class} must implement #decide"
        end

        def reset_for_new_hand!
          @hole_cards = nil
          @current_bet = 0
          @folded = false
          @all_in = false
          @has_acted_this_round = false
        end

        def reset_for_new_round!
          @has_acted_this_round = false
        end

        def active?
          !@folded && @stack > 0
        end

        def can_act?
          !@folded && !@all_in && @stack > 0
        end

        def to_h
          { id: @id, name: @name, seat: @seat, stack: @stack,
            adapter_type: @adapter_type, position: @position&.to_s }
        end
      end
    end
  end
end
