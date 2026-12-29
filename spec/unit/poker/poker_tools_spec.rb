require_relative '../../spec_helper'
require_relative '../../support/poker'

RSpec.describe Blackbox::Poker::Tool::EvaluateHand do
  it 'has correct tool name' do
    expect(described_class.name).to eq('poker_evaluate_hand')
  end

  it 'evaluates a 7-card hand' do
    result = described_class.execute(
      hole_cards: ['Ah', 'Kd'],
      board_cards: ['Qc', 'Js', 'Tc', '2h', '5d']
    )
    expect(result[:hand_rank]).to eq('straight')
    expect(result[:score]).to be > 0
    expect(result[:best_five].size).to eq(5)
  end

  it 'returns error for fewer than 5 cards' do
    result = described_class.execute(
      hole_cards: ['Ah', 'Kd'],
      board_cards: []
    )
    expect(result[:error]).to include('Need at least 5')
  end

  it 'describes hand correctly' do
    result = described_class.execute(
      hole_cards: ['Ah', 'Ad'],
      board_cards: ['Ac', 'As', 'Kd', '2h', '5d']
    )
    expect(result[:description]).to eq('Four of a Kind')
  end
end

RSpec.describe Blackbox::Poker::Tool::CalculatePotOdds do
  it 'has correct tool name' do
    expect(described_class.name).to eq('poker_calculate_pot_odds')
  end

  it 'calculates pot odds correctly' do
    result = described_class.execute(pot_size: 100, call_amount: 50)
    expect(result[:pot_odds]).to eq(0.3333)
    expect(result[:pot_odds_percent]).to eq(33.3)
    expect(result[:required_equity_percent]).to eq(33.3)
    expect(result[:pot_after_call]).to eq(150)
  end

  it 'returns error for zero call amount' do
    result = described_class.execute(pot_size: 100, call_amount: 0)
    expect(result[:error]).to include('positive')
  end

  it 'gives recommendation for profitable call' do
    result = described_class.execute(pot_size: 200, call_amount: 20)
    expect(result[:recommendation]).to include('Profitable')
  end
end

RSpec.describe Blackbox::Poker::Tool::GetPositionInfo do
  it 'has correct tool name' do
    expect(described_class.name).to eq('poker_get_position_info')
  end

  it 'returns button position for dealer seat' do
    result = described_class.execute(seat: 0, dealer_seat: 0, num_players: 6)
    expect(result[:position]).to eq(:btn)
    expect(result[:position_name]).to eq('Button')
    expect(result[:positional_advantage]).to eq(0.95)
  end

  it 'returns UTG for seat 3 with dealer at 0' do
    result = described_class.execute(seat: 3, dealer_seat: 0, num_players: 6)
    expect(result[:position]).to eq(:utg)
  end

  it 'lists players acting after' do
    result = described_class.execute(seat: 0, dealer_seat: 0, num_players: 6)
    expect(result[:acts_after_you].size).to eq(5)
  end
end

RSpec.describe Blackbox::Poker::Tool::GetBetSizing do
  it 'has correct tool name' do
    expect(described_class.name).to eq('poker_get_bet_sizing')
  end

  it 'returns multiple sizing options' do
    result = described_class.execute(pot_size: 100, your_stack: 500)
    expect(result[:recommended_sizings].size).to be >= 3
    names = result[:recommended_sizings].map { |s| s[:name] }
    expect(names).to include('1/3 pot', '1/2 pot', 'Pot-sized')
  end

  it 'limits sizings to stack size' do
    result = described_class.execute(pot_size: 100, your_stack: 40)
    amounts = result[:recommended_sizings].map { |s| s[:amount] }
    expect(amounts.max).to be <= 40
  end
end

RSpec.describe Blackbox::Poker::Tool::GetStackInfo do
  it 'has correct tool name' do
    expect(described_class.name).to eq('poker_get_stack_info')
  end

  it 'calculates effective stack' do
    players = [
      { id: 'p0', seat: 0, stack: 500, folded: false },
      { id: 'p1', seat: 1, stack: 200, folded: false },
      { id: 'p2', seat: 2, stack: 800, folded: true }
    ]
    result = described_class.execute(players: players, pot_size: 100)
    expect(result[:effective_stack]).to eq(200)
    expect(result[:active_players]).to eq(2)
    expect(result[:stack_to_pot_ratio]).to eq(2.0)
  end
end

RSpec.describe Blackbox::Poker::Tool::GetHandHistory do
  it 'has correct tool name' do
    expect(described_class.name).to eq('poker_get_hand_history')
  end

  it 'formats actions by street' do
    actions = [
      { street: :preflop, player_id: 'p0', action_type: :raise, amount: 60 },
      { street: :preflop, player_id: 'p1', action_type: :call, amount: 60 },
      { street: :flop, player_id: 'p0', action_type: :bet, amount: 80 },
      { street: :flop, player_id: 'p1', action_type: :fold, amount: 0 }
    ]
    result = described_class.execute(actions: actions)
    expect(result[:total_actions]).to eq(4)
    expect(result[:streets].size).to eq(2)
    expect(result[:streets][0][:street]).to eq(:preflop)
  end

  it 'handles empty actions' do
    result = described_class.execute(actions: [])
    expect(result[:actions]).to eq([])
    expect(result[:description]).to include('No actions')
  end
end
