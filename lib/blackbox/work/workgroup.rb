module Blackbox
	module Work
		class Workgroup


			attr_reader :supervisor, :membership, :workspace

			#membership is an AgentType: [array of roles] 
			#workspace is an rsvp that provides instantiation of an interactive session
			#rsvp reserves a specific workspace configuration for the workgroup to use 
			# register datetime is the time that workgroup members can register for participation (registration can end after a number of registrations or at any time prior to the session start. Once a session is started, additional particpation is not allowed without ending the session early and rsvping it again with a new registration period)
			# prep date is the time at which the supervisor can  instantiate the workspace and prepare it for use (config)
			# open date is the time at which the workspace will accept registered participants, 
			# start datetime is the time at which no more participants can be registered and the session begins its workflow 
			# until: can be a datetime at which the session will close, a number of rounds, a target or goal completed, or after a duration or quantity of interaction or production 
			#  

			def initialize(supervisor: nil, roles: [])
			  @interaction = nil
			  @workspace = nil
			  @supervisor = supervisor
			  @roles = roles
			  @agents = {}
			end

			def interaction(id = nil) #provide an id of a previous interaction to load
			  @interaction = Interaction.load(id) unless id.nil?
			  if @workspace.active?
			    @interaction ||= @workspace.interaction 
			  end  
			  @interaction
			end

			def configure_workspace(tools: [], traits: [], workflow: nil)
			  @workspace = {rsvp: {register: datetime, prep: datetime, open: datetime, start: datetime, until: datetime}, resource_endpoints: [], workstations: [], workgroup_router: :default, resource_router: :default}
			  #rsvp only requires [register, open, start], others are optional but an :until will be generated if not provided
			  #workspaces utilize a resource router to handle external resources and a workgroup router to manage the (local) participants (workgroup members) The workgroup router is the more configurable of the two. The resource router is pretty much standardized as a blackbox implementation with a few configurable options. It serves the requests of the workgroup router through a transfer mechanism that records the transaction and forwards the responses to the proper endpoints
			  #resource_endpoints are urls that provide access to external resources and services 
			  #resource_router is what handles the (external) requests and responses back to the workgroup's router which provides to the local workgroup endpoints. The resource router is defined by the external resources it provides access to and the transfer mechanism it provides to the workgroup router. By default the resource router uses tokens (or credits) to purchase resource quantities / access 
			    #exchange rates can be set by the supervisor as long as they are within the accepted range    
			    #transactions provide a (slight) level of security and accountability for resource usage and provide a record of resource usage and  prevent overuse of resources or stockpiling resources 
			  #workgroup_router is the router that handles the (internal) requests and responses.   
			  #workstations are endpoints that provide an interface for agents to participate in the interaction
			  #workstations provide interfaces to use tools, call actions, send messages, and interact with other agents 
			  #interfaces are loaded as part of the connection process in which the agent determines which interfaces are loaded and available to them. 
			  #workstations are loaded as part of the connection process in which the agent determines which workstations are loaded and available to them. 
			  # 
			end

			def add_agent(agent)
			  @agents[agent.role] = agent
			end

			def get_agent(role)
			  @agents[role]
			end

			def list_agents
			  @agents.keys
			end

			def has_agent?(role)
			  @agents.key?(role)
			end

			def remove_agent(role)
			  @agents.delete(role)
			end

			def add_task(task)
			  @task_pool << task
			  broadcast_task(task) if task.broadcast?
			end

			def assign_task(task, agent)
			  raise ArgumentError, "Agent not in workgroup" unless @agents.include?(agent)
			  @task_pool.delete(task)
			  agent.assign_task(task)
			end

			def broadcast_message(topic:, body:, from: nil)
			  @agents.each do |agent|
			    next if agent == from
			    router.route_message(
			      from: from || supervisor,
			      to: agent,
			      message: { topic: topic, body: body }
			    )
			  end
			end

			private

			def add_workspace(id)
			  @workspace = Workspace.load(id) || Workspace.new(id: id)
			end 

			def setup_roles(roles)
			  roles.each do |role|
			    case role
			    when Symbol, String
			      create_agent_for_role(role)
			    when Array
			      role_name, count = role
			      count.times { create_agent_for_role(role_name) }
			    end
			  end
			end

			def create_agent_for_role(role)
			  agent = Agent.new(workgroup: self, role: role)
			  add_agent(agent, role)
			end

			def broadcast_task(task)
			  broadcast_message(
			    topic: :task_available,
			    body: task,
			    from: supervisor
			  )
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
