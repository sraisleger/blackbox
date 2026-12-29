module Blackbox
  module Components
    module Routers
      class RouterFactory
        ROUTER_TYPES = {
          hub_spoke: Blackbox::Work::Routers::HubSpokeRouter,
          continuous: Blackbox::Work::Routers::ContinuousLoopRouter,
          async: Blackbox::Work::Routers::AsyncRouter,
          broadcast: Blackbox::Work::Routers::BroadcastRouter,
          round_robin: Blackbox::Work::Routers::RoundRobinRouter,
          workspace: Blackbox::Work::Routers::WorkspaceRouter
        }.freeze

        class << self
          def create(type, workspace, config = {})
            router_class = ROUTER_TYPES[type.to_sym]
            raise ArgumentError, "Unknown router type: #{type}" unless router_class

            router_class.new(workspace, config)
          end

          def create_composite(workspace, router_configs)
            CompositeRouter.new(workspace, router_configs.map do |type, config|
              create(type, workspace, config)
            end)
          end
        end

        # Composite router that can delegate to multiple specialized routers
        class CompositeRouter < Blackbox::Work::Routers::BaseRouter
          def initialize(workspace, routers)
            super(workspace)
            @routers = routers
          end

          def route_message(from:, to:, message:, router_type: nil)
            if router_type
              route_with(router_type, :route_message, from: from, to: to, message: message)
            else
              # Try each router in sequence until one succeeds
              result = nil
              @routers.each do |router|
                result = router.route_message(from: from, to: to, message: message)
                break if result.success?
              end
              result || failure(:all_routes_failed)
            end
          end

          def route_resource_request(agent:, resource:, request:, router_type: nil)
            if router_type
              route_with(router_type, :route_resource_request, agent: agent, resource: resource, request: request)
            else
              # Try each router in sequence until one succeeds
              result = nil
              @routers.each do |router|
                result = router.route_resource_request(agent: agent, resource: resource, request: request)
                break if result.success?
              end
              result || failure(:all_routes_failed)
            end
          end

          def route_task(task:, agent:, supervisor:, router_type: nil)
            if router_type
              route_with(router_type, :route_task, task: task, agent: agent, supervisor: supervisor)
            else
              # Try each router in sequence until one succeeds
              result = nil
              @routers.each do |router|
                result = router.route_task(task: task, agent: agent, supervisor: supervisor)
                break if result.success?
              end
              result || failure(:all_routes_failed)
            end
          end

          private

          def route_with(router_type, method, **args)
            router = @routers.find { |r| r.is_a?(ROUTER_TYPES[router_type.to_sym]) }
            return failure(:router_not_found) unless router
            router.public_send(method, **args)
          end
        end
      end

      class TestWorkgroup < Blackbox::Work::Workgroup
        attr_accessor :supervisor, :members

        def initialize(id, *members)
          @supervisor = Supervisor.find(id)
          @members ||= members
        end
      end


      class TestWorkspace < Blackbox::Work::Spaces::Standard
        attr_accessor :transcript
        def initialize
          @transcript = []
          @workstations = []

          # Create individual routers
          @broadcast_router = Blackbox::Components::Routers::RouterFactory.create(:broadcast, self,  parallel_broadcast: true, min_delivery_threshold: 0.7)

          @round_robin_router = Blackbox::Components::Routers::RouterFactory.create(:round_robin, self, load_balancing: true, consider_capacity: true)

          # Create a composite router with multiple strategies
          @composite_router = Blackbox::Components::Routers::RouterFactory.create_composite(self, { hub_spoke: { async: false }, continuous: { loop_timeout: 600 }, async: { worker_threads: 3 }})
        end

        def broadcast_message(from:, to:, message:)
          @broadcast_router.route_message(from: from, to: to, message: message)
        end

        def distribute_task(task:, agents:, supervisor:)
          @round_robin_router.route_task(task: task, agent: agents, supervisor: supervisor)
        end

        def route_message(from:, to:, message:, strategy: nil)
          @composite_router.route_message( from: from, to: to, message: message, router_type: strategy )
        end
      end
    end
  end
end