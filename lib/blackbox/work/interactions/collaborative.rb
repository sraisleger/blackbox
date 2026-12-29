module Blackbox
	module Work
		module Interactions
			class Collaborative < Base

				attr_reader :collaborators

				def self.desc
					"A Collaborative Interaction focuses on shared resource management and contribution " \
					"tracking among a group of peers working towards a common goal. It emphasizes the " \
					"pooling of resources, knowledge, and effort without a strict hierarchy."
				end

				def initialize(workspace:, context: {}, supervisor: nil)
					super(supervisor: supervisor, workspace: workspace, context: context)

					@collaborators = []

					@context[:interaction_type] = :collaborative
					@context[:collaborator_ids] = []

					add_agent(supervisor, :supervisor) if supervisor

					setup_event_listeners
				end

				def add_collaborator(agent)
					agent_id = resolve_id(agent)

					add_agent(agent, :collaborator)

					@collaborators << agent unless @collaborators.include?(agent)
					@context[:collaborator_ids] << agent_id unless @context[:collaborator_ids].include?(agent_id)

					connect_with_existing_collaborators(agent)

					publish_event(:collaborator_added, { collaborator_id: agent_id })
					agent
				end

				def remove_collaborator(agent)
					agent_id = resolve_id(agent)

					@collaborators.delete(agent)
					@context[:collaborator_ids].delete(agent_id)

					remove_agent(agent)

					publish_event(:collaborator_removed, { collaborator_id: agent_id })
					true
				end

				# Collect and merge shared resources from all collaborators
				def get_shared_resources
					@collaborators.each_with_object({}) do |collaborator, resources|
						next unless collaborator.respond_to?(:list_shared_resources) &&
						            collaborator.respond_to?(:get_shared_resource)

						collaborator_id = resolve_id(collaborator)

						collaborator.list_shared_resources.each do |key|
							resources["#{collaborator_id}:#{key}"] = {
								key: key,
								owner: collaborator_id,
								value: collaborator.get_shared_resource(key)
							}
						end
					end
				end

				# Aggregate contributions from all collaborators, sorted by timestamp
				def get_all_contributions(type = nil)
					@collaborators.flat_map do |collaborator|
						next [] unless collaborator.respond_to?(:get_all_contributions)

						collaborator.get_all_contributions(type)
					end.sort_by { |c| c[:timestamp] || Time.at(0) }
				end

				# Broadcast from one collaborator to all others
				def broadcast_to_collaborators(content, from_agent, metadata = {})
					sender_id = resolve_id(from_agent)

					@collaborators.each do |collaborator|
						collaborator_id = resolve_id(collaborator)
						next if collaborator_id == sender_id
						next unless collaborator.respond_to?(:receive_message)

						handle_message(
							from: sender_id,
							to: collaborator_id,
							content: content,
							metadata: metadata.merge(broadcast: true)
						)
					end

					true
				end

				def resource_exists?(key)
					@collaborators.any? do |c|
						c.respond_to?(:list_shared_resources) && c.list_shared_resources.include?(key)
					end
				end

				def get_resource_owner(key)
					@collaborators.find do |c|
						c.respond_to?(:list_shared_resources) && c.list_shared_resources.include?(key)
					end
				end

				def call(pipeline_context = nil)
					return super(pipeline_context) if pipeline_context

					start
					self
				end

				private

				def connect_with_existing_collaborators(new_collaborator)
					return unless new_collaborator.respond_to?(:add_collaboration_partner)

					@collaborators.each do |existing|
						next if existing == new_collaborator

						new_collaborator.add_collaboration_partner(existing)
						existing.add_collaboration_partner(new_collaborator) if existing.respond_to?(:add_collaboration_partner)
					end
				end

				def setup_event_listeners
					on(:collaboration_contribution_added) do |event_data|
						type = event_data[:data][:type]
						contributor_id = event_data[:data][:agent_id]
						contribution_id = event_data[:data][:contribution_id]

						if supervisor&.respond_to?(:receive_message) && type == :final
							supervisor.receive_message(
								from: contributor_id,
								content: "New final contribution (ID: #{contribution_id})",
								metadata: { event_type: :contribution, contribution_id: contribution_id, type: type }
							)
						end
					end

					on(:collaboration_resource_shared) do |event_data|
						resource_key = event_data[:data][:resource_key]
						sharer_id = event_data[:data][:agent_id]

						@collaborators.each do |collaborator|
							collaborator_id = resolve_id(collaborator)
							next if collaborator_id == sharer_id
							next unless collaborator.respond_to?(:receive_message)

							collaborator.receive_message(
								from: sharer_id,
								content: "New shared resource available: #{resource_key}",
								metadata: { event_type: :resource_shared, resource_key: resource_key }
							)
						end
					end
				end
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
