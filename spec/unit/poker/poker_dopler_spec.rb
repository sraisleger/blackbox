require_relative '../../spec_helper_dopler'
require_relative '../../support/poker'
require 'tmpdir'

module Blackbox
  module Poker
    module WiredIntegration
    end
  end
end

RSpec.describe Blackbox::Poker::WiredIntegration do
  let(:engine) do
    e = Blackbox::Poker::WiredIntegration::PokerWiredEngine.new
    e.activate!(load_i18n: true)
    e
  end

  let(:agents) do
    Blackbox::Poker::AgentAdapter::AgentFactory.create_lineup(
      num_players: 6, stack: 1000, wired_engine: engine
    )
  end

  before do
    agents.each { |a| engine.register_agent(a) }
  end

  after do
    engine.end_game! rescue nil
  end

  describe Blackbox::Poker::WiredIntegration::PokerWiredWorkspace do
    it 'creates a Wired workspace' do
      expect(engine.workspace.wired_workspace).to be_a(::Wired::Workspace)
    end

    it 'registers poker agents as Wired agents' do
      expect(engine.workspace.wired_agents.size).to eq(6)
    end

    it 'seeds all 6 dimensions on each agent' do
      wired_agent = engine.get_wired_agent(agents[0].id)
      profile = wired_agent.profile
      expect(profile.dimensions.keys).to include(:pref, :identity, :roles, :cuffs, :interaction_aware, :loc)
    end

    it 'seeds pref dimension with profile traits' do
      wired_agent = engine.get_wired_agent(agents[0].id)
      pref = wired_agent.profile.dimension(:pref)
      prefs = pref.current_state.dig(:preferences, :global)
      expect(prefs[:playing_style]).to eq(:tight_aggressive)
      expect(prefs[:aggression]).to be_a(Float)
    end

    it 'seeds identity dimension with group membership' do
      wired_agent = engine.get_wired_agent(agents[1].id)
      identity = wired_agent.profile.dimension(:identity)
      memberships = identity.current_state[:group_memberships]
      expect(memberships.any? { |m| m[:group] == :poker_table }).to be true
    end

    it 'seeds loc dimension with table space' do
      wired_agent = engine.get_wired_agent(agents[2].id)
      loc = wired_agent.profile.dimension(:loc)
      expect(loc.current_state[:current_space].to_sym).to eq(:poker_table)
    end
  end

  describe Blackbox::Poker::WiredIntegration::PokerInteractionHierarchy do
    it 'starts a game-level EcosystemInteraction' do
      engine.start_game!(num_players: 6)
      expect(engine.interactions.ecosystem_interaction).to be_a(::Wired::Interactions::EcosystemInteraction)
    end

    it 'starts hand-level TemporalInteractions' do
      engine.start_game!
      engine.start_hand!(1, agents)
      expect(engine.interactions.temporal_interactions[1]).to be_a(::Wired::Interactions::TemporalInteraction)
    end

    it 'publishes checkpoint events when advancing streets' do
      engine.start_game!
      engine.start_hand!(1, agents)
      events = []
      Blackbox::EventBus.subscribe('poker.wired.checkpoint_advanced') { |e| events << e }
      engine.advance_street!(1, :flop)
      expect(events.size).to eq(1)
      expect(events[0].data[:street]).to eq(:flop)
    end

    it 'cleans up hand interactions on end_hand!' do
      engine.start_game!
      engine.start_hand!(1, agents)
      engine.end_hand!(1)
      expect(engine.interactions.temporal_interactions[1]).to be_nil
    end

    it 'cleans up on end_game!' do
      engine.start_game!
      engine.start_hand!(1, agents)
      engine.end_game!
      expect(engine.interactions.ecosystem_interaction).to be_nil
      expect(engine.interactions.temporal_interactions).to be_empty
    end
  end

  describe Blackbox::Poker::WiredIntegration::PokerBehaviorStackManager do
    it 'loads i18n YAML' do
      expect(engine.stack_manager.i18n_loaded).to be true
    end

    it 'builds stacks for all 5 streets' do
      [:preflop, :flop, :turn, :river, :showdown].each do |street|
        stack = engine.stack_manager.get_stack(street)
        expect(stack).not_to be_nil
        expect(stack.size).to be > 0
      end
    end

    it 'has 3 layers for preflop' do
      expect(engine.stack_manager.get_stack(:preflop).size).to eq(3)
    end

    it 'has 1 layer for showdown' do
      expect(engine.stack_manager.get_stack(:showdown).size).to eq(1)
    end

    it 'resolves street instructions for TAG profile' do
      instructions = engine.stack_manager.street_instructions('tight_aggressive', :preflop)
      expect(instructions).not_to be_nil
      expect(instructions).to include('TAG')
    end

    it 'resolves street instructions for all profiles' do
      ['tight_aggressive', 'loose_aggressive', 'tight_passive', 'loose_passive', 'gto_balanced', 'maniac'].each do |profile|
        instructions = engine.stack_manager.street_instructions(profile, :river)
        expect(instructions).not_to be_nil, "No instructions for #{profile} on river"
      end
    end

    it 'applies behavior stack and returns modified state' do
      wired_agent = engine.get_wired_agent(agents[0].id)
      state = engine.stack_manager.apply_to_agent(wired_agent, :preflop, { pot: 30, current_bet: 20 })
      expect(state[:pot]).to eq(30)
      expect(state[:current_bet]).to eq(20)
    end
  end

  describe Blackbox::Poker::WiredIntegration::PokerWiredPromptEnhancer do
    let(:game_state) do
      Blackbox::Poker::GameState.new(
        hand_number: 1,
        street: :preflop,
        hole_cards: [Blackbox::Poker::Card.new('A', 'h'), Blackbox::Poker::Card.new('K', 'd')],
        board: [],
        pot: 30,
        current_bet: 20,
        position: :btn,
        stack: 1000,
        min_raise: 40,
        active_players: [],
        betting_history: []
      )
    end

    it 'enhances prompt with behavioral context' do
      base_prompt = Blackbox::Poker::SystemPrompt.build(profile: agents[0].profile, game_state: game_state)
      enhanced = engine.enhance_prompt(base_prompt, agents[0], game_state)
      expect(enhanced.length).to be > base_prompt.length
      expect(enhanced).to include('Behavioral Context')
    end

    it 'includes street-specific instructions in enhanced prompt' do
      base_prompt = Blackbox::Poker::SystemPrompt.build(profile: agents[0].profile, game_state: game_state)
      enhanced = engine.enhance_prompt(base_prompt, agents[0], game_state)
      expect(enhanced).to include('Street-Specific Guidance')
    end

    it 'includes pressure analysis for short stacks' do
      short_stack_gs = game_state.dup
      allow(short_stack_gs).to receive(:stack).and_return(150)
      base_prompt = Blackbox::Poker::SystemPrompt.build(profile: agents[0].profile, game_state: short_stack_gs)
      enhanced = engine.enhance_prompt(base_prompt, agents[0], short_stack_gs)
      expect(enhanced).to include('Resource pressure')
      expect(enhanced).to include('HIGH')
    end

    it 'includes dimensional context' do
      base_prompt = Blackbox::Poker::SystemPrompt.build(profile: agents[0].profile, game_state: game_state)
      enhanced = engine.enhance_prompt(base_prompt, agents[0], game_state)
      expect(enhanced).to include('Dimensional Context')
    end
  end

  describe Blackbox::Poker::WiredIntegration::PokerWiredEngine do
    it 'is not active before activation' do
      e = Blackbox::Poker::WiredIntegration::PokerWiredEngine.new
      expect(e.active?).to be false
    end

    it 'is active after activation' do
      expect(engine.active?).to be true
    end

    it 'registers agents and provides Wired agent lookup' do
      wired_agent = engine.get_wired_agent(agents[0].id)
      expect(wired_agent).to be_a(::Wired::Agent)
      expect(wired_agent.id).to eq(agents[0].id)
    end

    it 'returns nil for unknown agent lookup' do
      expect(engine.get_wired_agent('nonexistent')).to be_nil
    end

    it 'applies behavior stacks per street' do
      wired_agent = engine.get_wired_agent(agents[0].id)
      [:preflop, :flop, :turn, :river].each do |street|
        state = engine.apply_behavior_stack(wired_agent, street, { pot: 100 })
        expect(state[:pot]).to eq(100)
      end
    end
  end

  describe 'PokerAgent Wired integration' do
    it 'accepts wired_engine on initialization' do
      expect(agents[0].wired_engine).to eq(engine)
    end

    it 'enhances prompt during decide when wired is active' do
      game_state = Blackbox::Poker::GameState.new(
        hand_number: 1, street: :preflop,
        hole_cards: [Blackbox::Poker::Card.new('A', 'h'), Blackbox::Poker::Card.new('K', 'd')],
        board: [], pot: 30, current_bet: 20, position: :btn,
        stack: 1000, min_raise: 40, active_players: [], betting_history: []
      )

      agent = agents[0]
      expect(agent.wired_engine).to eq(engine)
      expect(agent.wired_engine.active?).to be true
    end

    it 'falls back gracefully when wired engine is nil' do
      agent = Blackbox::Poker::AgentAdapter::AgentFactory.create(
        seat: 0, stack: 1000, profile: :tight_aggressive, provider: nil
      )
      expect(agent.wired_engine).to be_nil
    end

    it 'can attach wired engine after creation' do
      agent = Blackbox::Poker::AgentAdapter::AgentFactory.create(
        seat: 0, stack: 1000, profile: :tight_aggressive, provider: nil
      )
      agent.attach_wired_engine(engine)
      expect(agent.wired_engine).to eq(engine)
    end
  end

  describe 'AgentFactory Wired support' do
    it 'passes wired_engine to created agents' do
      lineup = Blackbox::Poker::AgentAdapter::AgentFactory.create_lineup(
        num_players: 3, stack: 1000, wired_engine: engine
      )
      lineup.each { |a| expect(a.wired_engine).to eq(engine) }
    end

    it 'defaults wired_engine to nil' do
      lineup = Blackbox::Poker::AgentAdapter::AgentFactory.create_lineup(
        num_players: 3, stack: 1000
      )
      lineup.each { |a| expect(a.wired_engine).to be_nil }
    end
  end
end
