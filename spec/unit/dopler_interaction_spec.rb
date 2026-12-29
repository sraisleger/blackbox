require 'spec_helper'

RSpec.describe Blackbox::Wired::InteractionIntegration do
  before do
    Blackbox::Wired.activate!(boot: false)
    Blackbox::EventBus.clear_events!
  end

  after do
    Blackbox::Wired.deactivate!
    Blackbox::EventBus.clear_events!
  end

  let(:wired_ws) { Wired::Workspace.new(:test_ws) }
  let(:agent1) { Wired::Agent.new(id: 'agent_a', name: 'AgentA') }
  let(:agent2) { Wired::Agent.new(id: 'agent_b', name: 'AgentB') }

  describe '.interaction_types' do
    it 'returns a hash of interaction type symbols to classes' do
      types = described_class.interaction_types
      expect(types[:base]).to eq(Wired::Interactions::BaseInteraction)
      expect(types[:temporal]).to eq(Wired::Interactions::TemporalInteraction)
      expect(types[:swarm]).to eq(Wired::Interactions::SwarmInteraction)
    end

    it 'is memoized' do
      first = described_class.interaction_types
      second = described_class.interaction_types
      expect(first.object_id).to eq(second.object_id)
    end
  end

  describe '.create' do
    it 'creates a base interaction by default' do
      interaction = described_class.create(workspace: wired_ws)
      expect(interaction).to be_a(Wired::Interactions::BaseInteraction)
    end

    it 'creates the specified interaction type' do
      interaction = described_class.create(type: :temporal, workspace: wired_ws, duration: 10)
      expect(interaction).to be_a(Wired::Interactions::TemporalInteraction)
    end

    it 'falls back to base for unknown types' do
      interaction = described_class.create(type: :nonexistent, workspace: wired_ws)
      expect(interaction).to be_a(Wired::Interactions::BaseInteraction)
    end

    it 'publishes a wired.interaction.created event' do
      events = []
      Blackbox::EventBus.subscribe('wired.interaction.*') { |e| events << e.name }

      described_class.create(participants: [agent1], workspace: wired_ws)
      expect(events).to include('wired.interaction.created')
    end

    it 'passes participants to the interaction' do
      interaction = described_class.create(participants: [agent1, agent2], workspace: wired_ws)
      expect(interaction.participants).to include(agent1, agent2)
    end

    it 'passes config to the interaction' do
      interaction = described_class.create(type: :swarm, workspace: wired_ws, emergence_threshold: 0.8)
      expect(interaction.config[:emergence_threshold]).to eq(0.8)
    end
  end

  describe '.execute' do
    it 'executes a base interaction and publishes lifecycle events' do
      events = []
      Blackbox::EventBus.subscribe('wired.interaction.*') { |e| events << e.name }

      interaction = described_class.create(participants: [agent1], workspace: wired_ws)
      described_class.execute(interaction)

      expect(events).to include('wired.interaction.starting')
      expect(events).to include('wired.interaction.completed')
    end

    it 'publishes failed event on error' do
      events = []
      Blackbox::EventBus.subscribe('wired.interaction.*') { |e| events << e.name }

      interaction = described_class.create(workspace: wired_ws)
      allow(interaction).to receive(:execute).and_raise(StandardError, 'test error')

      expect { described_class.execute(interaction) }.to raise_error('test error')
      expect(events).to include('wired.interaction.failed')
    end

    it 'returns the interaction result' do
      interaction = described_class.create(participants: [agent1], workspace: wired_ws)
      result = described_class.execute(interaction)
      expect(result).not_to be nil
    end
  end

  describe '.add_actor_participant' do
    it 'adds the underlying agent from an Actor to the interaction' do
      interaction = described_class.create(workspace: wired_ws)
      profile = Blackbox::Actor::Profile.new(name: 'TestActor')
      actor = Blackbox::Actor::Base.new(agent: agent1, profile: profile)

      described_class.add_actor_participant(interaction, actor)
      expect(interaction.participants).to include(agent1)
    end

    it 'publishes a participant_added event' do
      events = []
      Blackbox::EventBus.subscribe('wired.interaction.participant_added') { |e| events << e }

      interaction = described_class.create(workspace: wired_ws)
      profile = Blackbox::Actor::Profile.new(name: 'TestActor')
      actor = Blackbox::Actor::Base.new(agent: agent1, profile: profile)

      described_class.add_actor_participant(interaction, actor)
      expect(events).not_to be_empty
      expect(events.first.data[:actor_id]).to eq(actor.id)
    end
  end
end
