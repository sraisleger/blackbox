require_relative 'agent_adapter'
require_relative '../services/action'

module Blackbox
  module Poker
    module AgentAdapter
      class TestBot < Base
        STYLES = %i[fold_call raise_always random].freeze

        def initialize(id:, name:, seat:, stack:, style: :random, seed: nil)
          super(id: id, name: name, seat: seat, stack: stack, adapter_type: :test_bot)
          @style = style
          @rng = seed ? Random.new(seed) : Random.new
        end

        def decide(game_state)
          case @style
          when :fold_call then fold_or_call(game_state)
          when :raise_always then raise_or_call(game_state)
          when :random then random_action(game_state)
          else random_action(game_state)
          end
        end

        private

        def fold_or_call(game_state)
          to_call = game_state.current_bet - (game_state.active_players.find { |p| p.id == @id }&.current_bet || 0)
          if to_call <= 0
            Action.check
          elsif to_call >= @stack
            Action.call(@stack)
          else
            @rng.rand < 0.5 ? Action.fold : Action.call(to_call)
          end
        end

        def raise_or_call(game_state)
          to_call = game_state.current_bet - (game_state.active_players.find { |p| p.id == @id }&.current_bet || 0)
          if to_call <= 0
            bet_amount = [game_state.big_blind * (1 + @rng.rand(3)).to_i, @stack].min
            Action.bet(bet_amount)
          else
            if @rng.rand < 0.7
              raise_total = [game_state.current_bet + game_state.big_blind * (1 + @rng.rand(3)).to_i, @stack + (game_state.active_players.find { |p| p.id == @id }&.current_bet || 0)].min
              Action.raise_to(raise_total)
            else
              Action.call([to_call, @stack].min)
            end
          end
        end

        def random_action(game_state)
          to_call = game_state.current_bet - (game_state.active_players.find { |p| p.id == @id }&.current_bet || 0)
          roll = @rng.rand

          if to_call <= 0
            return Action.check if roll < 0.4
            bet_amount = [game_state.big_blind * (1 + @rng.rand(4)).to_i, @stack].min
            Action.bet(bet_amount)
          else
            return Action.fold if roll < 0.3 && to_call > @stack / 4
            return Action.call([to_call, @stack].min) if roll < 0.7
            raise_total = [game_state.current_bet + game_state.big_blind * (1 + @rng.rand(3)).to_i, @stack + (game_state.active_players.find { |p| p.id == @id }&.current_bet || 0)].min
            Action.raise_to(raise_total)
          end
        end
      end
    end
  end
end
