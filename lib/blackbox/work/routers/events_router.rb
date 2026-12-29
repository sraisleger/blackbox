module Blackbox
	module Work
		module Routers
			class EventsRouter < BaseRouter


				attr_reader :workspace, :policies

				def initialize(workspace)
				  @workspace = workspace
				  @policies = Blackbox::Work::Routers::PolicyRegistry.new
				end

				def route_message(from:, to:, message:)
				  return failure(:unauthorized) unless can_communicate?(from: from, to: to)  
				  publish(Blackbox::Work::Events::MessageSent.new(from: from, to: to, message: message))
				  success(message: "Message routed successfully")
				end

				def assign_task(task:, agent:, supervisor:)
				  return failure(:unauthorized) unless supervisor.can_assign_to?(agent)
				  publish(Blackbox::Work::Events::TaskAssigned.new(task: task, agent: agent, supervisor: supervisor))
				  success(message: "Task assigned successfully")
				end

				def request_resource(agent:, resource:, request:)
				  return failure(:unauthorized) unless can_access_resource?(agent: agent, resource: resource)
				  publish(Blackbox::Work::Events::ResourceRequested.new(agent: agent, resource: resource, request: request))
				  success(message: "Resource request processed")
				end

				private

				def can_communicate?(from:, to:)
				  @policies.validate(:communication, sender: from, receiver: to)
				end

				def can_access_resource?(agent:, resource:)
				  @policies.validate(:resource_access, agent: agent, resource: resource)
				end
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
