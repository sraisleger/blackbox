module Blackbox
	module Components
		module Routers
			module WorkspaceRouter
				class TransferPoint

					attr_reader :workspace_router

					def initialize(workspace_router)
					  @workspace_router = workspace_router
					  @resource_transfer_point = nil
					end

					def connect_to_resource(resource_transfer_point)
					  @resource_transfer_point = resource_transfer_point
					  resource_transfer_point.connect_to_workspace(self) unless resource_transfer_point.instance_variable_get(:@workspace_transfer_point)
					  true
					end

					def receive_from_resource(transfer)
					  @workspace_router.receive_transfer(transfer)
					end

					def send_to_resource(transfer)
					  return { success: false, error: "No resource router connection" } unless @resource_transfer_point

					  @resource_transfer_point.receive_from_workspace(transfer)
					end
				end
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
