module Blackbox
	module Work
		module Routers
			class MeshRouter < Blackbox::Work::Routers::HydraCompatibleRouter


				def setup
					@routing_table = {}
					@transfers = {}
				end

				# Connect another router to this mesh
				def connect_router(router, transfer_endpoint = nil)
					transfer_endpoint ||= create_endpoint(:transfer)
					@transfers[router.object_id] = {
						router: router,
						endpoint: transfer_endpoint
					}

					# Exchange routing information
					share_routing_table(router)

					success(transfer_endpoint)
				end

				# Share routing capabilities with connected router
				def share_routing_table(router)
					# Override in subclasses to implement routing table exchange
				end

				# Route a message, checking connected routers if endpoint not found locally
				def route(message, from = nil, to = nil, options = {})
					return super(message, from, to, options) if to && @endpoints[to.to_sym]

					# Check if the target is in a connected router
					@transfers.each do |_, transfer_data|
						connected_router = transfer_data[:router]
						if connected_router.endpoints[to]
							return connected_router.route(message, from, to, options)
						end
					end

					failure(Error.new("No route to endpoint: #{to}"))
				end

				# Get all available endpoints across the mesh network
				def all_endpoints
					endpoints = @endpoints.dup

					@transfers.each do |_, transfer_data|
						connected_router = transfer_data[:router]
						connected_router.endpoints.each do |name, endpoint|
							endpoints["#{connected_router.object_id}_#{name}"] = endpoint
						end
					end

					endpoints
				end
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
