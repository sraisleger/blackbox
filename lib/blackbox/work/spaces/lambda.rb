module Blackbox
	module Work
		module Spaces
			class Lambda < Base

				def initialize(name = :lambda, callable: nil, **options, &block)
					@callable = callable || block
					raise ArgumentError, "Lambda workspace requires a callable (proc, lambda, method, or block)" unless @callable
					raise ArgumentError, "Callable must respond to #call" unless @callable.respond_to?(:call)

					super(name, **options)
				end

				# Convenience class method for inline creation
				def self.wrap(name = :lambda, **options, &block)
					new(name, **options, &block)
				end

				private

				def execute(context)
					result = @callable.call(context)

					# If the callable returns a proper tuple, use it directly
					if result.is_a?(Array) && result.length == 3
						result
					# If it returns just a context, assume :ok
					elsif result.respond_to?(:[]) && result.respond_to?(:[]=)
						[:ok, {}, result]
					# If it returns something else, wrap it as a response
					else
						[:ok, { result: result }, context]
					end
				end
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
