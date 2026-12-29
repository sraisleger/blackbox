module Blackbox
	module Wired
		module Agents
			class SimulationAgent < Blackbox::Wired::Agent

				def initialize(id: nil, name: nil, workspace: nil, profile: nil)
					super
				end

				# Simulation agents can switch roles rapidly without permanent behavioral changes
				def simulate_role(role_module)
					acting_as(role_module) do
						yield if block_given?
					end
				end

				def participates_in_reality?
					false
				end
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
