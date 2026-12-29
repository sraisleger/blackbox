module Blackbox
	module Work
		module Routers
			class BaseRouter < Blackbox::Work::Routers::HydraBaseRouter


				attr_reader :workspace, :policies

				# Initialize with backward compatibility for older code
				def initialize(workspace = nil, config = {})
					# Convert to options hash for HydraBaseRouter
					options = { 
						workspace: workspace,
						policies: workspace&.respond_to?(:policies) ? workspace.policies : Blackbox::Work::Routers::PolicyRegistry.new,
					}.merge(config)

					# Store workspace separately for backward compatibility
					@workspace = workspace
					@policies = options[:policies]

					# Call parent initializer with options
					super(options)

					# Legacy initialization for backward compatibility 
					@config = default_config.merge(config)
				end

				# Legacy methods - now delegated to HydraBaseRouter implementation
				# Kept for backward compatibility
				def register_capability(capability, agent)
					super(capability, agent)
					success(agent)
				end

				def find_agent_for_capability(capability)
					result = super(capability)
					return nil unless result.success?
					result.value
				end

				  # Interface methods that subclasses must implement
				  def route_message(from:, to:, message:)
				    return failure(:unauthorized) unless Blackbox::Work::Routers::ConnectionPolicy.can_communicate?(
				      from: from, 
				      to: to, 
				      workgroup: current_workgroup
				    )

				    if Blackbox::Work::Routers::ConnectionPolicy.needs_supervisor?(from: from, to: to, workgroup: current_workgroup)
				      return route_through_supervisor(from: from, to: to, message: message)
				    end

				    # If 'to' is a capability rather than specific agent, find appropriate agent
				    if to.is_a?(Symbol) && @capability_registry.key?(to)
				      target_agent = find_agent_for_capability(to)
				      return failure(:no_agent_available) unless target_agent
				      to = target_agent
				    end

				    # Proceed with normal routing...
				  end

				  def route_resource_request(agent:, resource:, request:)
				    raise NotImplementedError
				  end

				  def route_task(task:, agent:, supervisor:)
				    raise NotImplementedError
				  end

				  protected

				  def can_communicate?(from:, to:)
				    @policies.validate(:communication, sender: from, receiver: to)
				  end

				  def can_access_resource?(agent:, resource:)
				    @policies.validate(:resource_access, agent: agent, resource: resource)
				  end

				  private

				  def default_config
				    {
				      async: true,
				      logging: true,
				      retry_attempts: 3,
				      timeout: 30
				    }
				  end

				  def log_event(event_type, details)
				    return unless @config[:logging]

				    logger_target = defined?(Rails) ? Rails.logger : $stderr
				    logger_target.info(
				      type: event_type,
				      router: self.class.name,
				      workspace: workspace&.id,
				      details: details
				    )
				  end

				  def current_workgroup
				    @workspace&.respond_to?(:current_workgroup) ? @workspace.current_workgroup : nil
				  end

				  def route_through_supervisor(from:, to:, message:)
				    supervisor = current_workgroup&.supervisor
				    return failure(:no_supervisor) unless supervisor
				    publish(Blackbox::Work::Events::MessageSent.new(from: from, to: supervisor, message: message, final_recipient: to))
				    success(message: "Routed through supervisor")
				  end
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
