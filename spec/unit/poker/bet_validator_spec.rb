require_relative '../../spec_helper'
require_relative '../../support/poker'

module Blackbox
  module Poker
    RSpec.describe BetValidator do
      let(:validator) { BetValidator.new }
      let(:pot) { PotManager.new }
      let(:big_blind) { 20 }

      let(:player) do
        AgentAdapter::TestBot.new(id: 'p1', name: 'P1', seat: 0, stack: 500, style: :random)
      end

      describe 'fold' do
        it 'always valid' do
          expect(validator.validate(Action.fold, player, pot, [], big_blind)).to be true
        end
      end

      describe 'check' do
        it 'valid when no bet to call' do
          expect(validator.validate(Action.check, player, pot, [], big_blind)).to be true
        end

        it 'invalid when there is a bet to call' do
          pot.add_bet('p2', 50)
          expect(validator.validate(Action.check, player, pot, [], big_blind)).to be false
          expect(validator.errors).not_to be_empty
        end
      end

      describe 'call' do
        it 'valid when there is a bet to call' do
          pot.add_bet('p2', 50)
          expect(validator.validate(Action.call(50), player, pot, [], big_blind)).to be true
        end

        it 'invalid when nothing to call' do
          expect(validator.validate(Action.call(50), player, pot, [], big_blind)).to be false
        end
      end

      describe 'bet' do
        it 'valid when no existing bet and amount >= big blind' do
          expect(validator.validate(Action.bet(50), player, pot, [], big_blind)).to be true
        end

        it 'invalid when there is already a bet' do
          pot.add_bet('p2', 50)
          expect(validator.validate(Action.bet(50), player, pot, [], big_blind)).to be false
        end

        it 'invalid when bet is less than big blind' do
          expect(validator.validate(Action.bet(10), player, pot, [], big_blind)).to be false
        end
      end

      describe 'raise' do
        it 'valid when raise is at least min raise' do
          pot.add_bet('p2', 50)
          pot.add_bet('p1', 0)
          expect(validator.validate(Action.raise_to(70), player, pot, [], big_blind)).to be true
        end

        it 'valid when raise is all-in for less than min' do
          pot.add_bet('p2', 50)
          short_player = AgentAdapter::TestBot.new(id: 'p1', name: 'P1', seat: 0, stack: 10, style: :random)
          expect(validator.validate(Action.raise_to(60), short_player, pot, [], big_blind)).to be true
        end
      end

      describe '#normalized_action' do
        it 'caps call at player stack' do
          pot.add_bet('p2', 1000)
          short_player = AgentAdapter::TestBot.new(id: 'p1', name: 'P1', seat: 0, stack: 100, style: :random)
          normalized = validator.normalized_action(Action.call(1000), short_player, pot)
          expect(normalized.amount).to eq(100)
        end
      end
    end
  end
end
