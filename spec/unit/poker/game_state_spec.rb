require_relative '../../spec_helper'
require_relative '../../support/poker'

module Blackbox
  module Poker
    RSpec.describe Action do
      describe 'factory methods' do
        it 'creates fold action' do
          action = Action.fold
          expect(action.fold?).to be true
          expect(action.amount).to eq(0)
        end

        it 'creates check action' do
          action = Action.check
          expect(action.check?).to be true
        end

        it 'creates call action' do
          action = Action.call(50)
          expect(action.call?).to be true
          expect(action.amount).to eq(50)
        end

        it 'creates raise action' do
          action = Action.raise_to(150)
          expect(action.raise?).to be true
          expect(action.amount).to eq(150)
        end

        it 'creates bet action' do
          action = Action.bet(75)
          expect(action.bet?).to be true
          expect(action.amount).to eq(75)
        end
      end

      describe '#to_s' do
        it 'returns string representation' do
          expect(Action.fold.to_s).to eq('FOLD')
          expect(Action.check.to_s).to eq('CHECK')
          expect(Action.call(50).to_s).to eq('CALL 50')
          expect(Action.raise_to(150).to_s).to eq('RAISE 150')
          expect(Action.bet(75).to_s).to eq('BET 75')
        end
      end

      describe '#to_h' do
        it 'returns hash' do
          expect(Action.call(50).to_h).to eq({ type: :call, amount: 50 })
        end
      end
    end

    RSpec.describe GameState do
      let(:game_state) do
        GameState.new(
          hand_number: 1,
          street: :preflop,
          board: [Card.parse('Ah'), Card.parse('Kd'), Card.parse('Qc')],
          pot: 150,
          current_bet: 60,
          min_raise: 20,
          big_blind: 20,
          dealer_seat: 0,
          active_players: [
            PlayerSnapshot.new(id: 'p1', name: 'P1', stack: 500, position: :btn,
              current_bet: 60, folded: false, all_in: false, seat: 0)
          ],
          hole_cards: [Card.parse('Ah'), Card.parse('Ad')],
          position: :btn,
          stack: 500,
          betting_history: [
            BettingAction.new(player_id: 'p1', action_type: :raise, amount: 60, street: :preflop, hand_number: 1)
          ],
          to_act_seat: 0
        )
      end

      describe '#to_prompt_hash' do
        it 'serializes to a hash suitable for LLM prompts' do
          hash = game_state.to_prompt_hash
          expect(hash[:hand_number]).to eq(1)
          expect(hash[:street]).to eq('preflop')
          expect(hash[:board]).to eq(['Ah', 'Kd', 'Qc'])
          expect(hash[:pot]).to eq(150)
          expect(hash[:your_cards]).to eq(['Ah', 'Ad'])
          expect(hash[:your_position]).to eq('BTN')
          expect(hash[:players]).to be_an(Array)
          expect(hash[:actions_this_hand]).to be_an(Array)
        end

        it 'does not expose other players hole cards' do
          hash = game_state.to_prompt_hash
          hash[:players].each do |p|
            expect(p).not_to have_key(:hole_cards)
          end
        end
      end
    end
  end
end
