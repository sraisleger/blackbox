require 'spec_helper'

RSpec.describe Blackbox::EventBus do
	before(:each) do
		Blackbox::EventBus.clear_events!
	end

	describe '.publish' do
		it 'publishes an event with data' do
			event = Blackbox::EventBus.publish('test.event', { key: 'value' })
			
			expect(event).not_to be_nil
			expect(event.name).to eq('test.event')
			expect(event.data[:key]).to eq('value')
			expect(event.data[:timestamp]).to be_a(Time)
		end

		it 'stores events in the event store' do
			Blackbox::EventBus.publish('test.one', {})
			Blackbox::EventBus.publish('test.two', {})
			
			events = Blackbox::EventBus.recent_events(10)
			expect(events.size).to eq(2)
		end
	end

	describe '.subscribe' do
		it 'receives events matching the pattern' do
			received = []
			
			Blackbox::EventBus.subscribe('test.*') do |event|
				received << event
			end
			
			Blackbox::EventBus.publish('test.one', {})
			Blackbox::EventBus.publish('test.two', {})
			Blackbox::EventBus.publish('other.event', {})
			
			expect(received.size).to eq(2)
			expect(received.map(&:name)).to contain_exactly('test.one', 'test.two')
		end

		it 'supports wildcard patterns' do
			received = []
			
			Blackbox::EventBus.subscribe('*.*') do |event|
				received << event
			end
			
			Blackbox::EventBus.publish('a.b', {})
			Blackbox::EventBus.publish('c.d', {})
			
			expect(received.size).to eq(2)
		end
	end

	describe '.replay' do
		it 'replays all events' do
			Blackbox::EventBus.publish('event.one', {})
			Blackbox::EventBus.publish('event.two', {})
			
			replayed = []
			Blackbox::EventBus.replay do |event|
				replayed << event
			end
			
			expect(replayed.size).to eq(2)
		end

		it 'replays events for a specific aggregate' do
			session_id = 'session-123'
			
			Blackbox::EventBus.publish('session.created', { session_id: session_id })
			Blackbox::EventBus.publish('session.updated', { session_id: session_id })
			Blackbox::EventBus.publish('session.created', { session_id: 'other-session' })
			
			replayed = []
			Blackbox::EventBus.replay(aggregate_id: session_id) do |event|
				replayed << event
			end
			
			expect(replayed.size).to eq(2)
			expect(replayed.all? { |e| e.data[:session_id] == session_id }).to be true
		end
	end

	describe '.recent_events' do
		it 'returns the most recent events' do
			10.times { |i| Blackbox::EventBus.publish("event.#{i}", {}) }
			
			recent = Blackbox::EventBus.recent_events(5)
			expect(recent.size).to eq(5)
		end
	end
end
