module Blackbox
	module Components
		module Endpoints
			class Actor < Base

				def setup
					# Add standard agent capabilities
					add_capability(:message)
					add_capability(:query)
					add_capability(:instruct)
				end

				# Handle message receipt specifically for actors
				def receive_message(message, from: nil, options: {})
					handler = @options[:handler]

					# If the handler responds to receive_message, use that
					if handler.respond_to?(:receive_message)
						result = handler.receive_message(message, from: from, options: options)
						return success(result)
					end

					# Otherwise, just return success with the message
					success(message)
				end
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
