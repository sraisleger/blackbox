module Blackbox
	module Wired
		module InteractionIntegration

			class << self
			  # Map of interaction type symbols to Wired classes.
			  # Lazily resolved since Wired isn't loaded until activated.
			  def interaction_types
			    @interaction_types ||= {
			      base:       Blackbox::Wired::Interactions::BaseInteraction,
			      temporal:   Blackbox::Wired::Interactions::TemporalInteraction,
			      swarm:      Blackbox::Wired::Interactions::SwarmInteraction,
			      reflective: Blackbox::Wired::Interactions::ReflectiveInteraction,
			      hybrid:     Blackbox::Wired::Interactions::HybridInteraction,
			      ecosystem:  Blackbox::Wired::Interactions::EcosystemInteraction
			    }
			  end

			  # Create a new interaction of the given type.
			  #
			  # @param type [Symbol] interaction type (:base, :temporal, :swarm, etc.)
			  # @param participants [Array<Blackbox::Wired::Agent>] agents participating
			  # @param workspace [Blackbox::Wired::Workspace] the Wired workspace
			  # @param config [Hash] interaction-specific config
			  # @return [Blackbox::Wired::Interactions::BaseInteraction] the interaction
			  def create(type: :base, participants: [], workspace: nil, **config)
			    klass = interaction_types[type] || interaction_types[:base]
			    interaction = klass.new(nil, workspace, participants, **config)

			    Blackbox::EventBus.publish('wired.interaction.created', {
			      interaction_id: interaction.interaction_id,
			      type: type,
			      participant_count: participants.size
			    })

			    interaction
			  end

			  # Execute an interaction and forward lifecycle events to EventBus.
			  #
			  # @param interaction [Blackbox::Wired::Interactions::BaseInteraction]
			  # @return [Object] the interaction result
			  def execute(interaction)
			    Blackbox::EventBus.publish('wired.interaction.starting', {
			      interaction_id: interaction.interaction_id,
			      type: interaction.type,
			      status: interaction.status
			    })

			    result = interaction.execute

			    Blackbox::EventBus.publish('wired.interaction.completed', {
			      interaction_id: interaction.interaction_id,
			      type: interaction.type,
			      status: interaction.status
			    })

			    result
			  rescue => e
			    Blackbox::EventBus.publish('wired.interaction.failed', {
			      interaction_id: interaction.interaction_id,
			      type: interaction.type,
			      error: e.message
			    })
			    raise
			  end

			  # Register an Actor as a participant in an interaction.
			  # Extracts the underlying Wired agent from the Actor.
			  #
			  # @param interaction [Blackbox::Wired::Interactions::BaseInteraction]
			  # @param actor [Blackbox::Actor::Base] the actor to add
			  def add_actor_participant(interaction, actor)
			    agent = actor.agent
			    return unless agent

			    interaction.participants << agent
			    Blackbox::EventBus.publish('wired.interaction.participant_added', {
			      interaction_id: interaction.interaction_id,
			      actor_id: actor.id,
			      agent_id: agent.respond_to?(:id) ? agent.id : agent.to_s
			    })
			  end

			  # List all registered interactions in a Wired workspace.
			  #
			  # @param wired_workspace [Blackbox::Wired::Workspace]
			  # @return [Array<Blackbox::Wired::Interactions::BaseInteraction>]
			  def list_interactions(wired_workspace)
			    return [] unless wired_workspace.respond_to?(:interactions)

			    wired_workspace.interactions.values
			  end
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
