module Blackbox
	module Components
		module Engines
			class BaseEngine

				# include Infusible
				include Dry::Configurable
				# include Ops::Result

				attr_reader :router, :options

				# Configuration settings
				setting :default_router_type, default: :workflow
				setting :resource_limits, default: { memory: 1024, tokens: 8192 }

				# Dependency injection
				# infuse :event_bus, from: Vent::EventBus
				# infuse :logger, from: HQ::Logger

				def initialize(options = {})
				  @options = default_options.merge(options)
				  @state = :initialized
				  @components = {}

				  setup_components
				end

				def setup_components
				  @router = create_router(@options[:router_type] || config.default_router_type)
				end

				# Create a router based on type
				def create_router(type)
				  router_class = case type.to_sym
				  when :workflow
				    Routers::WorkflowRouter
				  when :event
				    Routers::EventsRouter
				  when :async
				    Routers::AsyncRouter
				  when :resource
				    Routers::ResourceRouter
				  when :mesh
				    Routers::MeshRouter
				  else
				    Routers::BaseRouter
				  end

				  router_class.new(options.fetch(:router_options, {}))
				end

				# Start the engine and its components
				def start
				  return failure("Already started") if started?

				  # Start the router
				  @router.start

				  @state = :running
				  success(self)
				end

				# Stop the engine and its components
				def stop
				  return failure("Not running") unless started?

				  # Stop the router
				  @router.stop

				  @state = :stopped
				  success(self)
				end

				# Process input through the engine
				def process(input, context = {})
				  raise NotImplementedError, "#{self.class.name} must implement #process"
				end

				# Check if the engine is running
				def started?
				  @state == :running
				end

				private

				def default_options
				  {
				    router_type: config.default_router_type,
				    resource_limits: config.resource_limits
				  }
				end
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
