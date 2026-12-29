module Blackbox
	module Wired
		module RepresentationIntegration

			class << self
			  # Lazily resolved map of representation type symbols to classes.
			  def representation_types
			    @representation_types ||= {
			      narrative:       Blackbox::Wired::Representations::Narrative,
			      research:        Blackbox::Wired::Representations::Research,
			      system_resource: Blackbox::Wired::Representations::SystemResource
			    }
			  end

			  # Create a representation for an agent.
			  #
			  # @param agent [Blackbox::Wired::Agent] the source agent
			  # @param type [Symbol] representation type (:narrative, :research, :system_resource)
			  # @param context [Hash] representation context
			  # @return [Blackbox::Wired::Representations::Base, nil]
			  def represent(agent, type, context = {})
			    klass = representation_types[type]
			    return nil unless klass

			    klass.new(agent, context)
			  end

			  # Create a ContextStack for layering context modifiers.
			  #
			  # @return [Blackbox::Wired::Representations::ContextStack]
			  def create_context_stack
			    Blackbox::Wired::Representations::ContextStack.new
			  end

			  # Create a ContextModifier.
			  #
			  # @param type [Symbol] modifier type
			  # @param options [Hash] modifier options
			  # @return [Blackbox::Wired::Representations::ContextModifier]
			  def create_context_modifier(type, **options)
			    Blackbox::Wired::Representations::ContextModifier.new(type, **options)
			  end
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
