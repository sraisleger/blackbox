require_relative '../../spec_helper'
require_relative '../../support/poker'
require 'tmpdir'

RSpec.describe Blackbox::Poker::ActionParser do
  describe '.parse' do
    it 'parses fold action' do
      action = described_class.parse("I think I should fold here.\nACTION: fold")
      expect(action.type).to eq(:fold)
    end

    it 'parses check action' do
      action = described_class.parse("No bet to call, I check.\nACTION: check")
      expect(action.type).to eq(:check)
    end

    it 'parses call action' do
      action = described_class.parse("I'll call the bet.\nACTION: call 50")
      expect(action.type).to eq(:call)
      expect(action.amount).to eq(50)
    end

    it 'parses raise action with amount' do
      action = described_class.parse("I have a strong hand, raising.\nACTION: raise 150")
      expect(action.type).to eq(:raise)
      expect(action.amount).to eq(150)
    end

    it 'parses bet action with amount' do
      action = described_class.parse("I'll bet.\nACTION: bet 80")
      expect(action.type).to eq(:bet)
      expect(action.amount).to eq(80)
    end

    it 'is case insensitive' do
      action = described_class.parse("ACTION: FOLD")
      expect(action.type).to eq(:fold)
    end

    it 'defaults to fold on nil response' do
      action = described_class.parse(nil)
      expect(action.type).to eq(:fold)
    end

    it 'defaults to fold on empty response' do
      action = described_class.parse("")
      expect(action.type).to eq(:fold)
    end

    it 'defaults to fold when no ACTION line found' do
      action = described_class.parse("I'm not sure what to do here.")
      expect(action.type).to eq(:fold)
    end

    it 'defaults to fold on unparseable action' do
      action = described_class.parse("ACTION: something_weird")
      expect(action.type).to eq(:fold)
    end

    it 'extracts last ACTION line when multiple present' do
      action = described_class.parse("ACTION: call 50\nActually, I changed my mind.\nACTION: raise 200")
      expect(action.type).to eq(:raise)
      expect(action.amount).to eq(200)
    end
  end
end

RSpec.describe Blackbox::Poker::SystemPrompt do
  let(:profile) { Blackbox::Poker::Profiles::TightAggressive.build_profile }

  describe '.build' do
    it 'returns a string with all sections' do
      game_state = double(
        hand_number: 1,
        street: :preflop,
        hole_cards: [Blackbox::Poker::Card.new('A', 'h'), Blackbox::Poker::Card.new('K', 'd')],
        board: [],
        pot: 30,
        current_bet: 20,
        position: :btn,
        stack: 1000,
        min_raise: 40,
        active_players: [{ id: 'p0', seat: 0, stack: 1000, current_bet: 0, folded: false }],
        betting_history: []
      )

      prompt = described_class.build(profile: profile, game_state: game_state)

      expect(prompt).to include('## Your Role')
      expect(prompt).to include('## Game Rules')
      expect(prompt).to include('## Current Situation')
      expect(prompt).to include('## Available Actions')
      expect(prompt).to include('## Available Tools')
      expect(prompt).to include('## Output Format')
      expect(prompt).to include('ACTION:')
      expect(prompt).to include('Hand #1')
      expect(prompt).to include('PREFLOP')
      expect(prompt).to include('Ah Kd')
    end
  end

  describe '.role_section' do
    it 'includes profile instructions' do
      section = described_class.role_section(profile)
      expect(section).to include('tight-aggressive')
      expect(section).to include('TAG')
    end
  end

  describe '.available_actions_section' do
    it 'shows FOLD and CALL when there is a bet' do
      gs = double(current_bet: 20, min_raise: 40)
      section = described_class.available_actions_section(gs)
      expect(section).to include('FOLD')
      expect(section).to include('CALL 20')
      expect(section).to include('RAISE')
    end

    it 'shows CHECK when no bet' do
      gs = double(current_bet: 0, min_raise: 20)
      section = described_class.available_actions_section(gs)
      expect(section).to include('CHECK')
      expect(section).not_to include('CALL')
    end
  end
end

RSpec.describe Blackbox::Poker::AgentAdapter::PokerAgent do
  let(:profile) { Blackbox::Poker::Profiles::TightAggressive.build_profile }

  describe 'initialization' do
    it 'creates agent with profile and stack' do
      agent = described_class.new(
        id: 'tag_0', name: 'TAG_0', seat: 0,
        stack: 1000, profile: profile
      )
      expect(agent.id).to eq('tag_0')
      expect(agent.name).to eq('TAG_0')
      expect(agent.seat).to eq(0)
      expect(agent.stack).to eq(1000)
      expect(agent.profile_name).to eq('tight_aggressive')
      expect(agent.adapter_type).to eq(:poker_agent)
    end
  end

  describe '#can_act?' do
    it 'returns true when active with chips' do
      agent = described_class.new(
        id: 'tag_0', name: 'TAG_0', seat: 0,
        stack: 1000, profile: profile
      )
      expect(agent.can_act?).to be true
    end

    it 'returns false when folded' do
      agent = described_class.new(
        id: 'tag_0', name: 'TAG_0', seat: 0,
        stack: 1000, profile: profile
      )
      agent.folded = true
      expect(agent.can_act?).to be false
    end

    it 'returns false when all in' do
      agent = described_class.new(
        id: 'tag_0', name: 'TAG_0', seat: 0,
        stack: 1000, profile: profile
      )
      agent.all_in = true
      expect(agent.can_act?).to be false
    end

    it 'returns false with no chips' do
      agent = described_class.new(
        id: 'tag_0', name: 'TAG_0', seat: 0,
        stack: 0, profile: profile
      )
      expect(agent.can_act?).to be false
    end
  end

  describe '#decide without provider' do
    it 'returns fold action when no provider set (stub)' do
      agent = described_class.new(
        id: 'tag_0', name: 'TAG_0', seat: 0,
        stack: 1000, profile: profile
      )
      game_state = double(
        hand_number: 1, street: :preflop,
        hole_cards: [Blackbox::Poker::Card.new('A', 'h'), Blackbox::Poker::Card.new('K', 'd')],
        board: [], pot: 30, current_bet: 20, position: :btn,
        stack: 1000, min_raise: 40,
        active_players: [{ id: 'p0', seat: 0, stack: 1000, current_bet: 0, folded: false }],
        betting_history: []
      )
      action = agent.decide(game_state)
      expect(action.type).to eq(:fold)
    end
  end

  describe '#reset_for_new_hand!' do
    it 'resets hand state' do
      agent = described_class.new(
        id: 'tag_0', name: 'TAG_0', seat: 0,
        stack: 1000, profile: profile
      )
      agent.hole_cards = ['Ah', 'Kd']
      agent.current_bet = 50
      agent.folded = true
      agent.has_acted_this_round = true

      agent.reset_for_new_hand!

      expect(agent.hole_cards).to be_nil
      expect(agent.current_bet).to eq(0)
      expect(agent.folded).to be false
      expect(agent.has_acted_this_round).to be false
    end
  end
end

RSpec.describe Blackbox::Poker::AgentAdapter::AgentFactory do
  describe '.create' do
    it 'creates a PokerAgent from a profile module' do
      agent = described_class.create(
        seat: 0, stack: 1000,
        profile: Blackbox::Poker::Profiles::TightAggressive
      )
      expect(agent).to be_a(Blackbox::Poker::AgentAdapter::PokerAgent)
      expect(agent.profile_name).to eq('tight_aggressive')
      expect(agent.name).to eq('tight_aggressive_0')
    end

    it 'creates a PokerAgent from a profile name symbol' do
      agent = described_class.create(
        seat: 2, stack: 500,
        profile: :maniac
      )
      expect(agent.profile_name).to eq('maniac')
      expect(agent.id).to eq('maniac_2')
    end

    it 'creates a PokerAgent from a profile name string' do
      agent = described_class.create(
        seat: 1, stack: 500,
        profile: 'gto_balanced'
      )
      expect(agent.profile_name).to eq('gto_balanced')
    end

    it 'raises on unknown profile' do
      expect {
        described_class.create(seat: 0, stack: 1000, profile: :nonexistent)
      }.to raise_error(ArgumentError)
    end

    it 'accepts custom name' do
      agent = described_class.create(
        seat: 0, stack: 1000,
        profile: :tight_aggressive,
        name: 'Alice'
      )
      expect(agent.name).to eq('Alice')
    end
  end

  describe '.create_lineup' do
    it 'creates a lineup of agents with different profiles' do
      lineup = described_class.create_lineup(num_players: 6, stack: 1000)
      expect(lineup.size).to eq(6)
      expect(lineup.map(&:profile_name)).to contain_exactly(
        'tight_aggressive', 'loose_aggressive', 'tight_passive',
        'loose_passive', 'gto_balanced', 'maniac'
      )
    end

    it 'creates fewer agents for smaller tables' do
      lineup = described_class.create_lineup(num_players: 3, stack: 500)
      expect(lineup.size).to eq(3)
      expect(lineup.map(&:seat)).to eq([0, 1, 2])
    end
  end
end

RSpec.describe Blackbox::Poker::GameLogger do
  let(:tmp_path) { File.join(Dir.mktmpdir, 'test_game.jsonl') }

  it 'logs hands as JSON lines' do
    logger = described_class.new(file_path: tmp_path)

    logger.start_hand(
      hand_number: 1,
      dealer_seat: 0,
      small_blind: 10,
      big_blind: 20,
      players: [{ id: 'p0', seat: 0, stack: 1000, profile: 'tag' }],
      hole_cards: { 'p0' => [Blackbox::Poker::Card.new('A', 'h'), Blackbox::Poker::Card.new('K', 'd')] }
    )

    logger.log_action(street: :preflop, player_id: 'p0', action_type: :raise, amount: 60)
    logger.log_board([Blackbox::Poker::Card.new('T', 'c'), Blackbox::Poker::Card.new('7', 's'), Blackbox::Poker::Card.new('2', 'h')])
    logger.log_winners([{ player_id: 'p0', amount: 120 }])
    logger.end_hand({ 'p0' => 1120 })

    expect(logger.hands.size).to eq(1)
    expect(logger.hands[0][:hand_number]).to eq(1)
    expect(logger.hands[0][:actions].size).to eq(1)
    expect(logger.hands[0][:winners][0][:amount]).to eq(120)

    lines = File.read(tmp_path).strip.split("\n")
    expect(lines.size).to eq(1)
    require 'json'
    data = JSON.parse(lines[0])
    expect(data['hand_number']).to eq(1)
    expect(data['actions'][0]['action']).to eq('raise')
  end

  it 'produces summary stats' do
    logger = described_class.new(file_path: tmp_path)
    expect(logger.summary[:total_hands]).to eq(0)
  end
end

RSpec.describe Blackbox::Poker::HandReplay do
  it 'produces human-readable output' do
    replay = described_class.new
    replay.game_header(mode: :cash, num_players: 6, starting_stack: 1000, blinds: { sb: 10, bb: 20 })
    replay.hand_header(hand_number: 1, dealer_seat: 0, blinds: { sb: 10, bb: 20 },
                       players: [{ name: 'TAG', hole_cards: [Blackbox::Poker::Card.new('A', 'h'), Blackbox::Poker::Card.new('K', 'd')] }])
    replay.street_header(street: :preflop, board: [], pot: 30)
    replay.action(player_name: 'TAG', action_type: :raise, amount: 60, position: 'BTN')
    replay.street_header(street: :flop, board: [Blackbox::Poker::Card.new('T', 'c'), Blackbox::Poker::Card.new('7', 's'), Blackbox::Poker::Card.new('2', 'h')], pot: 120)
    replay.action(player_name: 'TAG', action_type: :bet, amount: 80)
    replay.winner(player_id: 'TAG', amount: 200)
    replay.hand_end({ 'TAG' => 1200 })
    replay.game_end([{ rank: 1, name: 'TAG', profile: 'tight_aggressive', final_stack: 1200 }])

    output = replay.to_s
    expect(output).to include('Hand #1')
    expect(output).to include('PREFLOP')
    expect(output).to include('TAG: raise 60')
    expect(output).to include('TAG wins 200')
    expect(output).to include('GAME COMPLETE')
  end
end
