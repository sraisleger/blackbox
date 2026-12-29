# Session Manager - Manages multiple sessions and provides lookup

module Blackbox
	module Session
		class SessionManager
			def initialize
				@sessions = {}
				@event_store = {}
			end

			# Create a new session
			def create_session(workspace:, metadata: {})
				session = Session.create(workspace: workspace, metadata: metadata)
				@sessions[session.id] = session

				# Subscribe to session events for this session
				subscribe_to_session_events(session.id)

				session
			end

			# Get a session by ID
			def get_session(session_id)
				@sessions[session_id]
			end

			# List all sessions
			def list_sessions
				@sessions.values
			end

			# Rebuild session from events
			def rebuild_session(session_id)
				events = @event_store[session_id] || []
				return nil if events.empty?

				session = Session.from_events(events)
				@sessions[session_id] = session if session

				session
			end

			# Delete a session
			def delete_session(session_id)
				session = @sessions.delete(session_id)
				@event_store.delete(session_id)

				EventBus.publish('session.deleted', {
					session_id: session_id
				})

				session
			end

			# Get session statistics
			def stats
				{
					total_sessions: @sessions.size,
					active_sessions: @sessions.values.count { |s| !s.metadata[:completed] },
					completed_sessions: @sessions.values.count { |s| s.metadata[:completed] },
					total_messages: @sessions.values.sum { |s| s.messages.size }
				}
			end

			private

			def subscribe_to_session_events(session_id)
				# Store all events for this session
				EventBus.subscribe('session.*') do |message|
					data = message.respond_to?(:data) ? message.data : message

					if data[:session_id] == session_id || data[:aggregate_id] == session_id
						@event_store[session_id] ||= []
						@event_store[session_id] << {
							name: data[:name] || 'unknown',
							data: data,
							timestamp: data[:timestamp] || Time.now
						}
					end
				end
			end
		end
	end
end
