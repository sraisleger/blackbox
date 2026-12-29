module Blackbox
	module Components
		module Endpoints
			class Supervisor < Base

				attr_reader :supervised_agents

				def setup
					@supervised_agents = {}

					# Add standard supervisor capabilities
					add_capability(:monitor)
					add_capability(:approve)
					add_capability(:override)
					add_capability(:delegate)
				end

				# Register an agent for supervision
				def register_agent(agent_name, agent, role = nil)
					@supervised_agents[agent_name.to_sym] = {
						agent: agent,
						role: role || :agent
					}

					success(agent)
				end

				# Unregister an agent from supervision
				def unregister_agent(agent_name)
					agent_data = @supervised_agents.delete(agent_name.to_sym)
					return failure("Agent not found: #{agent_name}") unless agent_data

					success(agent_data[:agent])
				end

				# Get a supervised agent by name
				def supervised_agent(name)
					@supervised_agents[name.to_sym]&.fetch(:agent, nil)
				end

				# Monitor an agent's activities
				def monitor(agent_name, options = {})
					agent = supervised_agent(agent_name)
					return failure("Agent not found: #{agent_name}") unless agent

					# Implementation depends on monitoring mechanism
					# Default is a simple status check
					if agent.respond_to?(:status)
						status = agent.status
						success(status)
					else
						success({ status: "unknown", agent: agent_name })
					end
				end

				# Approve an action by an agent
				def approve(agent_name, action, params = {}, options = {})
					agent = supervised_agent(agent_name)
					return failure("Agent not found: #{agent_name}") unless agent

					# Implementation depends on approval mechanism
					# Default is to simply allow the action
					success({ approved: true, agent: agent_name, action: action })
				end

				# Override an action by an agent
				def override(agent_name, action, override_with, options = {})
					agent = supervised_agent(agent_name)
					return failure("Agent not found: #{agent_name}") unless agent

					# Implementation depends on override mechanism
					# Default just returns the override
					success({ overridden: true, agent: agent_name, action: action, override: override_with })
				end

				# Delegate a task to an agent
				def delegate(agent_name, task, options = {})
					agent = supervised_agent(agent_name)
					return failure("Agent not found: #{agent_name}") unless agent

					# If agent supports direct delegation
					if agent.respond_to?(:perform_task)
						result = agent.perform_task(task, options)
						return success(result)
					end

					# Otherwise, create a message for the agent
					message = {
						type: :task,
						content: task,
						options: options
					}

					send_message(message, to: agent_name)
				end

				# Receive message specially formatted for supervisor operations
				def receive_message(message, from: nil, options: {})
					# Extract operation type from message
					operation = message[:operation]
					agent_name = message[:agent]

					case operation&.to_sym
					when :monitor
						monitor(agent_name, options.merge(message[:options] || {}))
					when :approve
						approve(agent_name, message[:action], message[:params], options.merge(message[:options] || {}))
					when :override
						override(agent_name, message[:action], message[:override_with], options.merge(message[:options] || {}))
					when :delegate
						delegate(agent_name, message[:task], options.merge(message[:options] || {}))
					when :register
						register_agent(agent_name, message[:agent_object], message[:role])
					when :unregister
						unregister_agent(agent_name)
					else
						# If there's a final recipient, this is a message to forward
						if message[:final_recipient]
							forward_message(message, from, message[:final_recipient], options)
						else
							failure("Unknown supervisor operation: #{operation}")
						end
					end
				end

				private

				# Forward a message to its final recipient
				def forward_message(message, from, to, options = {})
					# Remove routing metadata
					clean_message = message.dup
					clean_message.delete(:final_recipient)
					clean_message.delete(:original_sender)

					# Add forwarding metadata
					forwarding_options = options.merge(
						original_sender: from
					)

					send_message(clean_message, to: to, options: forwarding_options)
				end
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
