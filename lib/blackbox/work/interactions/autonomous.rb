module Blackbox
	module Work
		module Interactions
			class Autonomous < Base

				attr_reader :coordinator, :autonomous_agents

				SIGNIFICANT_ACTIVITIES = %i[completed failed critical milestone].freeze

				def self.desc
					"An Autonomous Interaction represents a system where agents operate independently to " \
					"achieve their individual or shared goals, with coordination provided by a central " \
					"coordinator rather than direct supervision. The coordinator facilitates communication " \
					"and monitors progress — not directs every action. Ideal for distributed systems or " \
					"multi-agent simulations where emergent behavior is desired."
				end

				def initialize(workspace:, coordinator: nil, context: {})
					super(supervisor: coordinator, workspace: workspace, context: context)

					@coordinator = coordinator
					@autonomous_agents = []
					@activity_log = []

					@context[:interaction_type] = :autonomous
					@context[:agent_ids] = []

					add_agent(coordinator, :coordinator) if coordinator

					setup_event_listeners
				end

				def add_autonomous_agent(agent, role = nil)
					agent_id = resolve_id(agent)

					add_agent(agent, role || :worker)
					@autonomous_agents << agent unless @autonomous_agents.include?(agent)
					@context[:agent_ids] << agent_id unless @context[:agent_ids].include?(agent_id)

					coordinator&.respond_to?(:monitor_agent) && coordinator.monitor_agent(agent)

					publish_event(:autonomous_agent_added, { agent_id: agent_id, role: role&.to_s })
					agent
				end

				def remove_autonomous_agent(agent)
					agent_id = resolve_id(agent)

					coordinator&.respond_to?(:stop_monitoring_agent) && coordinator.stop_monitoring_agent(agent)

					@autonomous_agents.delete(agent)
					@context[:agent_ids].delete(agent_id)
					remove_agent(agent)

					publish_event(:autonomous_agent_removed, { agent_id: agent_id })
					true
				end

				def register_activity(agent, activity_type, details = {})
					agent_id = resolve_id(agent)

					activity = {
						agent_id: agent_id,
						activity_type: activity_type,
						timestamp: Time.now,
						details: details
					}

					@activity_log << activity

					publish_event(:activity_registered, { agent_id: agent_id, activity_type: activity_type })

					if SIGNIFICANT_ACTIVITIES.include?(activity_type.to_sym) && coordinator&.respond_to?(:receive_message)
						coordinator.receive_message(
							from: agent_id,
							content: "Activity: #{activity_type} - #{details[:summary] || 'No summary provided'}",
							metadata: { event_type: :activity, activity_type: activity_type, details: details }
						)
					end

					true
				end

				def get_activity_log(agent = nil, activity_type = nil, since = nil)
					log = @activity_log
					log = log.select { |a| resolve_id(agent) == a[:agent_id] } if agent
					log = log.select { |a| a[:activity_type] == activity_type } if activity_type
					log = log.select { |a| a[:timestamp] >= since } if since
					log.sort_by { |a| a[:timestamp] }.reverse
				end

				def send_coordination_message(to_agent, content, metadata = {})
					from_id = coordinator ? resolve_id(coordinator) : "system"
					to_id = resolve_id(to_agent)

					handle_message(from: from_id, to: to_id, content: content, metadata: metadata.merge(coordination: true))
				end

				def broadcast_coordination_message(content, metadata = {})
					from_id = coordinator ? resolve_id(coordinator) : "system"

					@autonomous_agents.each do |agent|
						handle_message(
							from: from_id,
							to: resolve_id(agent),
							content: content,
							metadata: metadata.merge(coordination: true, broadcast: true)
						)
					end

					publish_event(:coordination_broadcast, {})
					true
				end

				def poll_agent_status(agent)
					status = if agent.respond_to?(:get_status)
						agent.get_status
					elsif agent.respond_to?(:status)
						agent.status
					else
						{ status: :unknown }
					end

					register_activity(agent, :status_poll, { status: status })
					status
				end

				def poll_all_agent_statuses
					@autonomous_agents.each_with_object({}) do |agent, statuses|
						statuses[resolve_id(agent)] = poll_agent_status(agent)
					end
				end

				def call(pipeline_context = nil)
					return super(pipeline_context) if pipeline_context

					start
					self
				end

				private

				def setup_event_listeners
					on(:message_routed) do |event_data|
						from_id = event_data[:data][:from]
						to_id = event_data[:data][:to]
						register_activity(from_id, :message_sent, { recipient: to_id })
					end
				end
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
