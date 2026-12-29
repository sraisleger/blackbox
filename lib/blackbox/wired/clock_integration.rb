module Blackbox
	module Wired
		module ClockIntegration

			class << self
			  # Lazily resolved map of clock type symbols to Wired classes.
			  def clock_types
			    @clock_types ||= {
			      system:     Blackbox::Wired::Clocks::SystemClock,
			      phase:      Blackbox::Wired::Clocks::PhaseClock,
			      threshold:  Blackbox::Wired::Clocks::ThresholdClock,
			      composite:  Blackbox::Wired::Clocks::CompositeClock
			    }
			  end

			  # Create a clock instance of the given type.
			  #
			  # @param type [Symbol] clock type (:system, :phase, :threshold, :composite)
			  # @param options [Hash] clock-specific options
			  # @return [Blackbox::Wired::Clocks::BaseClock, nil]
			  def create_clock(type, **options)
			    klass = clock_types[type]
			    return nil unless klass

			    klass.new(**options)
			  end

			  # Register a clock in the global ClockRegistry.
			  #
			  # @param name [Symbol] registry name
			  # @param clock [Blackbox::Wired::Clocks::BaseClock] the clock to register
			  def register_clock(name, clock)
			    Blackbox::Wired::Clocks::ClockRegistry.register(name, clock)
			  end

			  # Resolve a clock from the registry by name.
			  #
			  # @param name [Symbol] clock name
			  # @return [Blackbox::Wired::Clocks::BaseClock, nil]
			  def resolve_clock(name)
			    Blackbox::Wired::Clocks::ClockRegistry.resolve(name)
			  end

			  # Check if a clock is registered.
			  #
			  # @param name [Symbol] clock name
			  # @return [Boolean]
			  def clock_registered?(name)
			    Blackbox::Wired::Clocks::ClockRegistry.registered?(name)
			  end

			  # Start all registered clocks.
			  def start_all!
			    Blackbox::Wired::Clocks::ClockRegistry.start_all!
			  end

			  # Stop all registered clocks.
			  def stop_all!
			    Blackbox::Wired::Clocks::ClockRegistry.stop_all!
			  end

			  # Ensure default clocks are registered (SystemClock).
			  def ensure_defaults!
			    Blackbox::Wired::Clocks::ClockRegistry.ensure_defaults!
			  end

			  # Subscribe to TickBus events.
			  #
			  # @yield [tick_context] block called on each tick
			  # @yieldparam tick_context [Hash] the tick context (clock, clock_source, scale, at, ...)
			  # @return [Proc] the subscription block
			  def on_tick(&block)
			    Blackbox::Wired::TickBus.subscribe(&block)
			    block
			  end

			  # Subscribe to ticks from a specific clock only.
			  #
			  # @param clock_name [Symbol] the clock name to filter on
			  # @yield [tick_context] block called on matching ticks
			  def on_tick_for(clock_name, &block)
			    Blackbox::Wired::TickBus.subscribe_for(clock_name, &block)
			    block
			  end

			  # Subscribe to ticks at a specific scale.
			  #
			  # @param scale [Symbol] the scale to filter on (:realtime, :interaction, :reactive)
			  # @yield [tick_context] block called on matching ticks
			  def on_tick_scale(scale, &block)
			    Blackbox::Wired::TickBus.subscribe_scale(scale, &block)
			    block
			  end

			  # Subscribe the TickHandler to TickBus, enabling the full
			  # per-tick pipeline (CollectiveEnvironment → BehaviorEngine → EventStore).
			  def enable_tick_handler!
			    Blackbox::Wired::Engines::TickHandler.subscribe!
			  end

			  # Manually fire a single tick on a clock (useful for tests).
			  #
			  # @param clock [Blackbox::Wired::Clocks::BaseClock] the clock to tick
			  # @param extra_context [Hash] additional tick context
			  def tick!(clock, **extra_context)
			    if clock.respond_to?(:tick!)
			      clock.tick!
			    elsif clock.respond_to?(:publish_tick!)
			      clock.send(:publish_tick!, extra_context)
			    end
			  end

			  # All registered clocks.
			  # @return [Array<Blackbox::Wired::Clocks::BaseClock>]
			  def all_clocks
			    Blackbox::Wired::Clocks::ClockRegistry.all_clocks
			  end
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
