module Blackbox
	module Wired
		module Interactions
			class ReflectiveInteraction < Blackbox::Wired::Interactions::BaseInteraction

				def initialize(interaction_id, workspace, participants = [], **config)
					super(interaction_id, workspace, participants, :reflective, **config)
					@genomes = {}
				end

				def self_optimize
					participants.each do |agent|
						analyze_recent_performance(agent)
						optimize_genome(agent)
					end

					Blackbox::Wired::Events::EventStore.append(
						"wired.system",
						event_type: "reflective_optimization_complete",
						payload: { interaction_id: @interaction_id, participants: participants.map(&:id) }
					)
				end

				def genome_for(agent)
					@genomes[agent.id] ||= InteractionGenome.new
				end

				private

				def analyze_recent_performance(agent)
					Blackbox::Wired::Events::EventStore.stream_for(agent.id).to_a
					if agent.respond_to?(:profile) && agent.profile.respond_to?(:dimension)
						pref = agent.profile.dimension(:pref)
						pref&.set_preference(:caution, 1.2, :reflective_optimization)
					end
				end

				def optimize_genome(agent)
					genome = genome_for(agent)
					genome.record_fitness(evaluate_fitness(agent))
					genome
				end

				def evaluate_fitness(agent)
					return 0.5 unless agent.respond_to?(:profile)
					state = agent.profile.state rescue {}
					pressure = state.dig(:loc, :resource_usage, :memory) || 0
					[1.0 - pressure.to_f, 0.0].max
				end
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
