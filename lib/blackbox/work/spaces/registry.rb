module Blackbox
	module Work
		module Spaces
			module Registry
				class MinimalRegistry

					def initialize
						@store = {}
					end

					def register(key, value)
						@store[key] = value
					end

					def resolve(key)
						raise KeyError, "Not registered: #{key}" unless @store.key?(key)

						@store[key]
					end

					def registered?(key)
						@store.key?(key)
					end

					def keys
						@store.keys
					end
				end
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
