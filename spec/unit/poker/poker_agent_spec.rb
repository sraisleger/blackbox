require_relative '../../spec_helper'
require_relative '../../support/poker'

module Blackbox
  module Poker
    RSpec.describe AgentAdapter::Base do
      let(:agent) { AgentAdapter::Base.new(id: 'a1', name: 'Agent 1', seat: 0, stack: 1000) }

      it 'has correct attributes' do
        expect(agent.id).to eq('a1')
        expect(agent.name).to eq('Agent 1')
        expect(agent.seat).to eq(0)
        expect(agent.stack).to eq(1000)
        expect(agent.adapter_type).to eq(:base)
      end

      it 'starts not folded, not all-in' do
        expect(agent.folded).to be false
        expect(agent.all_in).to be false
        expect(agent.active?).to be true
        expect(agent.can_act?).to be true
      end

      it 'resets for new hand' do
        agent.folded = true
        agent.current_bet = 100
        agent.reset_for_new_hand!
        expect(agent.folded).to be false
        expect(agent.current_bet).to eq(0)
        expect(agent.hole_cards).to be_nil
      end

      it 'resets for new round' do
        agent.has_acted_this_round = true
        agent.reset_for_new_round!
        expect(agent.has_acted_this_round).to be false
      end

      it 'raises NotImplementedError for decide' do
        expect { agent.decide(nil) }.to raise_error(NotImplementedError)
      end
    end

    RSpec.describe AgentAdapter::TestBot do
      let(:bot) { AgentAdapter::TestBot.new(id: 'b1', name: 'Bot 1', seat: 0, stack: 1000, style: :random, seed: 42) }

      it 'has adapter_type :test_bot' do
        expect(bot.adapter_type).to eq(:test_bot)
      end

      it 'returns an Action from decide' do
        game_state = GameState.new(
          hand_number: 1, street: :preflop, board: [], pot: 30,
          current_bet: 20, min_raise: 20, big_blind: 20, dealer_seat: 0,
          active_players: [PlayerSnapshot.new(id: 'b1', name: 'Bot 1', stack: 1000,
            position: :btn, current_bet: 0, folded: false, all_in: false, seat: 0)],
          hole_cards: [Card.parse('Ah'), Card.parse('Kd')],
          position: :btn, stack: 1000, betting_history: [], to_act_seat: 0
        )
        action = bot.decide(game_state)
        expect(action).to be_a(Action)
        expect([:fold, :check, :call, :raise, :bet]).to include(action.type)
      end

      it 'is deterministic with same seed' do
        bot2 = AgentAdapter::TestBot.new(id: 'b2', name: 'Bot 2', seat: 1, stack: 1000, style: :random, seed: 42)
        game_state = GameState.new(
          hand_number: 1, street: :preflop, board: [], pot: 30,
          current_bet: 20, min_raise: 20, big_blind: 20, dealer_seat: 0,
          active_players: [PlayerSnapshot.new(id: 'b1', name: 'Bot 1', stack: 1000,
            position: :btn, current_bet: 0, folded: false, all_in: false, seat: 0)],
          hole_cards: [Card.parse('Ah'), Card.parse('Kd')],
          position: :btn, stack: 1000, betting_history: [], to_act_seat: 0
        )
        action1 = bot.decide(game_state)
        action2 = bot2.decide(game_state)
        expect(action1.type).to eq(action2.type)
        expect(action1.amount).to eq(action2.amount)
      end
    end
  end
end
