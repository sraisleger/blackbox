# Part class for streaming message chunks

module Blackbox
	module Session
		class Part
			attr_reader :index, :content, :message_id, :created_at

			def initialize(index:, content:, message_id:)
				@index = index
				@content = content
				@message_id = message_id
				@created_at = Time.now
			end

			# Convert to hash
			def to_h
				{
					index: @index,
					content: @content,
					message_id: @message_id,
					created_at: @created_at
				}
			end

			# Get content length
			def length
				@content.length
			end
		end
	end
end
