require 'spec_helper'

RSpec.describe Blackbox::Wired::EventBridge do
  before do
    Blackbox::Wired.activate!(boot: false)
    described_class.uninstall!
    Blackbox::EventBus.clear_events!
    described_class.install!
  end

  after do
    described_class.uninstall!
    Blackbox::EventBus.clear_events!
    Blackbox::Wired.deactivate!
  end

  describe '.install!' do
    it 'sets the installed flag' do
      described_class.install!
      expect(described_class.installed).to be true
    end

    it 'is idempotent' do
      described_class.install!
      expect { described_class.install! }.not_to raise_error
    end
  end

  describe '.uninstall!' do
    it 'resets the installed flag' do
      described_class.install!
      described_class.uninstall!
      expect(described_class.installed).to be false
    end
  end

  describe 'event forwarding' do
    it 'forwards agent events to EventStore' do
      agent_id = 'agent_test_123'
      Blackbox::EventBus.publish('agent.created', agent_id: agent_id, name: 'TestAgent')

      events = Wired::Events::EventStore.stream_for(agent_id)
      expect(events).not_to be_empty
      expect(events.last.event_type).to start_with('blackbox.agent')
    end

    it 'forwards workspace events to EventStore' do
      Blackbox::EventBus.publish('workspace.booting', box_name: 'test_box')

      events = Wired::Events::EventStore.stream_for('test_box')
      expect(events).not_to be_empty
      expect(events.last.event_type).to start_with('blackbox.workspace')
    end

    it 'forwards session events to EventStore' do
      session_id = 'session_abc123'
      Blackbox::EventBus.publish('session.created', session_id: session_id)

      events = Wired::Events::EventStore.stream_for(session_id)
      expect(events).not_to be_empty
      expect(events.last.event_type).to start_with('blackbox.session')
    end

    it 'forwards tool events to EventStore' do
      Blackbox::EventBus.publish('tool.registered', tool: 'read_file')

      events = Wired::Events::EventStore.stream_for('blackbox.system')
      expect(events).not_to be_empty
      expect(events.last.event_type).to start_with('blackbox.tool')
    end

    it 'does not forward when not installed' do
      described_class.uninstall!
      Blackbox::EventBus.publish('agent.created', agent_id: 'no_forward')

      events = Wired::Events::EventStore.stream_for('no_forward')
      expect(events.select { |e| e.event_type.start_with?('blackbox.') }).to be_empty
    end

    it 'uses blackbox.system as aggregate_id when no specific id is present' do
      Blackbox::EventBus.publish('llm.processing_started', message_count: 5)

      events = Wired::Events::EventStore.stream_for('blackbox.system')
      forwarded = events.select { |e| e.event_type.include?('llm.processing_started') }
      expect(forwarded).not_to be_empty
    end
  end
end
