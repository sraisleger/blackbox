module Blackbox
	module Wired
		module Mixins
			module InteractionAware
				module ClassMethods

					def interaction_modifiers
						@interaction_modifiers ||= {}
					end

					def modifies_in_interaction(interaction_type, &block)
						interaction_modifiers[interaction_type] = block
					end
				end
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
