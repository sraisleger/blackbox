require_relative '../../spec_helper'
require_relative '../../support/poker'

module Blackbox
  module Poker
    RSpec.describe PokerGame do
      let(:factory) do
        ->(seat) {
          AgentAdapter::TestBot.new(
            id: "bot_#{seat}",
            name: "Bot #{seat + 1}",
            seat: seat,
            stack: 1000,
            style: %i[random fold_call raise_always random fold_call][seat % 5],
            seed: seat + 1
          )
        }
      end

      describe 'cash game' do
        let(:game) do
          PokerGame.new(mode: :cash, num_players: 6, starting_stack: 1000,
                        small_blind: 10, big_blind: 20, agent_factory: factory,
                        event_log: false)
        end

        it 'creates 6 players' do
          expect(game.players.size).to eq(6)
        end

        it 'assigns positions' do
          positions = game.players.map(&:position)
          expect(positions).to include(:btn, :sb, :bb, :utg, :mp, :co)
        end

        it 'plays multiple hands without crashing' do
          results = game.play!(max_hands: 10)
          expect(results).to be_an(Array)
          expect(results.size).to eq(6)
          expect(game.hand_count).to eq(10)
        end

        it 'rotates dealer button' do
          initial_button = game.dealer_seat
          game.play!(max_hands: 1)
          expect(game.dealer_seat).to eq((initial_button + 1) % 6)
        end

        it 'conserves total chips' do
          total_before = game.players.sum(&:stack)
          game.play!(max_hands: 20)
          total_after = game.players.sum(&:stack)
          expect(total_after).to eq(total_before)
        end

        it 'produces final results sorted by stack' do
          results = game.play!(max_hands: 10)
          stacks = results.map { |r| r[:final_stack] }
          expect(stacks).to eq(stacks.sort.reverse)
        end
      end

      describe 'tournament mode' do
        let(:schedule) do
          [
            { level: 1, sb: 10,  bb: 20,  hands: 5 },
            { level: 2, sb: 25,  bb: 50,  hands: 5 },
            { level: 3, sb: 50,  bb: 100, hands: 5 }
          ]
        end

        let(:game) do
          PokerGame.new(mode: :tournament, num_players: 6, starting_stack: 500,
                        small_blind: 10, big_blind: 20, agent_factory: factory,
                        blind_schedule: schedule, event_log: false)
        end

        it 'increases blinds at scheduled intervals' do
          game.play!(max_hands: 5)
          expect(game.small_blind).to eq(25)
          expect(game.big_blind).to eq(50)
        end

        it 'ends when one player remains' do
          game.play!(max_hands: 200)
          expect(game.game_over?).to be true
          active = game.players.count { |p| p.stack > 0 }
          expect(active).to be <= 1
        end
      end

      describe 'event logging' do
        let(:game) do
          PokerGame.new(mode: :cash, num_players: 3, starting_stack: 1000,
                        small_blind: 10, big_blind: 20, agent_factory: factory,
                        event_log: true)
        end

        it 'captures game events' do
          game.play!(max_hands: 3)
          expect(game.event_log).not_to be_empty
          event_names = game.event_log.map { |e| e[:event] }
          expect(event_names).to include('poker.game_started')
          expect(event_names).to include('poker.hand_started')
          expect(event_names).to include('poker.action')
          expect(event_names).to include('poker.hand_completed')
          expect(event_names).to include('poker.game_completed')
        end
      end
    end
  end
end
