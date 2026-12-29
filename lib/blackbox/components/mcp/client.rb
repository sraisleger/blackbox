module Blackbox
	module Components
		module Mcp
			class Client

				def initialize(config = {})
				  @config = config
				end

				private

				attr_reader :config
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
