require 'spec_helper'

RSpec.describe Blackbox::Session::Session do
	let(:workspace) do
		Blackbox::Workspace.new(
			root_path: Dir.tmpdir,
			permissions: { read: ['**/*'] },
			box_name: 'test-workspace'
		)
	end

	let(:session) do
		described_class.new(
			id: 'session-test-123',
			workspace: workspace,
			metadata: { agent_type: :explore }
		)
	end

	before(:each) { Blackbox::EventBus.clear_events! }

	describe '#initialize' do
		it 'sets up session with id, workspace, and metadata' do
			expect(session.id).to eq('session-test-123')
			expect(session.workspace).to eq(workspace)
			expect(session.metadata[:agent_type]).to eq(:explore)
		end

		it 'starts with empty messages' do
			expect(session.messages).to be_empty
		end

		it 'sets timestamps' do
			expect(session.created_at).to be_a(Time)
			expect(session.updated_at).to be_a(Time)
		end
	end

	describe '#add_message' do
		it 'adds a user message' do
			message = session.add_message(role: 'user', content: 'Hello!')

			expect(session.messages.size).to eq(1)
			expect(message.role).to eq('user')
			expect(message.content).to eq('Hello!')
		end

		it 'adds an assistant message' do
			message = session.add_message(role: 'assistant', content: 'Hi there!')

			expect(message.role).to eq('assistant')
			expect(message.content).to eq('Hi there!')
		end

		it 'publishes session.message_added event' do
			events = []
			Blackbox::EventBus.subscribe('session.*') { |e| events << e }

			session.add_message(role: 'user', content: 'Test')

			expect(events.size).to eq(1)
			expect(events.first.name).to eq('session.message_added')
			expect(events.first.data[:session_id]).to eq('session-test-123')
		end

		it 'generates unique message IDs' do
			msg1 = session.add_message(role: 'user', content: 'First')
			msg2 = session.add_message(role: 'assistant', content: 'Second')

			expect(msg1.id).not_to eq(msg2.id)
		end

		it 'updates the updated_at timestamp' do
			original = session.updated_at
			sleep(0.01)
			session.add_message(role: 'user', content: 'Update timestamp')

			expect(session.updated_at).to be > original
		end
	end

	describe '#stream_message' do
		it 'returns a PartStreamer' do
			streamer = session.stream_message(role: 'assistant')

			expect(streamer).to be_a(Blackbox::Session::PartStreamer)
		end

		it 'creates a streaming message' do
			session.stream_message(role: 'assistant')

			expect(session.messages.size).to eq(1)
			expect(session.messages.last.streaming).to be true
		end
	end

	describe '#messages_for_llm' do
		it 'returns messages in LLM format' do
			session.add_message(role: 'user', content: 'Hello')
			session.add_message(role: 'assistant', content: 'Hi')

			llm_messages = session.messages_for_llm

			expect(llm_messages).to eq([
				{ role: 'user', content: 'Hello' },
				{ role: 'assistant', content: 'Hi' }
			])
		end
	end

	describe '#complete!' do
		it 'marks session as completed' do
			session.complete!

			expect(session.metadata[:completed]).to be true
		end

		it 'publishes session.completed event' do
			events = []
			Blackbox::EventBus.subscribe('session.*') { |e| events << e }

			session.complete!

			completed_event = events.find { |e| e.name == 'session.completed' }
			expect(completed_event).not_to be_nil
		end
	end

	describe '#to_h' do
		it 'serializes session to hash' do
			session.add_message(role: 'user', content: 'Test')

			hash = session.to_h

			expect(hash[:id]).to eq('session-test-123')
			expect(hash[:workspace]).to eq('test-workspace')
			expect(hash[:message_count]).to eq(1)
			expect(hash[:messages]).to be_an(Array)
		end
	end

	describe '.create' do
		it 'creates a session with events' do
			events = []
			Blackbox::EventBus.subscribe('session.*') { |e| events << e }

			created = described_class.create(workspace: workspace)

			expect(created.id).to start_with('session_')
			expect(events.first.name).to eq('session.created')
		end
	end

	describe '#apply_event' do
		it 'applies message_added event' do
			event = {
				name: 'session.message_added',
				data: { message_id: 'msg-replay-1', role: 'user', content: 'Replayed' },
				timestamp: Time.now
			}

			session.apply_event(event)

			expect(session.messages.size).to eq(1)
			expect(session.messages.first.content).to eq('Replayed')
		end

		it 'applies metadata_updated event' do
			event = {
				name: 'session.metadata_updated',
				data: { metadata: { score: 95 } },
				timestamp: Time.now
			}

			session.apply_event(event)

			expect(session.metadata[:score]).to eq(95)
		end

		it 'applies completed event' do
			event = {
				name: 'session.completed',
				data: {},
				timestamp: Time.now
			}

			session.apply_event(event)

			expect(session.metadata[:completed]).to be true
		end

		it 'does not duplicate messages on replay' do
			event = {
				name: 'session.message_added',
				data: { message_id: 'msg-unique-1', role: 'user', content: 'Once' },
				timestamp: Time.now
			}

			session.apply_event(event)
			session.apply_event(event)

			expect(session.messages.size).to eq(1)
		end
	end
end
