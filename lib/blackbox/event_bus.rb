require 'securerandom'
require 'leashed'  # EventBus ↔ Leashed::Audit bridge via Blackbox::LeashedBridge

module Blackbox
	class EventBus
		Event = Struct.new(:id, :name, :data, :timestamp, keyword_init: true)

		class << self
			def publish(event_name, payload = {})
				event = Event.new(
					id: SecureRandom.uuid,
					name: event_name,
					data: payload.merge(timestamp: Time.now),
					timestamp: Time.now
				)

				event_store << event
				notify_subscribers(event)
				forward_to_local_bus(event_name, payload)
				event
			end

			def subscribe(pattern, &block)
				sub = { pattern: pattern, callback: block }
				subscribers << sub
				sub
			end

			def unsubscribe(sub)
				subscribers.delete(sub)
			end

			def replay(aggregate_id: nil, &block)
				events = if aggregate_id
					event_store.select { |e| e.data[:session_id] == aggregate_id || e.data[:aggregate_id] == aggregate_id }
				else
					event_store
				end

				events.each { |e| block.call(e) }
			end

			def recent_events(count)
				event_store.last(count)
			end

			def clear_events!
				@event_store = []
				@subscribers = []
			end

			private

			def event_store
				@event_store ||= []
			end

			def subscribers
				@subscribers ||= []
			end

			def notify_subscribers(event)
				subscribers.each do |sub|
					if matches_pattern?(event.name, sub[:pattern])
						sub[:callback].call(event)
					end
				end
			end

			def forward_to_local_bus(topic, payload)
				return unless defined?(::LocalBus)

				::LocalBus.publish(topic.to_s, payload: payload)
			rescue => e
				warn "[Blackbox::EventBus] LocalBus forward error: #{e.message}" if ENV['BLACKBOX_DEBUG']
			end

			def matches_pattern?(event_name, pattern)
				return true if pattern == '*'

				regex = pattern
					.gsub('.', '\.')
					.gsub('**', '§§')
					.gsub('*', '[^.]*')
					.gsub('§§', '.*')
				event_name.match?(/^#{regex}$/)
			end
		end
	end
end

