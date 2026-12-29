require 'spec_helper'

RSpec.describe Blackbox::Session::Message do
	let(:message) do
		described_class.new(
			id: 'msg-test-1',
			session_id: 'session-1',
			role: 'user',
			content: 'Hello world'
		)
	end

	describe '#initialize' do
		it 'sets core attributes' do
			expect(message.id).to eq('msg-test-1')
			expect(message.session_id).to eq('session-1')
			expect(message.role).to eq('user')
			expect(message.content).to eq('Hello world')
		end

		it 'starts with empty parts' do
			expect(message.parts).to be_empty
		end

		it 'defaults streaming to false' do
			expect(message.streaming).to be false
		end

		it 'sets timestamp' do
			expect(message.created_at).to be_a(Time)
		end
	end

	describe '#add_part' do
		it 'adds a content part' do
			part = message.add_part('chunk ')

			expect(part).to be_a(Blackbox::Session::Part)
			expect(part.content).to eq('chunk ')
			expect(part.index).to eq(0)
		end

		it 'appends content to message' do
			message.add_part('Hello ')
			message.add_part('World')

			expect(message.content).to eq('Hello world' + 'Hello ' + 'World')
		end

		it 'tracks multiple parts' do
			message.add_part('a')
			message.add_part('b')
			message.add_part('c')

			expect(message.parts.size).to eq(3)
			expect(message.parts.map(&:index)).to eq([0, 1, 2])
		end
	end

	describe '#finalize!' do
		let(:streaming_msg) do
			described_class.new(
				id: 'msg-stream-1',
				session_id: 'session-1',
				role: 'assistant',
				content: '',
				streaming: true
			)
		end

		it 'marks streaming as false' do
			streaming_msg.add_part('Hello')
			streaming_msg.finalize!

			expect(streaming_msg.streaming).to be false
		end

		it 'sets finalized metadata' do
			streaming_msg.add_part('Part 1')
			streaming_msg.add_part('Part 2')
			streaming_msg.finalize!

			expect(streaming_msg.metadata[:finalized_at]).to be_a(Time)
			expect(streaming_msg.metadata[:part_count]).to eq(2)
		end
	end

	describe 'role predicates' do
		it '#user? returns true for user role' do
			msg = described_class.new(id: '1', session_id: '1', role: 'user')
			expect(msg.user?).to be true
			expect(msg.assistant?).to be false
		end

		it '#assistant? returns true for assistant role' do
			msg = described_class.new(id: '1', session_id: '1', role: 'assistant')
			expect(msg.assistant?).to be true
			expect(msg.user?).to be false
		end

		it '#system? returns true for system role' do
			msg = described_class.new(id: '1', session_id: '1', role: 'system')
			expect(msg.system?).to be true
		end

		it '#tool? returns true for tool role' do
			msg = described_class.new(id: '1', session_id: '1', role: 'tool')
			expect(msg.tool?).to be true
		end
	end

	describe '#length' do
		it 'returns content length' do
			expect(message.length).to eq(11)
		end
	end

	describe '#to_h' do
		it 'serializes to hash' do
			hash = message.to_h

			expect(hash[:id]).to eq('msg-test-1')
			expect(hash[:role]).to eq('user')
			expect(hash[:content]).to eq('Hello world')
			expect(hash[:streaming]).to be false
			expect(hash[:part_count]).to eq(0)
		end
	end
end
