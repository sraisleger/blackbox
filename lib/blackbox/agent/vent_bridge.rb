# Blackbox VentBridge
# Date: 2026-02-12
#
# Bridges Blackbox::EventBus ↔ Vent::EventBus
# Forwards matching events from BB's in-process bus to Vent for
# persistence, async handlers, and aggregate rebuilding.
#
# Usage:
#   bridge = Blackbox::Agent::VentBridge.new(
#     forward_patterns: ['agent.*', 'workspace.*']
#   )
#   bridge.activate!
#
# When Vent is not loaded, this module exists as a no-op placeholder.

module Blackbox
	module Agent
		class VentBridge
			attr_reader :forwarded_count, :patterns

			def initialize(forward_patterns: ['*'], namespace: 'blackbox')
				@patterns = forward_patterns
				@namespace = namespace
				@forwarded_count = 0
				@active = false
				@vent_available = check_vent_available
			end

			# Start forwarding events
			def activate!
				return false unless @vent_available

				@patterns.each do |pattern|
					Blackbox::EventBus.subscribe(pattern) do |event|
						forward_to_vent(event) if @active
					end
				end

				@active = true

				Blackbox::EventBus.publish('vent_bridge.activated', {
					patterns: @patterns,
					namespace: @namespace
				})

				true
			end

			# Stop forwarding events
			def deactivate!
				@active = false
				true
			end

			def active? = @active
			def vent_available? = @vent_available

			# Stats
			def stats
				{
					active: @active,
					vent_available: @vent_available,
					forwarded_count: @forwarded_count,
					patterns: @patterns,
					namespace: @namespace
				}
			end

			private

			def check_vent_available
				defined?(::Vent) && defined?(::Vent::EventBus)
			end

			def forward_to_vent(event)
				topic = "#{@namespace}.#{event.name}"
				payload = event.data.merge(
					source: :blackbox,
					original_event_id: event.id,
					bridged_at: Time.now
				)

				::Vent::EventBus.publish(topic, payload: payload)
				@forwarded_count += 1
			rescue => e
				# Bridge failures should never crash the system
				$stderr.puts "[VentBridge] Forward error: #{e.message}" if ENV['BLACKBOX_DEBUG']
			end
		end
	end
end
