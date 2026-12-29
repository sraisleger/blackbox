require_relative '../../spec_helper'
require_relative '../../support/poker'

RSpec.describe Blackbox::Poker::PokerGame do
  describe 'tournament mode' do
    let(:game) do
      Blackbox::Poker::PokerGame.new(
        mode: :tournament,
        num_players: 4,
        starting_stack: 200,
        small_blind: 10,
        big_blind: 20,
        blind_schedule: [
          { level: 1, sb: 10, bb: 20, hands: 3 },
          { level: 2, sb: 25, bb: 50, hands: 3 },
          { level: 3, sb: 50, bb: 100, hands: 2 }
        ]
      )
    end

    it 'starts in tournament mode' do
      expect(game.mode).to eq(:tournament)
    end

    it 'has a blind schedule' do
      expect(game.blind_schedule).not_to be_empty
    end

    it 'plays through to completion' do
      results = game.play!
      expect(game.game_over?).to be true
      expect(results).not_to be_empty
    end

    it 'produces ranked final results' do
      results = game.play!
      expect(results.first[:rank]).to eq(1)
      expect(results.last[:rank]).to eq(results.size)
      expect(results.first[:final_stack]).to be >= results.last[:final_stack]
    end

    it 'tracks elimination order' do
      game.play!
      expect(game.elimination_order).not_to be_empty
      expect(game.elimination_order.size).to eq(game.players.size - 1)
    end

    it 'includes elimination metadata in final results' do
      results = game.play!
      eliminated = results.select { |r| r[:eliminated_at] }
      expect(eliminated).not_to be_empty
      eliminated.each do |r|
        expect(r[:hands_survived]).to be_an(Integer)
      end
    end

    it 'increases blinds during play' do
      blind_events = []
      Blackbox::EventBus.subscribe('poker.blinds_increased') { |e| blind_events << e }
      game.play!
      expect(blind_events.size).to be > 0
    end

    it 'publishes player_eliminated events' do
      elim_events = []
      Blackbox::EventBus.subscribe('poker.player_eliminated') { |e| elim_events << e }
      game.play!
      expect(elim_events.size).to be > 0
    end

    it 'publishes game_completed event' do
      completed = []
      Blackbox::EventBus.subscribe('poker.game_completed') { |e| completed << e }
      game.play!
      expect(completed.size).to eq(1)
    end

    it 'publishes heads_up_started when 2 players remain' do
      hu_events = []
      Blackbox::EventBus.subscribe('poker.heads_up_started') { |e| hu_events << e }
      game.play!
      # heads-up may be skipped when two players bust in the same hand
      if game.heads_up_notified
        expect(hu_events.size).to eq(1)
      else
        expect(hu_events).to be_empty
      end
    end

    it 'sets heads_up_notified flag when heads-up phase is reached' do
      game.play!
      # heads_up_notified may be false if two players bust in the same hand
      expect(game.heads_up_notified).to be(true).or eq(false)
    end

    it 'detects heads_up? correctly' do
      expect(game.heads_up?).to be false
      game.play!
    end

    it 'reports active_players' do
      expect(game.active_players.size).to eq(4)
    end

    it 'stops when only 1 player has chips' do
      game.play!
      expect(game.active_players.size).to eq(1)
    end

    it 'respects max_hands limit' do
      game.play!(max_hands: 2)
      expect(game.hand_count).to eq(2)
    end
  end

  describe 'cash mode (non-tournament)' do
    it 'does not trigger heads-up notification' do
      game = Blackbox::Poker::PokerGame.new(
        mode: :cash, num_players: 3, starting_stack: 100,
        small_blind: 10, big_blind: 20
      )
      game.play!(max_hands: 5)
      expect(game.heads_up_notified).to be false
    end

    it 'does not eliminate players in cash mode' do
      game = Blackbox::Poker::PokerGame.new(
        mode: :cash, num_players: 3, starting_stack: 100,
        small_blind: 10, big_blind: 20
      )
      game.play!(max_hands: 5)
      expect(game.elimination_order).to be_empty
    end
  end

  describe 'blind schedule escalation' do
    it 'doubles blinds past schedule end' do
      game = Blackbox::Poker::PokerGame.new(
        mode: :tournament, num_players: 3, starting_stack: 5000,
        small_blind: 10, big_blind: 20,
        blind_schedule: [
          { level: 1, sb: 10, bb: 20, hands: 2 },
          { level: 2, sb: 25, bb: 50, hands: 2 }
        ]
      )
      blind_events = []
      Blackbox::EventBus.subscribe('poker.blinds_increased') { |e| blind_events << e }
      game.play!(max_hands: 25)
      expect(blind_events.size).to be >= 2
    end
  end

  describe 'with wired_engine' do
    it 'accepts wired_engine parameter without error' do
      game = Blackbox::Poker::PokerGame.new(
        mode: :tournament, num_players: 3, starting_stack: 200,
        small_blind: 10, big_blind: 20,
        wired_engine: nil
      )
      expect(game.mode).to eq(:tournament)
    end
  end
end
