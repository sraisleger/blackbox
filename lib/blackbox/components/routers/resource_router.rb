module Blackbox
	module Components
		module Routers
			module ResourceRouter
				class ResourceEndpoint

					attr_reader :resource_id, :router

					def initialize(resource_id, router)
					  @resource_id = resource_id
					  @router = router
					end

					def get_resource
					  @router.resources[@resource_id]
					end

					def status
					  resource = get_resource
					  return { error: "Resource not found" } unless resource

					  {
					    id: resource[:id],
					    type: resource[:type],
					    status: resource[:status],
					    current_allocation: resource[:current_allocation],
					    last_accessed: resource[:last_accessed],
					    usage_count: resource[:usage_count]
					  }
					end

					def allocate(agent_id, options = {})
					  # This method is used internally by the router
					  # It's not directly accessible from outside
					end

					def release(agent_id)
					  @router.release_resource(@resource_id, agent_id)
					end
				end
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
