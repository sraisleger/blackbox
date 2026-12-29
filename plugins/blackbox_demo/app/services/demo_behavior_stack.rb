# frozen_string_literal: true

module Behaviors
  # Demo behavior stack that exercises Wired's BehaviorStackIntegration
  # when Wired is active, and gracefully degrades when it's not.
  class DemoBehaviorStack
    def self.key
      "blackbox_demo"
    end

    def self.label
      "Blackbox Demo Behavior Stack"
    end

    def self.icon
      "fa-solid fa-layer-group"
    end

    def self.description
      "Exercises Wired behavior stack layers, clock integration, and dimensional state."
    end

    attr_reader :stack, :state, :tick_count

    def initialize
      @state = { creativity: 0.5, focus: 0.3, pressure: 0.2 }
      @tick_count = 0
      @stack = build_stack
    end

    # Build a Wired behavior stack with layers if Wired is fully loaded
    def build_stack
      return nil unless wired_has_layers?

      Blackbox::Wired::BehaviorStackIntegration.build_stack("demo", [
        :creativity,
        :focus,
        { type: :environmental, pressure: 0.4 }
      ])
    end

    # Apply the behavior stack to the current state
    def apply_stack!
      return @state unless @stack

      @state = Blackbox::Wired::BehaviorStackIntegration.apply(@stack, @state)
      Blackbox::EventBus.publish("demo.behavior_applied", { state: @state })
      @state
    end

    # Fire a Wired tick and record it
    def tick!
      @tick_count += 1
      Blackbox::EventBus.publish("demo.behavior_tick", { tick: @tick_count })
      @tick_count
    end

    # Create and register a Wired clock if available
    def setup_clock!(interval: 1.0)
      return nil unless wired_has_clocks?

      clock = Blackbox::Wired::ClockIntegration.create_clock(:system, interval: interval)
      Blackbox::Wired::ClockIntegration.register_clock(:demo, clock) if clock
      clock
    end

    # Subscribe to Wired tick events if TickBus is available
    def subscribe_to_ticks!
      return nil unless defined?(::Wired::TickBus)

      Blackbox::Wired::ClockIntegration.on_tick do |tick_context|
        @tick_count += 1
        Blackbox::EventBus.publish("demo.wired_tick", tick_context)
      end
    end

    # Full integration test: build stack, apply, tick, verify
    def run_integration_test!
      results = {}

      results[:wired_active] = wired_active?
      results[:wired_has_layers] = wired_has_layers?
      results[:wired_has_clocks] = wired_has_clocks?
      results[:wired_has_events] = defined?(::Wired::Events)
      results[:stack_built] = !@stack.nil?

      if @stack
        apply_stack!
        results[:state_after_apply] = @state
      end

      tick!
      results[:tick_count] = @tick_count

      if wired_has_layers?
        results[:layer_types] = Blackbox::Wired::BehaviorStackIntegration.layer_types.keys
      end

      if wired_has_clocks?
        results[:clock_types] = Blackbox::Wired::ClockIntegration.clock_types.keys
      end

      # Test EventStore if available
      if defined?(::Wired::Events::EventStore)
        results[:event_store] = "available"
      end

      Blackbox::EventBus.publish("demo.behavior_test_complete", results)
      results
    end

    private

    def wired_active?
      defined?(Blackbox::Wired) && Blackbox::Wired.active?
    end

    def wired_has_layers?
      wired_active? && defined?(::Wired::Layers)
    end

    def wired_has_clocks?
      wired_active? && defined?(::Wired::Clocks)
    end
  end
end
