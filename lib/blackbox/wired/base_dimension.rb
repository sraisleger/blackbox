module Blackbox
	module Wired
		class BaseDimension

			attr_reader :profile, :config, :state_cache

			def initialize(profile, config = {})
				@profile     = profile
				@config      = config
				@state_cache = {}
				subscribe_to_tick
			end

			# Returns the current computed state for this dimension. Must be overridden by subclasses.
			def current_state
				raise NotImplementedError, "#{self.class}#current_state"
			end

			# Called by InteractionLifecycle at each phase transition.
			# phase: Symbol (e.g. :setup, :production, :evaluation) interaction_type: Symbol or Class
			def handle_interaction_phase(phase, interaction_type = nil)
				# Default: no-op. Subclasses override to react to lifecycle phases.
			end

			# Optionally subscribe to TickBus — called from initialize.
			# Calculatable subclasses override this to trigger recalculation.
			def subscribe_to_tick
				# Default: no subscription. CalculatableDimension hooks in here.
			end

			# Emit a dimension state changed event and invalidate cache.
			def emit_state_change!(previous:, current:, clock_source: nil)
				LocalBus.publish("wired.events.dimension_state_changed", **{
					agent_id:       profile.object.respond_to?(:id) ? profile.object.id : profile.object.object_id.to_s,
					dimension:      self.class.name,
					previous_state: previous,
					new_state:      current,
					clock_source:   clock_source
				})
			end

			protected

			def dimension(name)
				profile.dimension(name)
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
