module Blackbox
	module Work
		module Routers
			class HubSpokeRouter < BaseRouter


				def route_message(from:, to:, message:)
				  return failure(:unauthorized) unless can_communicate?(from: from, to: to)

				  if requires_supervisor_approval?(from, to)
				    supervisor = find_common_supervisor(from, to)

				    publish(Blackbox::Work::Events::MessageSent.new(
				      from: from,
				      to: supervisor,
				      message: message.merge(final_recipient: to)
				    ))
				  else
				    publish(Blackbox::Work::Events::MessageSent.new(
				      from: from,
				      to: to,
				      message: message
				    ))
				  end

				  success(message: "Message routed successfully")
				end

				def route_resource_request(agent:, resource:, request:)
				  return failure(:unauthorized) unless can_access_resource?(agent: agent, resource: resource)

				  supervisor = agent.supervisor

				  publish(Blackbox::Work::Events::ResourceRequested.new(
				    agent: agent,
				    resource: resource,
				    request: request,
				    approver: supervisor
				  ))

				  success(message: "Resource request routed to supervisor")
				end

				def route_task(task:, agent:, supervisor:)
				  return failure(:unauthorized) unless supervisor.can_assign_to?(agent)

				  publish(Blackbox::Work::Events::TaskAssigned.new(
				    task: task,
				    agent: agent,
				    supervisor: supervisor,
				    requires_approval: true
				  ))

				  success(message: "Task assignment routed through supervisor")
				end

				private

				def requires_supervisor_approval?(from, to)
				  from.workgroup != to.workgroup
				end

				def find_common_supervisor(agent1, agent2)
				  return agent1.supervisor if agent1.supervisor == agent2.supervisor
				  return agent1.supervisor.supervisor if agent1.supervisor.supervisor == agent2.supervisor.supervisor
				  agent1.workgroup.supervisor # fallback to workgroup supervisor
				end
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
