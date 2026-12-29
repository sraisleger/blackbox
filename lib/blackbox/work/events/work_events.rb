module Blackbox
	module Work
		module Events
			class MessageSent

				attr_reader :from, :to, :message, :metadata

				def initialize(from:, to:, message:, **metadata)
				  @from = from
				  @to = to
				  @message = message
				  @metadata = metadata
				end

				def to_h
				  { type: :message_sent, from: from, to: to, message: message, metadata: metadata }
				end
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
