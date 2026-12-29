module Blackbox
	module Wired
		module Clocks
			class PhaseClock < BaseClock
				
				def initialize(name: :phase, scale: :interaction)
					super
					@topic = "wired.events.interaction_phase_changed"
					@subscription = nil
				end
				
				def start!
					return if running?
					
					@running = true
					handler = lambda do |msg|
						next unless running?
						payload = if msg.respond_to?(:data)
							msg.data
						elsif msg.respond_to?(:payload)
							msg.payload
						else
							{}
						end
						
						publish_tick!(phase: payload[:phase], interaction_id: payload[:interaction_id])
					end
					
					subscribe_params = LocalBus.method(:subscribe).parameters
					keyword_api = subscribe_params.any? { |kind, _name| kind == :keyrest || kind == :key || kind == :keyreq }
					
					if keyword_api
						LocalBus.subscribe(@topic, callable: handler)
						@subscription = handler
					else
						@subscription = LocalBus.subscribe(@topic, &handler)
					end
					self
				end
				
				def stop!
					@running = false
					if @subscription
						if LocalBus.respond_to?(:unsubscribe)
							unsubscribe_params = LocalBus.method(:unsubscribe).parameters
							keyword_api = unsubscribe_params.any? do |kind, _name|
								kind == :keyrest || kind == :key || kind == :keyreq
							end
							
							begin
								if keyword_api
									LocalBus.unsubscribe(@topic, callable: @subscription)
								else
									LocalBus.unsubscribe(@subscription)
								end
							rescue ArgumentError
								LocalBus.unsubscribe(@subscription) rescue nil
							end
						elsif @subscription.respond_to?(:unsubscribe)
							@subscription.unsubscribe
						end
					end
					@subscription = nil
					self
				end
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
