module Blackbox
	module Components
		module Engines
			class WorkflowEngine < BaseEngine

				attr_reader :workflow

				# Set the workflow for this engine
				def set_workflow(workflow)
					@workflow = workflow
					success(workflow)
				end

				# Process input through the workflow
				def process(input, context = {})
					return failure(Error.new("No workflow defined")) unless @workflow

					process_context = context.merge(
						input: input,
						engine: self,
						router: @router
					)

					# Execute the workflow with the provided context
					result = @workflow.execute(process_context)

					if result.success?
						success(result.value)
					else
						failure(result.failure)
					end
				end

				# Override router creation to use workflow router by default
				def create_router(type = nil)
					type ||= :workflow
					super(type)
				end
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
