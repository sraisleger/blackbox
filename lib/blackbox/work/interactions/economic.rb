module Blackbox
	module Work
		module Interactions
			class Economic < Base

				attr_reader :resource_manager, :economic_agents

				BATCH_SUGGESTION_WINDOW = 5  # entries to look back before suggesting batching
				BATCH_SUGGESTION_THRESHOLD = 60 # seconds — all within this window triggers suggestion

				def self.desc
					"An Economic Interaction employs market mechanisms — such as currency, resource " \
					"allocation, and transaction costs — to drive system optimization. Agents are " \
					"incentivized to make efficient decisions through reward structures. Uses the " \
					"'invisible hand' of market dynamics to allocate resources without central planning."
				end

				def initialize(resource_manager:, workspace:, context: {})
					super(supervisor: resource_manager, workspace: workspace, context: context)

					@resource_manager = resource_manager
					@economic_agents = []
					@resource_allocations = {}
					@resource_usage = {}
					@resource_optimizations = {}

					@context[:interaction_type] = :economic
					@context[:resource_manager_id] = resolve_id(resource_manager)
					@context[:agent_ids] = []

					add_agent(resource_manager, :resource_manager)

					setup_event_listeners
				end

				def add_economic_agent(agent, role = nil, initial_resources = {})
					agent_id = resolve_id(agent)

					add_agent(agent, role || :worker)
					@economic_agents << agent unless @economic_agents.include?(agent)
					@context[:agent_ids] << agent_id unless @context[:agent_ids].include?(agent_id)

					@resource_allocations[agent_id] = initial_resources.dup
					@resource_usage[agent_id] = {}
					@resource_optimizations[agent_id] = []

					publish_event(:economic_agent_added, {
						agent_id: agent_id,
						initial_resources: initial_resources.keys
					})

					agent
				end

				def remove_economic_agent(agent)
					agent_id = resolve_id(agent)

					@resource_allocations.delete(agent_id)
					@resource_usage.delete(agent_id)
					@resource_optimizations.delete(agent_id)
					@economic_agents.delete(agent)
					@context[:agent_ids].delete(agent_id)
					remove_agent(agent)

					publish_event(:economic_agent_removed, { agent_id: agent_id })
					true
				end

				def allocate_resources(agent, resources)
					agent_id = resolve_id(agent)
					return false unless @economic_agents.include?(agent)

					@resource_allocations[agent_id] ||= {}
					resources.each do |resource_type, amount|
						current = @resource_allocations[agent_id][resource_type] || 0
						@resource_allocations[agent_id][resource_type] = current + amount
					end

					publish_event(:resources_allocated, { agent_id: agent_id, resources: resources })
					true
				end

				def track_resource_usage(agent, resource_type, amount, metadata = {})
					agent_id = resolve_id(agent)
					return false unless @economic_agents.include?(agent)

					@resource_usage[agent_id] ||= {}
					@resource_usage[agent_id][resource_type] ||= []

					usage = { amount: amount, timestamp: Time.now, metadata: metadata }
					@resource_usage[agent_id][resource_type] << usage

					total = get_total_resource_usage(agent, resource_type)
					allocation = @resource_allocations.dig(agent_id, resource_type) || 0

					if total > allocation
						publish_event(:resource_allocation_exceeded, {
							agent_id: agent_id,
							resource_type: resource_type,
							allocation: allocation,
							usage: total
						})

						if @resource_manager.respond_to?(:receive_message)
							@resource_manager.receive_message(
								from: agent_id,
								content: "Resource allocation exceeded for #{resource_type}",
								metadata: { event_type: :resource_allocation_exceeded, resource_type: resource_type, allocation: allocation, usage: total }
							)
						end
					end

					publish_event(:resource_usage_tracked, {
						agent_id: agent_id,
						resource_type: resource_type,
						amount: amount
					})

					true
				end

				def record_optimization(agent, description, resources_saved)
					agent_id = resolve_id(agent)
					return false unless @economic_agents.include?(agent)

					@resource_optimizations[agent_id] ||= []

					optimization = {
						id: SecureRandom.uuid,
						description: description,
						resources_saved: resources_saved,
						timestamp: Time.now
					}

					@resource_optimizations[agent_id] << optimization

					publish_event(:optimization_recorded, {
						agent_id: agent_id,
						optimization_id: optimization[:id],
						resources_saved: resources_saved.keys
					})

					if @resource_manager.respond_to?(:receive_message) && resources_saved.values.sum > 10
						@resource_manager.receive_message(
							from: agent_id,
							content: "Significant optimization: #{description}",
							metadata: { event_type: :significant_optimization, optimization_id: optimization[:id], resources_saved: resources_saved }
						)
					end

					optimization[:id]
				end

				def get_resource_allocations(agent = nil)
					agent ? (@resource_allocations[resolve_id(agent)] || {}) : @resource_allocations
				end

				def get_total_resource_usage(agent, resource_type)
					agent_id = resolve_id(agent)
					(@resource_usage.dig(agent_id, resource_type) || []).sum { |u| u[:amount] }
				end

				def get_resource_usage_history(agent, resource_type = nil)
					agent_id = resolve_id(agent)
					resource_type ? (@resource_usage.dig(agent_id, resource_type) || []) : (@resource_usage[agent_id] || {})
				end

				def get_optimizations(agent = nil)
					if agent
						@resource_optimizations[resolve_id(agent)] || []
					else
						@resource_optimizations.flat_map { |agent_id, opts| opts.map { |o| o.merge(agent_id: agent_id) } }
							.sort_by { |o| o[:timestamp] }
					end
				end

				def evaluate_efficiency(agent)
					agent_id = resolve_id(agent)
					return nil unless @economic_agents.include?(agent)

					allocated = (@resource_allocations[agent_id] || {}).values.sum
					used = (@resource_usage[agent_id] || {}).values.flatten.sum { |u| u[:amount] }
					saved = (@resource_optimizations[agent_id] || []).sum { |o| o[:resources_saved].values.sum }

					{
						agent_id: agent_id,
						allocated: allocated,
						used: used,
						saved: saved,
						efficiency_ratio: allocated > 0 ? ((used - saved) / allocated.to_f) : 0,
						optimization_ratio: used > 0 ? (saved / used.to_f) : 0
					}
				end

				def call(pipeline_context = nil)
					return super(pipeline_context) if pipeline_context

					start
					self
				end

				private

				def setup_event_listeners
					on(:resource_usage_tracked) do |event_data|
						agent_id = event_data[:data][:agent_id]
						resource_type = event_data[:data][:resource_type]

						usage_history = get_resource_usage_history(agent_id, resource_type)
						next unless usage_history.size > BATCH_SUGGESTION_WINDOW

						recent = usage_history.last(BATCH_SUGGESTION_WINDOW)
						timestamps = recent.map { |u| u[:timestamp] }

						if recent.all? { |u| u[:amount] < 1 } &&
							(timestamps.max - timestamps.min) < BATCH_SUGGESTION_THRESHOLD

							if (agent = get_agent(agent_id.to_s))&.respond_to?(:receive_message)
								agent.receive_message(
									from: @context[:resource_manager_id],
									content: "Optimization suggestion: Consider batching small #{resource_type} operations for better efficiency",
									metadata: { event_type: :optimization_suggestion, resource_type: resource_type }
								)
							end
						end
					end
				end
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
