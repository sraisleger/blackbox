module Blackbox
	module Wired
		module Layers
			class BaseLayer

				attr_reader :priority, :enabled

				def initialize(priority: 0, enabled: true, **_opts)
					@priority = priority
					@enabled  = enabled
				end

				# Transform state hash and return the modified hash.
				# Must be overridden by subclasses.
				def call(state)
					enabled ? transform(state) : state
				end

				def enabled? = @enabled

				# Activate/deactivate this layer without removing it from the stack.
				def enable!  = (@enabled = true)
				def disable! = (@enabled = false)

				# Optional label for debugging.
				def label = self.class.name

				protected

				# Subclasses implement this, not call directly.
				def transform(state)
					state
				end
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
