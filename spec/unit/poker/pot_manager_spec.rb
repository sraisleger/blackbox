require_relative '../../spec_helper'
require_relative '../../support/poker'

module Blackbox
  module Poker
    RSpec.describe PotManager do
      let(:pot) { PotManager.new }

      describe '#add_bet' do
        it 'accumulates bets into the main pot' do
          pot.add_bet('p1', 50)
          pot.add_bet('p2', 50)
          expect(pot.total_pot).to eq(100)
        end

        it 'tracks individual contributions' do
          pot.add_bet('p1', 30)
          pot.add_bet('p2', 50)
          expect(pot.contribution_for('p1')).to eq(30)
          expect(pot.contribution_for('p2')).to eq(50)
        end
      end

      describe '#current_bet' do
        it 'returns the highest contribution' do
          pot.add_bet('p1', 30)
          pot.add_bet('p2', 80)
          expect(pot.current_bet).to eq(80)
        end

        it 'returns 0 when no bets' do
          expect(pot.current_bet).to eq(0)
        end
      end

      describe '#amount_to_call' do
        it 'returns difference between current bet and contribution' do
          pot.add_bet('p1', 50)
          pot.add_bet('p2', 50)
          pot.add_bet('p3', 100)
          expect(pot.amount_to_call('p1')).to eq(50)
          expect(pot.amount_to_call('p3')).to eq(0)
        end
      end

      describe '#distribute_uncontested' do
        it 'awards entire pot to winner' do
          pot.add_bet('p1', 50)
          pot.add_bet('p2', 50)
          results = pot.distribute_uncontested('p1')
          expect(results.first[:player_id]).to eq('p1')
          expect(results.first[:amount]).to eq(100)
        end
      end

      describe '#distribute!' do
        it 'awards pot to best hand' do
          pot.add_bet('p1', 50)
          pot.add_bet('p2', 50)

          hand_a = HandEvaluator.evaluate([Card.parse('Ah'), Card.parse('Ad'), Card.parse('Kc'), Card.parse('Qh'), Card.parse('Jd')])
          hand_b = HandEvaluator.evaluate([Card.parse('2h'), Card.parse('3d'), Card.parse('7c'), Card.parse('9s'), Card.parse('5h')])

          results = pot.distribute!([
            { player_id: 'p1', hand: hand_a },
            { player_id: 'p2', hand: hand_b }
          ])

          expect(results.first[:player_id]).to eq('p1')
          expect(results.first[:amount]).to eq(100)
        end

        it 'splits pot on tie' do
          pot.add_bet('p1', 60)
          pot.add_bet('p2', 60)

          hand_a = HandEvaluator.evaluate([Card.parse('Ah'), Card.parse('Ad'), Card.parse('Kc'), Card.parse('Qh'), Card.parse('Jd')])
          hand_b = HandEvaluator.evaluate([Card.parse('As'), Card.parse('Ac'), Card.parse('Kh'), Card.parse('Qd'), Card.parse('Jc')])

          results = pot.distribute!([
            { player_id: 'p1', hand: hand_a },
            { player_id: 'p2', hand: hand_b }
          ])

          expect(results.size).to eq(2)
          expect(results.sum { |r| r[:amount] }).to eq(120)
        end
      end

      describe '#collect_side_pots!' do
        it 'creates side pots when players are all-in for different amounts' do
          pot.add_bet('p1', 100)
          pot.add_bet('p2', 300)
          pot.add_bet('p3', 300)

          pot.collect_side_pots!([
            { id: 'p1', folded: false, all_in: true },
            { id: 'p2', folded: false, all_in: false },
            { id: 'p3', folded: false, all_in: false }
          ])

          expect(pot.pots.size).to be >= 2
          expect(pot.pots.sum(&:amount)).to eq(700)
        end
      end

      describe '#reset!' do
        it 'clears all pots and contributions' do
          pot.add_bet('p1', 50)
          pot.reset!
          expect(pot.total_pot).to eq(0)
          expect(pot.contributions).to be_empty
        end
      end
    end
  end
end
