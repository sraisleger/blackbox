module Blackbox
	module Components
		module Capabilities
			module Managed

				def management
				  @management ||= heirarchy.above(self) if self.is_a? Heirarchy
				end

				def heirarchy 
				  Heirarchy.new 
				end
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
