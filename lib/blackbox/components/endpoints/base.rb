module Blackbox
	module Components
		module Endpoints
			class Base

				# include Infusible
				# include Ops::Result

				attr_reader :capabilities

				def initialize(options = {})
					@options = options
					@capabilities = []
					setup
				end

				def setup
					# Initialize endpoint specific configuration
					# Subclasses should override this for custom setup
				end

				# Check if endpoint has a specific capability
				def can?(capability)
					capabilities.include?(capability.to_sym)
				end

				# Add a capability to this endpoint
				def add_capability(name, implementation = true)
					capabilities << name.to_sym unless capabilities.include?(name.to_sym)

					# If implementation is a block or proc, define a method
					if implementation.is_a?(Proc)
						define_singleton_method(name.to_sym, implementation)
					end

					self
				end

				# Receive a message at this endpoint
				def receive_message(message, from: nil, options: {})
					# Basic implementation just returns the message
					# Override in subclasses with specific message handling
					success(message)
				end

				# Send a message from this endpoint
				def send_message(message, to:, options: {})
					return failure("Router not defined") unless router

					router.route(message, self, to, options)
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
