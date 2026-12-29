require_relative '../../spec_helper'
require_relative '../../support/poker'
require 'tmpdir'

RSpec.describe Blackbox::Poker::GameStats do
  let(:event_log) do
    [
      { event: 'poker.hand_started', data: {
        hand_number: 1, dealer_seat: 0, small_blind: 10, big_blind: 20,
        players: [{ id: 'p0', name: 'P0', seat: 0, stack: 1000 },
                  { id: 'p1', name: 'P1', seat: 1, stack: 1000 },
                  { id: 'p2', name: 'P2', seat: 2, stack: 1000 }]
      }},
      { event: 'poker.action', data: { hand_number: 1, street: 'preflop', player_id: 'p0', action_type: 'fold', amount: 0 }},
      { event: 'poker.action', data: { hand_number: 1, street: 'preflop', player_id: 'p1', action_type: 'raise', amount: 60 }},
      { event: 'poker.action', data: { hand_number: 1, street: 'preflop', player_id: 'p2', action_type: 'call', amount: 40 }},
      { event: 'poker.pot_awarded', data: { hand_number: 1, winners: [{ player_id: 'p1', amount: 120 }]}},
      { event: 'poker.showdown', data: { hand_number: 1, results: [{ player_id: 'p1', hand_rank: 'pair' }, { player_id: 'p2', hand_rank: 'high_card' }]}},
      { event: 'poker.hand_completed', data: { hand_number: 1, final_stacks: [{ player_id: 'p0', stack: 1000 }, { player_id: 'p1', stack: 1120 }, { player_id: 'p2', stack: 960 }]}}
    ]
  end

  subject { described_class.new(event_log) }

  it 'tracks hands dealt per player' do
    expect(subject.for_player('p0')[:hands_dealt]).to eq(1)
    expect(subject.for_player('p1')[:hands_dealt]).to eq(1)
  end

  it 'computes VPIP' do
    expect(subject.for_player('p0')[:vpip]).to eq(0.0)
    expect(subject.for_player('p1')[:vpip]).to eq(100.0)
    expect(subject.for_player('p2')[:vpip]).to eq(100.0)
  end

  it 'computes PFR' do
    expect(subject.for_player('p0')[:pfr]).to eq(0.0)
    expect(subject.for_player('p1')[:pfr]).to eq(100.0)
    expect(subject.for_player('p2')[:pfr]).to eq(0.0)
  end

  it 'computes aggression factor' do
    expect(subject.for_player('p1')[:aggression_factor]).to be > 0
  end

  it 'tracks hands won' do
    expect(subject.for_player('p1')[:hands_won]).to eq(1)
    expect(subject.for_player('p0')[:hands_won]).to eq(0)
  end

  it 'tracks total chips won' do
    expect(subject.for_player('p1')[:total_won]).to eq(120)
  end

  it 'tracks showdowns' do
    expect(subject.for_player('p1')[:showdowns]).to eq(1)
    expect(subject.for_player('p0')[:showdowns]).to eq(0)
  end

  it 'produces a sorted summary' do
    summary = subject.summary
    expect(summary.first[:total_won]).to be >= summary.last[:total_won]
  end

  it 'produces readable output' do
    expect(subject.to_s).to include('Game Statistics')
    expect(subject.to_s).to include('VPIP')
  end
end

RSpec.describe Blackbox::Poker::SessionTracker do
  let(:tmpfile) { File.join(Dir.mktmpdir, 'test_sessions.json') }
  subject { described_class.new(file_path: tmpfile) }

  after { File.delete(tmpfile) if File.exist?(tmpfile) }

  it 'starts with no sessions' do
    expect(subject.sessions).to be_empty
  end

  it 'records a session' do
    subject.record_session(
      [{ rank: 1, id: 'p0', name: 'P0', final_stack: 2000, eliminated_at: nil, hands_survived: 10 },
       { rank: 2, id: 'p1', name: 'P1', final_stack: 0, eliminated_at: 1, hands_survived: 8 }],
      mode: :tournament, num_players: 2, starting_stack: 1000, hands_played: 10
    )
    expect(subject.sessions.size).to eq(1)
  end

  it 'computes win rates across sessions' do
    3.times do
      subject.record_session(
        [{ rank: 1, id: 'p0', name: 'P0', final_stack: 2000, eliminated_at: nil, hands_survived: 10 },
         { rank: 2, id: 'p1', name: 'P1', final_stack: 0, eliminated_at: 1, hands_survived: 8 }],
        mode: :tournament, num_players: 2, starting_stack: 1000, hands_played: 10
      )
    end
    rates = subject.player_win_rates
    p0 = rates.find { |r| r[:player_id] == 'p0' }
    expect(p0[:sessions]).to eq(3)
    expect(p0[:wins]).to eq(3)
    expect(p0[:win_rate]).to eq(100.0)
    expect(p0[:avg_finish]).to eq(1.0)
  end

  it 'persists sessions to file' do
    subject.record_session(
      [{ rank: 1, id: 'p0', name: 'P0', final_stack: 2000, eliminated_at: nil, hands_survived: 10 }],
      mode: :cash, num_players: 1, starting_stack: 1000, hands_played: 5
    )
    reloaded = described_class.new(file_path: tmpfile)
    expect(reloaded.sessions.size).to eq(1)
  end

  it 'produces readable output' do
    subject.record_session(
      [{ rank: 1, id: 'p0', name: 'P0', final_stack: 2000, eliminated_at: nil, hands_survived: 10 }],
      mode: :cash, num_players: 1, starting_stack: 1000, hands_played: 5
    )
    expect(subject.to_s).to include('Session Tracker')
    expect(subject.to_s).to include('p0')
  end

  it 'can clear sessions' do
    subject.record_session(
      [{ rank: 1, id: 'p0', name: 'P0', final_stack: 2000, eliminated_at: nil, hands_survived: 10 }],
      mode: :cash, num_players: 1, starting_stack: 1000, hands_played: 5
    )
    subject.clear!
    expect(subject.sessions).to be_empty
  end
end

RSpec.describe Blackbox::Poker::AgentAdapter::AgentFactory do
  describe '.create_mixed_lineup' do
    it 'creates agents with different models' do
      configs = [
        { profile: :tight_aggressive, model: 'z-ai/glm-4.5', name: 'TAG_GLM' },
        { profile: :loose_aggressive, model: 'tencent/hy3', name: 'LAG_HY3' }
      ]
      lineup = described_class.create_mixed_lineup(configs: configs, stack: 1000)
      expect(lineup.size).to eq(2)
      expect(lineup[0].model).to eq('z-ai/glm-4.5')
      expect(lineup[1].model).to eq('tencent/hy3')
    end

    it 'accepts profile modules directly' do
      configs = [
        { profile: Blackbox::Poker::Profiles::TightAggressive, name: 'TAG1' },
        { profile: Blackbox::Poker::Profiles::Maniac, name: 'MAN1' }
      ]
      lineup = described_class.create_mixed_lineup(configs: configs, stack: 500)
      expect(lineup.size).to eq(2)
      expect(lineup[0].name).to eq('TAG1')
      expect(lineup[1].name).to eq('MAN1')
    end
  end
end

RSpec.describe Blackbox::Poker::PokerGame do
  describe 'configurable table size' do
    it 'supports 2 players (heads-up)' do
      game = Blackbox::Poker::PokerGame.new(mode: :cash, num_players: 2, starting_stack: 500, small_blind: 5, big_blind: 10)
      expect(game.players.size).to eq(2)
      game.play!(max_hands: 3)
      expect(game.hand_count).to eq(3)
    end

    it 'supports 9 players (full ring)' do
      game = Blackbox::Poker::PokerGame.new(mode: :cash, num_players: 9, starting_stack: 2000, small_blind: 10, big_blind: 20)
      expect(game.players.size).to eq(9)
      game.play!(max_hands: 2)
      expect(game.hand_count).to eq(2)
    end

    it 'supports custom blind levels' do
      game = Blackbox::Poker::PokerGame.new(
        mode: :cash, num_players: 3, starting_stack: 500,
        small_blind: 25, big_blind: 50
      )
      expect(game.small_blind).to eq(25)
      expect(game.big_blind).to eq(50)
    end
  end
end
