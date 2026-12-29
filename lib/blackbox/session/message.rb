# Message class for session conversations

module Blackbox
	module Session
		class Message
			attr_reader :id, :session_id, :role, :content, :parts, :metadata, :created_at
			attr_accessor :streaming

			def initialize(id:, session_id:, role:, content: '', streaming: false, **metadata)
				@id = id
				@session_id = session_id
				@role = role
				@content = content
				@parts = []
				@streaming = streaming
				@metadata = metadata
				@created_at = Time.now
			end

			# Add a content part (for streaming)
			def add_part(content_chunk)
				part = Part.new(
					index: @parts.size,
					content: content_chunk,
					message_id: @id
				)

				@parts << part
				@content += content_chunk

				part
			end

			# Finalize streaming message
			def finalize!
				@streaming = false
				@metadata[:finalized_at] = Time.now
				@metadata[:part_count] = @parts.size
			end

			# Convert to hash
			def to_h
				{
					id: @id,
					session_id: @session_id,
					role: @role,
					content: @content,
					streaming: @streaming,
					part_count: @parts.size,
					metadata: @metadata,
					created_at: @created_at
				}
			end

			# Get content length
			def length
				@content.length
			end

			# Check if message is from user
			def user?
				@role == 'user'
			end

			# Check if message is from assistant
			def assistant?
				@role == 'assistant'
			end

			# Check if message is from system
			def system?
				@role == 'system'
			end

			# Check if message is a tool call result
			def tool?
				@role == 'tool'
			end
		end
	end
end
