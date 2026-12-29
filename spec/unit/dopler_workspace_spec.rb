require 'spec_helper'

RSpec.describe Blackbox::Workspace, '#wired integration' do
  after do
    Blackbox::Wired.deactivate!
    Blackbox::EventBus.clear_events!
  end

  describe 'bare workspace (wired: false)' do
    it 'does not create a wired workspace' do
      ws = described_class.new(root_path: '/tmp', box_name: 'bare_test')
      expect(ws.wired?).to be false
      expect(ws.wired_workspace).to be nil
    end

    it 'snapshot does not include wired key' do
      ws = described_class.new(root_path: '/tmp', box_name: 'bare_snap')
      expect(ws.snapshot).not_to have_key(:wired)
    end

    it 'wired_tick! is a no-op' do
      ws = described_class.new(root_path: '/tmp', box_name: 'bare_tick')
      expect { ws.wired_tick! }.not_to raise_error
    end

    it 'start_wired_clock! is a no-op' do
      ws = described_class.new(root_path: '/tmp', box_name: 'bare_clock')
      expect { ws.start_wired_clock! }.not_to raise_error
    end
  end

  describe 'wired-enhanced workspace (wired: true)' do
    it 'creates a wired workspace' do
      ws = described_class.new(root_path: '/tmp', box_name: 'wired_test', wired: true)
      expect(ws.wired?).to be true
      expect(ws.wired_workspace).to be_a(Wired::Workspace)
    end

    it 'activates Blackbox::Wired' do
      described_class.new(root_path: '/tmp', box_name: 'wired_activate', wired: true)
      expect(Blackbox::Wired.active?).to be true
    end

    it 'snapshot includes wired state' do
      ws = described_class.new(root_path: '/tmp', box_name: 'wired_snap', wired: true)
      snap = ws.snapshot
      expect(snap).to have_key(:wired)
      expect(snap[:wired][:active]).to be true
      expect(snap[:wired][:agent_count]).to eq(0)
      expect(snap[:wired][:clock_running]).to be false
    end

    it 'wired_tick! fires a tick on the wired workspace' do
      ws = described_class.new(root_path: '/tmp', box_name: 'wired_tick', wired: true)
      expect { ws.wired_tick! }.not_to raise_error
    end

    it 'boot! emits wired lifecycle events' do
      ws = described_class.new(root_path: '/tmp', box_name: 'wired_boot', wired: true)
      events = []
      Blackbox::EventBus.subscribe('workspace.wired_*') { |e| events << e.name }

      ws.boot!
      expect(events).to include('workspace.wired_booting')
      expect(events).to include('workspace.wired_active')
    end

    it 'stop! cleans up wired clock' do
      ws = described_class.new(root_path: '/tmp', box_name: 'wired_stop', wired: true)
      ws.boot!
      ws.stop!
      expect(ws.snapshot[:wired][:clock_running]).to be false
    end

    it 'register_wired_agent adds agent to wired workspace' do
      ws = described_class.new(root_path: '/tmp', box_name: 'wired_agent', wired: true)
      agent = Wired::Agent.new(id: 'test_agent_1', name: 'TestAgent')
      ws.register_wired_agent(agent)
      expect(ws.wired_workspace.registered_agents.map(&:id)).to include('test_agent_1')
    end

    it 'deregister_wired_agent removes agent from wired workspace' do
      ws = described_class.new(root_path: '/tmp', box_name: 'wired_dereg', wired: true)
      agent = Wired::Agent.new(id: 'test_agent_2', name: 'TestAgent')
      ws.register_wired_agent(agent)
      ws.deregister_wired_agent('test_agent_2')
      expect(ws.wired_workspace.registered_agents.map(&:id)).not_to include('test_agent_2')
    end
  end
end
