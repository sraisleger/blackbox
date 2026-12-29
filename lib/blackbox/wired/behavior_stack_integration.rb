module Blackbox
	module Wired
		module BehaviorStackIntegration

			class << self
			  # Lazily resolved map of layer type symbols to Wired classes.
			  def layer_types
			    @layer_types ||= {
			      interaction_context: Blackbox::Wired::Layers::InteractionContextLayer,
			      role_overlay:        Blackbox::Wired::Layers::RoleOverlayLayer,
			      environmental:       Blackbox::Wired::Layers::EnvironmentalPressureLayer,
			      adaptive:            Blackbox::Wired::Layers::AdaptivePressureLayer,
			      creativity:          Blackbox::Wired::Layers::CreativityAmplifierLayer,
			      focus:               Blackbox::Wired::Layers::FocusAmplifierLayer,
			      collective:          Blackbox::Wired::Layers::CollectiveInfluenceLayer,
			      constraint_relax:    Blackbox::Wired::Layers::ConstraintRelaxationLayer
			    }
			  end

			  # Create a new BehaviorStack with the given name.
			  #
			  # @param name [String] stack name for registry lookup
			  # @return [Blackbox::Wired::Layers::BehaviorStack]
			  def create_stack(name = "blackbox")
			    Blackbox::Wired::Layers::BehaviorStack.new(name)
			  end

			  # Build a layer instance from a type symbol and options.
			  #
			  # @param type [Symbol] layer type from layer_types
			  # @param options [Hash] layer-specific options
			  # @return [Blackbox::Wired::Layers::BaseLayer, nil]
			  def build_layer(type, **options)
			    klass = layer_types[type]
			    return nil unless klass

			    klass.new(**options)
			  end

			  # Create a stack pre-loaded with the given layer types.
			  #
			  # @param name [String] stack name
			  # @param layers [Array<Symbol, Hash>] layer types with optional options
			  # @return [Blackbox::Wired::Layers::BehaviorStack]
			  def build_stack(name = "blackbox", layers = [])
			    stack = create_stack(name)
			    layers.each do |entry|
			      type, options = entry.is_a?(Hash) ? [entry[:type], entry] : [entry, {}]
			      layer = build_layer(type, **options)
			      stack.add_layer(layer) if layer
			    end
			    stack
			  end

			  # Apply a stack to a state hash, returning the transformed state.
			  #
			  # @param stack [Blackbox::Wired::Layers::BehaviorStack]
			  # @param state [Hash] input state
			  # @return [Hash] transformed state
			  def apply(stack, state)
			    stack.call(state)
			  end

			  # Route a single agent through its matched BehaviorStack.
			  # Delegates to Wired's ContextualBehaviorEngine.
			  #
			  # @param agent [Blackbox::Wired::Agent] the agent to route
			  # @param clock_source [Object, nil] optional clock source
			  # @return [Hash] the agent's effective state
			  def route_agent!(agent, clock_source: nil)
			    Blackbox::Wired::Engines::ContextualBehaviorEngine.route!(agent, clock_source: clock_source)
			  end

			  # Route all agents across all registered Wired workspaces.
			  # @param clock_source [Object, nil] optional clock source
			  def route_all!(clock_source: nil)
			    Blackbox::Wired::Engines::ContextualBehaviorEngine.route_all!(clock_source: clock_source)
			  end
			end
		end
	end
end

	# ────────────────────────────────────────────────────────────────────────────────
