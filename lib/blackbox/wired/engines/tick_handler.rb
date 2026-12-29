module Blackbox
	module Wired
		module Engines
			module TickHandler

				 module_function

				 def subscribe!
				return if instance_variable_defined?(:@subscribed) && @subscribed

				Blackbox::Wired::TickBus.subscribe do |msg|
				  handle(msg.data)
				end
				@subscribed = true
				 end

				 def handle(tick_context)
				clock_source = tick_context[:clock_source]
				at           = tick_context[:at] || Time.current

				# 1. Recalculate collective environment effects per region
				CollectiveEnvironment.calculate!(clock_source: clock_source)

				# 2. Route each active agent's profile through their behavior stack
				ContextualBehaviorEngine.route_all!(clock_source: clock_source)

				# 3. Emit a tick event to the store so it's replayable
				Blackbox::Wired::Events::EventStore.append(
				  "wired.system",
				  event_type:   "tick_completed",
				  payload:      { clock_source: clock_source, at: at.iso8601 },
				  clock_source: clock_source
				)
				 rescue => e
				# Don't let tick errors crash the bus thread
				Rails.logger.error("[Blackbox::Wired::TickHandler] Error: #{e.message}") if defined?(Rails)
				 end
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
