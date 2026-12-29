module Blackbox
	module Wired
		module Adapters
			module GuiseVentAdapter

				 GUISE_EVENTS = %w[
				   agent_created agent_activated agent_standby
				   agent_role_changed agent_behavior_added agent_behavior_removed
				 ].freeze

				 module_function

				 def install!(event_bus: nil)
				return if instance_variable_defined?(:@installed) && @installed

				bus = event_bus || Vent.event_bus

				GUISE_EVENTS.each do |event_name|

					bus.subscribe(event_name) do |event|
					  forward_to_event_store(event_name, event)
					end
				rescue ArgumentError
					next

				end

				@installed = true
				 end

				 def forward_to_event_store(event_name, event)
				payload = event.respond_to?(:payload) ? event.payload : event.to_h
				agent_id = payload[:agent_id] || payload["agent_id"] || "unknown"

				Blackbox::Wired::Events::EventStore.append(
				  agent_id.to_s,
				  event_type: "guise.#{event_name}",
				  payload:    payload.merge(source: "guise")
				)
				 rescue => e
				# Non-fatal — don't block Guise event propagation
				Rails.logger.warn("[Blackbox::Wired::GuiseVentAdapter] #{e.message}") if defined?(Rails)
				 end
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
