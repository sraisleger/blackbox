module Blackbox
	module Work
		module Routers
			class RoundRobinRouter < BaseRouter


				def initialize(workspace, config = {})
				  super
				  @distribution_counters = Hash.new { |h, k| h[k] = 0 }
				  @mutex = Mutex.new
				end

				def route_message(from:, to:, message:)
				  group = resolve_group(to)
				  return failure(:invalid_group) if group.empty?
				  recipient = next_recipient(group)
				  return failure(:no_available_recipient) unless recipient
				  return failure(:unauthorized) unless can_communicate?(from: from, to: recipient)
				  publish(Blackbox::Work::Events::MessageSent.new(from: from, to: recipient, message: message, distribution_id: distribution_key(group)))
				  success(message: "Message routed to #{recipient.role}", recipient: recipient)
				end

				def route_resource_request(agent:, resource:, request:)
				  resources = resolve_resources(resource)
				  return failure(:no_resources) if resources.empty?
				  target_resource = next_resource(resources)
				  return failure(:no_available_resource) unless target_resource
				  return failure(:unauthorized) unless can_access_resource?(agent: agent, resource: target_resource)
				  publish(Blackbox::Work::Events::ResourceRequested.new(agent: agent, resource: target_resource, request: request,round_robin: true))
				  success(message: "Resource request routed to #{target_resource.name}", resource: target_resource)
				end

				def route_task(task:, agent:, supervisor:)
				  agents = resolve_agents(agent)
				  return failure(:no_agents) if agents.empty?
				  target_agent = next_agent(agents)
				  return failure(:no_available_agent) unless target_agent
				  return failure(:unauthorized) unless supervisor.can_assign_to?(target_agent)
				  publish(Blackbox::Work::Events::TaskAssigned.new(task: task,agent: target_agent,supervisor: supervisor,round_robin: true))
				  success(message: "Task assigned to #{target_agent.role}",agent: target_agent)
				end

				private

				def resolve_group(target)
				  case target
				  when Array
				    target
				  when :workgroup
				    workspace.current_workgroup.agents
				  when Symbol
				    workspace.agents_with_role(target)
				  else
				    []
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

				def next_recipient(group)
				  select_next(group, distribution_key(group))
				end

				def next_resource(resources)
				  select_next(resources, distribution_key(resources))
				end

				def next_agent(agents)
				  select_next(agents, distribution_key(agents))
				end

				def select_next(items, key)
				  return nil if items.empty?

				  @mutex.synchronize do
				    index = @distribution_counters[key] % items.size
				    @distribution_counters[key] += 1
				    items[index]
				  end
				end

				def distribution_key(items)
				  "#{items.map(&:id).sort.join('-')}"
				end

				def default_config
				  super.merge(reset_counter_threshold: 1000, load_balancing: true, consider_capacity: true)
				end
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
