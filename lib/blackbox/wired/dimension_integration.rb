module Blackbox
	module Wired
		module DimensionIntegration

			class << self
			  # Lazily resolved map of dimension type symbols to Wired classes.
			  def dimension_types
			    @dimension_types ||= {
			      loc:               Blackbox::Wired::Dimensions::LocDimension,
			      pref:              Blackbox::Wired::Dimensions::PrefDimension,
			      identity:          Blackbox::Wired::Dimensions::IdentityDimension,
			      roles:             Blackbox::Wired::Dimensions::RolesDimension,
			      cuffs:             Blackbox::Wired::Dimensions::CuffsDimension,
			      interaction_aware: Blackbox::Wired::Dimensions::InteractionAwareDimension,
			      calculatable:      Blackbox::Wired::Dimensions::CalculatableDimension
			    }
			  end

			  # Create a dimension instance of the given type.
			  #
			  # @param type [Symbol] dimension type (:loc, :pref, :identity, ...)
			  # @param profile [Blackbox::Wired::Profile, nil] owning profile
			  # @param options [Hash] dimension-specific options
			  # @return [Blackbox::Wired::BaseDimension, nil]
			  def create_dimension(type, profile = nil, **options)
			    klass = dimension_types[type]
			    return nil unless klass

			    klass.new(profile, options)
			  end

			  # Resolve an object's Wired profile, if it has one.
			  #
			  # @param agent [Object] any object that may carry a profile
			  # @return [Blackbox::Wired::Profile, nil]
			  def agent_profile(agent)
			    agent.profile if agent.respond_to?(:profile)
			  end

			  # Fetch a named dimension instance off an agent's profile.
			  #
			  # @param agent [Object]
			  # @param name [Symbol] dimension name
			  # @return [Blackbox::Wired::BaseDimension, nil]
			  def agent_dimension(agent, name)
			    agent_profile(agent)&.dimension(name)
			  end

			  # List dimension names registered on an agent's profile.
			  #
			  # @param agent [Object]
			  # @return [Array<Symbol>]
			  def agent_dimension_names(agent)
			    agent_profile(agent)&.dimensions&.keys || []
			  end
			end
		end
	end
end
