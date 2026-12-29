module Blackbox
	module Components
		module Endpoints
			class Resource < Base

				def setup
					# Add standard resource capabilities
					add_capability(:invoke)
					add_capability(:query)
					add_capability(:list)
				end

				# Invoke a resource action
				def invoke(action, params = {}, options = {})
					handler = @options[:handler]

					# Check if handler can be called directly
					if handler.respond_to?(:call)
						result = handler.call(action, params, options)
						return success(result)
					end

					# Check if handler has specific method for action
					if handler.respond_to?(action)
						result = handler.send(action, params, options)
						return success(result)
					end

					failure("Handler cannot process action: #{action}")
				end

				# Query resource capabilities
				def query(query, options = {})
					handler = @options[:handler]

					if handler.respond_to?(:query)
						result = handler.query(query, options)
						return success(result)
					end

					failure("Resource does not support queries")
				end

				# List available actions or resources
				def list(options = {})
					handler = @options[:handler]

					if handler.respond_to?(:list)
						result = handler.list(options)
						return success(result)
					elsif handler.respond_to?(:capabilities)
						return success(handler.capabilities)
					elsif handler.respond_to?(:methods)
						# Filter to just public methods, excluding Object methods
						methods = handler.methods - Object.methods
						return success(methods)
					end

					failure("Resource does not support listing")
				end

				# Handle message receipt specifically for resources
				def receive_message(message, from: nil, options: {})
					action = message[:action] || :invoke
					params = message[:params] || {}

					case action.to_sym
					when :invoke
						invoke(message[:method], params, options.merge(message[:options] || {}))
					when :query
						query(message[:query], options.merge(message[:options] || {}))
					when :list
						list(options.merge(message[:options] || {}))
					else
						# Try to invoke the action directly
						invoke(action, params, options.merge(message[:options] || {}))
					end
				end
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
