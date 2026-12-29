# Blackbox Persistence Specs
# Date: 2026-02-13

require 'spec_helper'
require 'tmpdir'

if defined?(Blackbox::Persistence::Store)
RSpec.describe Blackbox::Persistence::Store do
	let(:db_path) { File.join(Dir.tmpdir, "blackbox_test_#{SecureRandom.hex(4)}.db") }
	let(:store) { described_class.new(path: db_path) }

	after do
		store.close
		File.delete(db_path) if File.exist?(db_path)
	end

	describe '#initialize' do
		it 'creates the database file' do
			# SQLite creates the file when tables are created
			store.stats # force a query
			expect(File.exist?(db_path)).to be true
		end

		it 'creates all required tables' do
			tables = store.db.tables
			expect(tables).to include(:workspaces, :agents, :events, :sessions)
		end
	end

	describe '#stats' do
		it 'returns counts for all tables' do
			stats = store.stats
			expect(stats).to include(:workspaces, :agents, :events, :sessions, :database_size, :path)
			expect(stats[:workspaces]).to eq(0)
			expect(stats[:agents]).to eq(0)
			expect(stats[:events]).to eq(0)
			expect(stats[:sessions]).to eq(0)
		end
	end

	context 'workspace operations' do
		let(:workspace) do
			Blackbox::Workspace.new(
				root_path: '/tmp/test_ws',
				box_name: 'test_workspace',
				permissions: { read: ['**/*.rb'] },
				resource_limits: { max_files: 100 }
			)
		end

		describe '#save_workspace' do
			it 'persists workspace to database' do
				store.save_workspace(workspace)
				expect(store.stats[:workspaces]).to eq(1)
			end

			it 'updates existing workspace on second save' do
				store.save_workspace(workspace)
				store.save_workspace(workspace)
				expect(store.stats[:workspaces]).to eq(1)
			end
		end

		describe '#load_workspace' do
			it 'reconstructs a workspace from database' do
				store.save_workspace(workspace)
				loaded = store.load_workspace('test_workspace')

				expect(loaded).to be_a(Blackbox::Workspace)
				expect(loaded.box_name).to eq('test_workspace')
				expect(loaded.root_path).to eq('/tmp/test_ws')
			end

			it 'returns nil for non-existent workspace' do
				expect(store.load_workspace('nothing')).to be_nil
			end
		end

		describe '#list_workspaces' do
			it 'returns all stored workspaces' do
				store.save_workspace(workspace)

				ws2 = Blackbox::Workspace.new(root_path: '/tmp/ws2', box_name: 'second')
				store.save_workspace(ws2)

				list = store.list_workspaces
				expect(list.size).to eq(2)
				expect(list.map { |w| w[:name] }).to contain_exactly('test_workspace', 'second')
			end
		end

		describe '#delete_workspace' do
			it 'removes workspace and its agents' do
				store.save_workspace(workspace)

				agent = Blackbox::Agent::Base.new(name: 'TestAgent', role: :tester)
				store.save_agent(agent, workspace_name: 'test_workspace')

				expect(store.stats[:agents]).to eq(1)

				store.delete_workspace('test_workspace')

				expect(store.stats[:workspaces]).to eq(0)
				expect(store.stats[:agents]).to eq(0)
			end
		end
	end

	context 'agent operations' do
		let(:agent) do
			Blackbox::Agent::Base.new(
				name: 'Coder',
				role: :developer,
				model: 'anthropic/claude-haiku-4.5',
				instructions: ['Write clean Ruby code']
			)
		end

		describe '#save_agent' do
			it 'persists agent to database' do
				store.save_agent(agent, workspace_name: 'dev')
				expect(store.stats[:agents]).to eq(1)
			end

			it 'updates existing agent on second save' do
				store.save_agent(agent, workspace_name: 'dev')
				store.save_agent(agent, workspace_name: 'dev')
				expect(store.stats[:agents]).to eq(1)
			end
		end

		describe '#load_agents' do
			it 'returns agent data for a workspace' do
				store.save_agent(agent, workspace_name: 'dev')

				loaded = store.load_agents('dev')
				expect(loaded.size).to eq(1)
				expect(loaded.first[:name]).to eq('Coder')
				expect(loaded.first[:role]).to eq(:developer)
				expect(loaded.first[:model]).to eq('anthropic/claude-haiku-4.5')
				# Instructions are wrapped as {content:, type:} by Agent::Base
				expect(loaded.first[:instructions].first).to include('content' => 'Write clean Ruby code')
			end

			it 'only returns agents for the given workspace' do
				store.save_agent(agent, workspace_name: 'dev')

				other = Blackbox::Agent::Base.new(name: 'Writer', role: :writer)
				store.save_agent(other, workspace_name: 'docs')

				expect(store.load_agents('dev').size).to eq(1)
				expect(store.load_agents('docs').size).to eq(1)
			end
		end

		describe '#delete_agent' do
			it 'removes a specific agent' do
				store.save_agent(agent, workspace_name: 'dev')
				store.delete_agent(agent.id)
				expect(store.stats[:agents]).to eq(0)
			end
		end
	end

	context 'event operations' do
		describe '#save_event' do
			it 'persists event data' do
				event = { name: 'agent.created', data: { agent_id: 'abc', name: 'Test' } }
				store.save_event(event)
				expect(store.stats[:events]).to eq(1)
			end
		end

		describe '#recent_events' do
			it 'returns events in reverse chronological order' do
				3.times do |i|
					store.save_event({ name: "event.#{i}", data: { i: i } })
				end

				events = store.recent_events(10)
				expect(events.size).to eq(3)
				expect(events.first[:name]).to eq('event.2')
			end

			it 'respects the limit parameter' do
				5.times { |i| store.save_event({ name: "event.#{i}", data: {} }) }
				expect(store.recent_events(2).size).to eq(2)
			end

			it 'filters by workspace_name' do
				store.save_event({ name: 'ws.event', data: { box_name: 'alpha' } })
				store.save_event({ name: 'ws.event', data: { box_name: 'beta' } })

				alpha = store.recent_events(10, workspace_name: 'alpha')
				expect(alpha.size).to eq(1)
			end
		end

		describe '#event_count' do
			it 'counts events' do
				3.times { |i| store.save_event({ name: "e.#{i}", data: {} }) }
				expect(store.event_count).to eq(3)
			end
		end

		describe '#prune_events!' do
			it 'removes old events beyond keep limit' do
				10.times { |i| store.save_event({ name: "e.#{i}", data: {} }) }

				deleted = store.prune_events!(keep: 3)
				expect(deleted).to eq(7)
				expect(store.event_count).to eq(3)
			end

			it 'returns 0 when below keep limit' do
				2.times { |i| store.save_event({ name: "e.#{i}", data: {} }) }
				expect(store.prune_events!(keep: 5)).to eq(0)
			end
		end
	end

	context 'session operations' do
		describe '#save_session' do
			it 'persists session reference' do
				store.save_session('sess_123', workspace_name: 'dev', agent_id: 'agent_abc')
				expect(store.stats[:sessions]).to eq(1)
			end
		end

		describe '#load_sessions' do
			it 'returns sessions for a workspace' do
				store.save_session('sess_1', workspace_name: 'dev')
				store.save_session('sess_2', workspace_name: 'dev')
				store.save_session('sess_3', workspace_name: 'other')

				sessions = store.load_sessions(workspace_name: 'dev')
				expect(sessions.size).to eq(2)
			end
		end
	end
end
else
	RSpec.describe 'Blackbox::Persistence::Store' do
		it 'is pending reimplementation' do
			skip 'Persistence::Store was removed during the namespace reorganization; persistence is AR-backed now'
		end
	end
end
