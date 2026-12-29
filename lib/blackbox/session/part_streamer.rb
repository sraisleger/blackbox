# Part Streamer for streaming message content

module Blackbox
	module Session
		class PartStreamer
			attr_reader :message, :session

			def initialize(message, session, &block)
				@message = message
				@session = session
				@callback = block
			end

			# Add a content chunk
			def <<(content_chunk)
				part = @message.add_part(content_chunk)

				# Publish event
				EventBus.publish('session.message_part_added', {
					session_id: @session.id,
					message_id: @message.id,
					part_index: part.index,
					content: content_chunk,
					content_length: content_chunk.length
				})

				# Call callback if provided
				@callback.call(part) if @callback

				self
			end

			# Finalize the streaming message
			def finalize!
				@message.finalize!

				EventBus.publish('session.message_finalized', {
					session_id: @session.id,
					message_id: @message.id,
					total_parts: @message.parts.size,
					total_length: @message.length
				})

				@message
			end

			# Stream multiple chunks
			def stream(chunks)
				chunks.each { |chunk| self << chunk }
				finalize!
			end
		end
	end
end
