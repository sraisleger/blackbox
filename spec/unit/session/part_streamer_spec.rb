require 'spec_helper'

RSpec.describe Blackbox::Session::PartStreamer do
	let(:workspace) do
		Blackbox::Workspace.new(
			root_path: Dir.tmpdir,
			permissions: { read: ['**/*'] },
			box_name: 'test-ws'
		)
	end

	let(:session) do
		Blackbox::Session::Session.new(
			id: 'session-streamer-test',
			workspace: workspace
		)
	end

	let(:message) do
		Blackbox::Session::Message.new(
			id: 'msg-stream-1',
			session_id: session.id,
			role: 'assistant',
			content: '',
			streaming: true
		)
	end

	before(:each) { Blackbox::EventBus.clear_events! }

	describe '#<<' do
		it 'adds content chunks to the message' do
			streamer = described_class.new(message, session)

			streamer << 'Hello '
			streamer << 'World'

			expect(message.content).to eq('Hello World')
		end

		it 'publishes part_added events' do
			events = []
			Blackbox::EventBus.subscribe('session.*') { |e| events << e }

			streamer = described_class.new(message, session)
			streamer << 'chunk1'
			streamer << 'chunk2'

			part_events = events.select { |e| e.name == 'session.message_part_added' }
			expect(part_events.size).to eq(2)
		end

		it 'calls the callback with each part' do
			received_parts = []
			streamer = described_class.new(message, session) do |part|
				received_parts << part
			end

			streamer << 'a'
			streamer << 'b'

			expect(received_parts.size).to eq(2)
			expect(received_parts.first).to be_a(Blackbox::Session::Part)
		end

		it 'returns self for chaining' do
			streamer = described_class.new(message, session)
			result = streamer << 'test'

			expect(result).to eq(streamer)
		end
	end

	describe '#finalize!' do
		it 'finalizes the message' do
			streamer = described_class.new(message, session)
			streamer << 'content'

			result = streamer.finalize!

			expect(result).to eq(message)
			expect(message.streaming).to be false
		end

		it 'publishes message_finalized event' do
			events = []
			Blackbox::EventBus.subscribe('session.*') { |e| events << e }

			streamer = described_class.new(message, session)
			streamer << 'content'
			streamer.finalize!

			finalized = events.find { |e| e.name == 'session.message_finalized' }
			expect(finalized).not_to be_nil
			expect(finalized.data[:total_parts]).to eq(1)
		end
	end

	describe '#stream' do
		it 'streams multiple chunks and finalizes' do
			streamer = described_class.new(message, session)
			result = streamer.stream(['Hello ', 'beautiful ', 'world!'])

			expect(result).to eq(message)
			expect(message.content).to eq('Hello beautiful world!')
			expect(message.streaming).to be false
			expect(message.parts.size).to eq(3)
		end
	end
end
