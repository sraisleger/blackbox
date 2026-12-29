module Blackbox
	module Components
		module Endpoints
			class Transfer < Base

				attr_accessor :connected_router

				def initialize(options = {})
					super
					@options = options
				end

				def setup
					# Add standard transfer capabilities
					add_capability(:transfer_in)
					add_capability(:transfer_out)
				end

				# Transfer message into this router domain
				def transfer_in(message, from: nil, options: {})
					# Implementation depends on routing mechanism
					# Default passes the message as-is to the target
					target = options[:to]

					if target
						result = router.route(message, :transfer_in, target, options)

						if result.success?
							success(result.value)
						else
							failure(result.failure)
						end
					else
						# No specific target, use default handling
						success(message)
					end
				end

				# Transfer message out to another router domain
				def transfer_out(message, to:, options: {})
					# Check if we have a connected router
					return failure("No connected router") unless connected_router

					# Route through the connected router
					result = connected_router.route(message, :transfer_in, to, options)

					if result.success?
						success(result.value)
					else
						failure(result.failure)
					end
				end

				# Handle messages received at this endpoint
				def receive_message(message, from: nil, options: {})
					direction = options[:direction] || :in

					case direction.to_sym
					when :in
						transfer_in(message, from: from, options: options)
					when :out
						transfer_out(message, to: options[:to], options: options)
					else
						failure("Unknown transfer direction: #{direction}")
					end
				end

				private

				def router
					@options[:router]
				end
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
