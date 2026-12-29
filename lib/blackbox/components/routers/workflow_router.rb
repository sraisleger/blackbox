module Blackbox
	module Components
		module Routers
			class WorkflowRouter < HydraCompatibleRouter

				attr_reader :workflow

				# Set the workflow for this router
				def set_workflow(workflow)
					@workflow = workflow
					success(workflow)
				end

				# Override the route method to use the workflow when no specific target is provided
				def route(message, from = nil, to = nil, options = {})
					# Use standard routing if a target is specified
					return super(message, from, to, options) if to

					# Use workflow routing if no target is specified
					return failure(Error.new("No workflow defined")) unless @workflow

					context = {
						message: message,
						from: from,
						options: options,
						router: self,
						endpoints: @endpoints
					}

					# Execute the workflow with the routing context
					result = @workflow.execute(context)

					if result.success?
						success(result.value)
					else
						failure(result.failure)
					end
				end

				# Create a transfer point for connecting to other routers
				def create_transfer_point(name, target_router)
					# Create endpoints in both routers that reference each other
					self_endpoint = create_endpoint(:transfer)
					target_endpoint = target_router.create_endpoint(:transfer)

					# Register the endpoints
					register_endpoint("#{name}_out", method(:transfer_out), self_endpoint)
					target_router.register_endpoint("#{name}_in", method(:transfer_in), target_endpoint)

					# Store reference to connected router
					self_endpoint.connected_router = target_router
					target_endpoint.connected_router = self

					success({
						self_endpoint: self_endpoint,
						target_endpoint: target_endpoint
					})
				end

				private

				# Transfer a message out to another router
				def transfer_out(message, from: nil, options: {})
					endpoint = @endpoints[:transfer_out]
					return failure("Transfer endpoint not configured") unless endpoint

					target_router = endpoint[:endpoint].connected_router
					return failure("No connected router") unless target_router

					# Send the message to the target router's transfer_in endpoint
					target_router.route(message, :transfer_in, options[:to], options)
				end

				# Receive a message from another router
				def transfer_in(message, from: nil, options: {})
					# Route the message to its final destination within this router
					route(message, :transfer_in, options[:to], options)
				end
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
