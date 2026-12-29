module Blackbox
	module Components
		module Capabilities
			module Triggerable

				extend ActiveSupport::Concern

				def self.description
				  "a triggerable agent can set an event listener and react to events"
				end

				def config_listener_for(event)
				    # event listener setup code (listen gem)

				end

				def set(trigger)
				  # preset = 
				  # write the action to be taken when the event is triggered, api call, how to log, etc 

				end

				def on(event, &block)
				  handle_event(event)
				  block.call if block_given?
				end
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
