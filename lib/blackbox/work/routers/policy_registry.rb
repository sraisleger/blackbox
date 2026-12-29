module Blackbox
	module Work
		module Routers
			class PolicyRegistry

				def initialize
				  @policies = {}
				end

				def register(type, &block)
				  @policies[type.to_sym] = block
				end

				def validate(type, **context)
				  policy = @policies[type.to_sym]
				  return true unless policy
				  policy.call(**context)
				end

				def has_policy?(type)
				  @policies.key?(type.to_sym)
				end
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
