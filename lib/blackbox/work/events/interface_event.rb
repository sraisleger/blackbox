module Blackbox
	module Work
		module Events
			class InterfaceEvent


				attr_reader :interface, :type, :agent, :payload, :timestamp

				def initialize(interface:, type:, agent:, payload:)
				  @interface = interface
				  @type = type
				  @agent = agent
				  @payload = payload
				  @timestamp = Time.now
				end
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
