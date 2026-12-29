require_relative '../../spec_helper'
require_relative '../../support/poker'

module Blackbox
  module Poker
    RSpec.describe HandEvaluator do
      def c(str) = Card.parse(str)

      describe '.evaluate' do
        it 'raises on fewer than 5 cards' do
          expect { HandEvaluator.evaluate([c('Ah'), c('Kh'), c('Qh')]) }.to raise_error(ArgumentError)
        end

        it 'raises on more than 7 cards' do
          cards = 8.times.map { c('Ah') }
          expect { HandEvaluator.evaluate(cards) }.to raise_error(ArgumentError)
        end
      end

      describe 'hand rankings' do
        it 'evaluates royal flush' do
          cards = [c('Ah'), c('Kh'), c('Qh'), c('Jh'), c('Th')]
          result = HandEvaluator.evaluate(cards)
          expect(result.rank_name).to eq(:royal_flush)
          expect(result.rank_value).to eq(9)
        end

        it 'evaluates straight flush' do
          cards = [c('9h'), c('8h'), c('7h'), c('6h'), c('5h')]
          result = HandEvaluator.evaluate(cards)
          expect(result.rank_name).to eq(:straight_flush)
          expect(result.rank_value).to eq(8)
        end

        it 'evaluates four of a kind' do
          cards = [c('Ah'), c('Ad'), c('Ac'), c('As'), c('Kh')]
          result = HandEvaluator.evaluate(cards)
          expect(result.rank_name).to eq(:four_of_a_kind)
          expect(result.rank_value).to eq(7)
        end

        it 'evaluates full house' do
          cards = [c('Ah'), c('Ad'), c('Ac'), c('Kh'), c('Kd')]
          result = HandEvaluator.evaluate(cards)
          expect(result.rank_name).to eq(:full_house)
          expect(result.rank_value).to eq(6)
        end

        it 'evaluates flush' do
          cards = [c('Ah'), c('9h'), c('7h'), c('4h'), c('2h')]
          result = HandEvaluator.evaluate(cards)
          expect(result.rank_name).to eq(:flush)
          expect(result.rank_value).to eq(5)
        end

        it 'evaluates straight' do
          cards = [c('9h'), c('8d'), c('7c'), c('6s'), c('5h')]
          result = HandEvaluator.evaluate(cards)
          expect(result.rank_name).to eq(:straight)
          expect(result.rank_value).to eq(4)
        end

        it 'evaluates wheel straight (A-2-3-4-5)' do
          cards = [c('Ah'), c('2d'), c('3c'), c('4s'), c('5h')]
          result = HandEvaluator.evaluate(cards)
          expect(result.rank_name).to eq(:straight)
          expect(result.tiebreakers).to eq([3])
        end

        it 'evaluates three of a kind' do
          cards = [c('Ah'), c('Ad'), c('Ac'), c('Kh'), c('Qd')]
          result = HandEvaluator.evaluate(cards)
          expect(result.rank_name).to eq(:three_of_a_kind)
          expect(result.rank_value).to eq(3)
        end

        it 'evaluates two pair' do
          cards = [c('Ah'), c('Ad'), c('Kc'), c('Kh'), c('Qd')]
          result = HandEvaluator.evaluate(cards)
          expect(result.rank_name).to eq(:two_pair)
          expect(result.rank_value).to eq(2)
        end

        it 'evaluates pair' do
          cards = [c('Ah'), c('Ad'), c('Kc'), c('Qh'), c('Jd')]
          result = HandEvaluator.evaluate(cards)
          expect(result.rank_name).to eq(:pair)
          expect(result.rank_value).to eq(1)
        end

        it 'evaluates high card' do
          cards = [c('Ah'), c('Kd'), c('Qc'), c('Jh'), c('9d')]
          result = HandEvaluator.evaluate(cards)
          expect(result.rank_name).to eq(:high_card)
          expect(result.rank_value).to eq(0)
        end
      end

      describe '7-card evaluation' do
        it 'finds best 5 from 7 cards' do
          cards = [c('Ah'), c('Ad'), c('Ac'), c('As'), c('Kh'), c('2d'), c('3c')]
          result = HandEvaluator.evaluate(cards)
          expect(result.rank_name).to eq(:four_of_a_kind)
        end

        it 'finds flush from 7 cards' do
          cards = [c('Ah'), c('Kh'), c('Qh'), c('Jh'), c('9h'), c('2d'), c('3c')]
          result = HandEvaluator.evaluate(cards)
          expect(result.rank_name).to eq(:flush)
        end

        it 'finds straight from 7 cards' do
          cards = [c('9h'), c('8d'), c('7c'), c('6s'), c('5h'), c('2d'), c('Kc')]
          result = HandEvaluator.evaluate(cards)
          expect(result.rank_name).to eq(:straight)
        end
      end

      describe '.compare' do
        it 'higher rank wins' do
          flush = HandEvaluator.evaluate([c('Ah'), c('9h'), c('7h'), c('4h'), c('2h')])
          straight = HandEvaluator.evaluate([c('9h'), c('8d'), c('7c'), c('6s'), c('5h')])
          expect(HandEvaluator.compare(flush, straight)).to be > 0
        end

        it 'same rank uses tiebreakers' do
          pair_aces = HandEvaluator.evaluate([c('Ah'), c('Ad'), c('Kc'), c('Qh'), c('Jd')])
          pair_kings = HandEvaluator.evaluate([c('Kh'), c('Kd'), c('Ac'), c('Qh'), c('Jd')])
          expect(HandEvaluator.compare(pair_aces, pair_kings)).to be > 0
        end

        it 'exact tie returns 0' do
          hand1 = HandEvaluator.evaluate([c('Ah'), c('Ad'), c('Kc'), c('Qh'), c('Jd')])
          hand2 = HandEvaluator.evaluate([c('As'), c('Ac'), c('Kh'), c('Qd'), c('Jc')])
          expect(HandEvaluator.compare(hand1, hand2)).to eq(0)
        end
      end

      describe 'Result' do
        it '#wins_against? returns true for better hand' do
          flush = HandEvaluator.evaluate([c('Ah'), c('9h'), c('7h'), c('4h'), c('2h')])
          pair = HandEvaluator.evaluate([c('Ah'), c('Ad'), c('Kc'), c('Qh'), c('Jd')])
          expect(flush.wins_against?(pair)).to be true
        end

        it '#ties? returns true for equal hands' do
          hand1 = HandEvaluator.evaluate([c('Ah'), c('Ad'), c('Kc'), c('Qh'), c('Jd')])
          hand2 = HandEvaluator.evaluate([c('As'), c('Ac'), c('Kh'), c('Qd'), c('Jc')])
          expect(hand1.ties?(hand2)).to be true
        end
      end
    end
  end
end
