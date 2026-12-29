module Blackbox
	module Components
		module Capabilities
			module Agentic

				include Blackbox::Components::Providers::AgenticProvider 
				include Blackbox::Work::Interfaces::AgenticInterface # Agentic interface connects with toolsets and client gateways, rather than Blackbox::Components::Client like an assistant would
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
