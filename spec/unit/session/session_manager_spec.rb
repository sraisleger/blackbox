require 'spec_helper'

RSpec.describe Blackbox::Session::SessionManager do
	let(:workspace) do
		Blackbox::Workspace.new(
			root_path: Dir.tmpdir,
			permissions: { read: ['**/*'] },
			box_name: 'manager-test-ws'
		)
	end

	let(:manager) { described_class.new }

	before(:each) { Blackbox::EventBus.clear_events! }

	describe '#create_session' do
		it 'creates and stores a session' do
			session = manager.create_session(workspace: workspace)

			expect(session).to be_a(Blackbox::Session::Session)
			expect(session.id).to start_with('session_')
		end

		it 'can retrieve created session' do
			session = manager.create_session(workspace: workspace)

			found = manager.get_session(session.id)
			expect(found).to eq(session)
		end

		it 'passes metadata through' do
			session = manager.create_session(
				workspace: workspace,
				metadata: { purpose: 'testing' }
			)

			expect(session.metadata[:purpose]).to eq('testing')
		end
	end

	describe '#list_sessions' do
		it 'returns all sessions' do
			manager.create_session(workspace: workspace)
			manager.create_session(workspace: workspace)

			expect(manager.list_sessions.size).to eq(2)
		end
	end

	describe '#delete_session' do
		it 'removes a session' do
			session = manager.create_session(workspace: workspace)
			manager.delete_session(session.id)

			expect(manager.get_session(session.id)).to be_nil
		end

		it 'publishes session.deleted event' do
			events = []
			Blackbox::EventBus.subscribe('session.*') { |e| events << e }

			session = manager.create_session(workspace: workspace)
			manager.delete_session(session.id)

			deleted_event = events.find { |e| e.name == 'session.deleted' }
			expect(deleted_event).not_to be_nil
		end
	end

	describe '#stats' do
		it 'returns session statistics' do
			session1 = manager.create_session(workspace: workspace)
			session2 = manager.create_session(workspace: workspace)

			session1.add_message(role: 'user', content: 'Hello')
			session1.add_message(role: 'assistant', content: 'Hi')
			session2.add_message(role: 'user', content: 'Test')

			stats = manager.stats

			expect(stats[:total_sessions]).to eq(2)
			expect(stats[:active_sessions]).to eq(2)
			expect(stats[:completed_sessions]).to eq(0)
			expect(stats[:total_messages]).to eq(3)
		end

		it 'tracks completed sessions' do
			session = manager.create_session(workspace: workspace)
			session.complete!

			stats = manager.stats

			expect(stats[:completed_sessions]).to eq(1)
			expect(stats[:active_sessions]).to eq(0)
		end
	end
end
