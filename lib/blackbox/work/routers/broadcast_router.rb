module Blackbox
	module Work
		module Routers
			class BroadcastRouter < BaseRouter


				def route_message(from:, to:, message:)
				  recipients = resolve_recipients(to)
				  return failure(:no_recipients) if recipients.empty?
				  results = recipients.map do |recipient|
				    next unless can_communicate?(from: from, to: recipient)
				    publish(Blackbox::Work::Events::MessageSentEvent.new( from: from, to: recipient, message: message, broadcast_id: SecureRandom.uuid ))
				  end.compact

				  if results.any?
				    success(message: "Message broadcast to #{results.size} recipients", delivered_to: results.size )
				  else
				    failure(:delivery_failed)
				  end
				end

				def route_resource_request(agent:, resource:, request:)
				  resources = resolve_resources(resource)
				  return failure(:no_resources) if resources.empty?
				  results = resources.map do |r|
				    next unless can_access_resource?(agent: agent, resource: r)
				    publish(Blackbox::Work::Events::ResourceRequested.new( agent: agent, resource: r, request: request, broadcast: true ))
				  end.compact

				  success(message: "Resource request broadcast to #{results.size} resources", processed_by: results.size)
				end

				def route_task(task:, agent:, supervisor:)
				  agents = resolve_agents(agent)
				  return failure(:no_agents) if agents.empty?
				  results = agents.map do |a|
				    next unless supervisor.can_assign_to?(a)
				    publish(Blackbox::Work::Events::TaskAssigned.new( task: task, agent: a, supervisor: supervisor, broadcast: true))
				  end.compact
				  success( message: "Task broadcast to #{results.size} agents", assigned_to: results.size )
				end

				private

				def resolve_recipients(target)
				  case target
				  when Array
				    target
				  when :all
				    workspace.all_agents
				  when :workgroup
				    workspace.current_workgroup.agents
				  when Symbol
				    workspace.agents_with_role(target)
				  else
				    Array(target)
				  end
				end

				def resolve_resources(target)
				  case target
				  when Array
				    target
				  when Symbol
				    workspace.resources_of_type(target)
				  else
				    Array(target)
				  end
				end

				def resolve_agents(target)
				  case target
				  when Array
				    target
				  when Symbol
				    workspace.agents_with_role(target)
				  else
				    Array(target)
				  end
				end

				def default_config
				  super.merge(parallel_broadcast: true, min_delivery_threshold: 0.5) # At least 50% must receive
				end
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
