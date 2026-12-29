# Event-Sourced Session Management
# Sessions track conversation state through events

module Blackbox
	module Session
		class Session
			attr_reader :id, :workspace, :messages, :metadata, :created_at, :updated_at

			def initialize(id:, workspace:, metadata: {})
				@id = id
				@workspace = workspace
				@messages = []
				@metadata = metadata
				@created_at = Time.now
				@updated_at = Time.now
				@event_sequence = 0
			end

			# Add a message to the session
			def add_message(role:, content:, **attrs)
				message = Message.new(
					id: generate_message_id,
					session_id: @id,
					role: role,
					content: content,
					**attrs
				)

				@messages << message
				@updated_at = Time.now

				# Publish event
				publish_event('session.message_added', {
					session_id: @id,
					message_id: message.id,
					role: role,
					content_length: content.length
				})

				message
			end

			# Stream a message part-by-part (for LLM streaming)
			def stream_message(role:, &block)
				message = Message.new(
					id: generate_message_id,
					session_id: @id,
					role: role,
					content: '',
					streaming: true
				)

				@messages << message

				# Return a part streamer
				PartStreamer.new(message, self, &block)
			end

			# Get session state as hash
			def to_h
				{
					id: @id,
					workspace: @workspace.box_name,
					messages: @messages.map(&:to_h),
					metadata: @metadata,
					created_at: @created_at,
					updated_at: @updated_at,
					message_count: @messages.size
				}
			end

			# Rebuild session from events
			def self.from_events(events)
				return nil if events.empty?

				# Find session.created event
				created_event = events.find { |e| e[:name] == 'session.created' }
				return nil unless created_event

				session = new(
					id: created_event[:data][:session_id],
					workspace: created_event[:data][:workspace],
					metadata: created_event[:data][:metadata] || {}
				)

				# Replay all events
				events.each do |event|
					session.apply_event(event)
				end

				session
			end

			# Apply an event to rebuild state
			def apply_event(event)
				case event[:name]
				when 'session.message_added'
					# Reconstruct message from event
					data = event[:data]
					message = Message.new(
						id: data[:message_id],
						session_id: @id,
						role: data[:role],
						content: data[:content] || ''
					)
					@messages << message unless @messages.any? { |m| m.id == message.id }

				when 'session.message_part_added'
					# Add part to streaming message
					data = event[:data]
					message = @messages.find { |m| m.id == data[:message_id] }
					if message
						message.add_part(data[:content])
					end

				when 'session.metadata_updated'
					@metadata.merge!(event[:data][:metadata])

				when 'session.completed'
					@metadata[:completed] = true
					@metadata[:completed_at] = event[:timestamp]
				end

				@updated_at = event[:timestamp] if event[:timestamp]
			end

			# Mark session as complete
			def complete!
				publish_event('session.completed', {
					session_id: @id,
					message_count: @messages.size,
					duration: Time.now - @created_at
				})

				@metadata[:completed] = true
			end

			# Get messages formatted for LLM
			def messages_for_llm
				@messages.map do |msg|
					{
						role: msg.role,
						content: msg.content
					}
				end
			end

			private

			def generate_message_id
				"msg_#{@id}_#{@messages.size + 1}_#{SecureRandom.hex(4)}"
			end

			def publish_event(name, data)
				@event_sequence += 1

				EventBus.publish(name, data.merge(
					aggregate_id: @id,
					sequence: @event_sequence
				))
			end

			# Class method to create and publish creation event
			def self.create(workspace:, metadata: {})
				id = "session_#{SecureRandom.hex(8)}"

				EventBus.publish('session.created', {
					session_id: id,
					workspace: workspace.box_name,
					metadata: metadata,
					aggregate_id: id,
					sequence: 0
				})

				new(id: id, workspace: workspace, metadata: metadata)
			end
		end
	end
end
