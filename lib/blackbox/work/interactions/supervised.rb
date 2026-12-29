module Blackbox
	module Work
		module Interactions
			class Supervised < Base

				attr_reader :supervised_agents, :require_approval

				def self.desc
					"A Supervised Interaction establishes a clear hierarchical relationship where a supervisor " \
					"has ultimate authority and responsibility for the actions of supervised agents. " \
					"The supervisor delegates tasks, reviews work, and makes critical decisions."
				end

				def initialize(supervisor:, workspace:, context: {}, require_approval: true)
					super(supervisor: supervisor, workspace: workspace, context: context)

					@supervised_agents = []
					@require_approval = require_approval
					@pending_approvals = { messages: {}, actions: {} }

					add_agent(supervisor, :supervisor)

					@context[:interaction_type] = :supervised
					@context[:supervisor_id] = resolve_id(supervisor)
					@context[:supervised_agent_ids] = []
					@context[:require_approval] = require_approval

					setup_event_listeners
				end

				def add_supervised_agent(agent, role = nil)
					agent_id = resolve_id(agent)

					add_agent(agent, role || :worker)

					@supervised_agents << agent unless @supervised_agents.include?(agent)
					@context[:supervised_agent_ids] << agent_id unless @context[:supervised_agent_ids].include?(agent_id)

					@supervisor.monitor_agent(agent) if @supervisor.respond_to?(:monitor_agent)

					publish_event(:agent_supervised, { agent_id: agent_id, role: role&.to_s })
					agent
				end

				def remove_supervised_agent(agent)
					agent_id = resolve_id(agent)

					@supervisor.stop_monitoring_agent(agent) if @supervisor.respond_to?(:stop_monitoring_agent)
					@supervised_agents.delete(agent)
					@context[:supervised_agent_ids].delete(agent_id)

					remove_agent(agent)

					publish_event(:agent_unsupervised, { agent_id: agent_id })
					true
				end

				# Message gated by supervisor approval when require_approval is true
				def send_message(from:, to:, content:, metadata: {})
					from_id = resolve_id(from)
					to_id = to.respond_to?(:id) ? to.id.to_s : to.to_s

					if @require_approval && from_id != @context[:supervisor_id]
						enqueue_message_for_approval(from_id, to_id, content, metadata)
					else
						result = handle_message(from: from_id, to: to_id, content: content, metadata: metadata)
						{ sent: result }
					end
				end

				def approve_message(message_id, modifications = nil)
					return false unless @pending_approvals[:messages].key?(message_id)

					message = @pending_approvals[:messages].delete(message_id)
					message[:content] = modifications if modifications

					result = handle_message(
						from: message[:from],
						to: message[:to],
						content: message[:content],
						metadata: message[:metadata].merge(approved: true)
					)

					publish_event(:message_approved, { message_id: message_id, modified: !modifications.nil? })
					result
				end

				def reject_message(message_id, reason = nil)
					return false unless @pending_approvals[:messages].key?(message_id)

					message = @pending_approvals[:messages].delete(message_id)

					agent = get_agent(message[:from])
					agent.receive_message(
						from: @context[:supervisor_id],
						content: "Your message was rejected#{reason ? ": #{reason}" : ''}",
						metadata: { event_type: :message_rejected, message_id: message_id, reason: reason }
					) if agent&.respond_to?(:receive_message)

					publish_event(:message_rejected, { message_id: message_id, reason: reason })
					true
				end

				def request_action_approval(agent, action, params = {})
					agent_id = resolve_id(agent)
					action_id = SecureRandom.uuid

					@pending_approvals[:actions][action_id] = {
						agent_id: agent_id,
						action: action,
						params: params,
						requested_at: Time.now
					}

					@supervisor.receive_message(
						from: agent_id,
						content: "Request to perform action: #{action}",
						metadata: { event_type: :action_approval_request, action_id: action_id, action: action, params: params }
					) if @supervisor.respond_to?(:receive_message)

					publish_event(:action_approval_requested, { action_id: action_id, agent_id: agent_id, action: action })
					{ pending: true, action_id: action_id }
				end

				def approve_action(action_id)
					return false unless @pending_approvals[:actions].key?(action_id)

					action = @pending_approvals[:actions].delete(action_id)
					approval_id = nil

					if @supervisor.respond_to?(:approve_action)
						approval_id = @supervisor.approve_action(
							get_agent(action[:agent_id]), action[:action], action[:params]
						)
					end

					agent = get_agent(action[:agent_id])
					agent.receive_message(
						from: @context[:supervisor_id],
						content: "Your action request was approved: #{action[:action]}",
						metadata: { event_type: :action_approved, action_id: action_id, approval_id: approval_id }
					) if agent&.respond_to?(:receive_message)

					publish_event(:action_approved, { action_id: action_id, agent_id: action[:agent_id], approval_id: approval_id })
					true
				end

				def reject_action(action_id, reason = nil)
					return false unless @pending_approvals[:actions].key?(action_id)

					action = @pending_approvals[:actions].delete(action_id)

					agent = get_agent(action[:agent_id])
					agent.receive_message(
						from: @context[:supervisor_id],
						content: "Your action request was rejected#{reason ? ": #{reason}" : ''}",
						metadata: { event_type: :action_rejected, action_id: action_id, reason: reason }
					) if agent&.respond_to?(:receive_message)

					publish_event(:action_rejected, { action_id: action_id, reason: reason })
					true
				end

				def broadcast_directive(content, metadata = {})
					@supervised_agents.each do |agent|
						next unless agent.respond_to?(:receive_message)

						handle_message(
							from: @context[:supervisor_id],
							to: resolve_id(agent),
							content: content,
							metadata: metadata.merge(directive: true)
						)
					end

					publish_event(:directive_broadcast, {})
					true
				end

				def pending_approvals
					{
						messages: @pending_approvals[:messages].dup,
						actions: @pending_approvals[:actions].dup
					}
				end

				# Direct call entry point
				def call(pipeline_context = nil)
					return super(pipeline_context) if pipeline_context

					start
					self
				end

				private

				def enqueue_message_for_approval(from_id, to_id, content, metadata)
					message_id = SecureRandom.uuid

					@pending_approvals[:messages][message_id] = {
						from: from_id,
						to: to_id,
						content: content,
						metadata: metadata,
						requested_at: Time.now
					}

					@supervisor.review_message({ id: message_id, from: from_id, to: to_id, content: content, metadata: metadata }) \
						if @supervisor.respond_to?(:review_message)

					publish_event(:message_pending_approval, { message_id: message_id, from: from_id, to: to_id })
					{ pending: true, message_id: message_id }
				end

				def setup_event_listeners
					# Supervision actions are explicitly called by the supervisor
					# No automatic event handlers needed here
				end
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
