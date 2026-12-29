# Blackbox Agent Orchestrator
# Date: 2026-02-12
#
# Thin wrapper around Chi::Orchestrator that wires BB's event bus,
# workspace, and session into the Chi workflow execution engine.
# When Chi is not available, provides a standalone orchestrator.

module Blackbox
	module Agent
		class Orchestrator
			attr_reader :name, :agents, :workflows

			def initialize(name: :default, registry: nil)
				@name = name
				@registry = registry || Registry.new
				@agents = {}
				@workflows = {}
				@hooks = {
					before_step: [],
					after_step: [],
					on_error: [],
					on_complete: []
				}

				setup_default_hooks
			end

			# Register an agent for use in workflows
			def register_agent(name, agent)
				@agents[name.to_sym] = agent
				agent.orchestrator = self
				@registry.register(agent) unless @registry.registered?(agent.id)

				Blackbox::EventBus.publish('orchestrator.agent_registered', {
					orchestrator: @name,
					agent_name: name,
					agent_id: agent.id
				})

				agent
			end

			# Get an agent by name
			def agent(name)
				@agents[name.to_sym] or raise NotFoundError, "Agent not found: #{name}"
			end

			# Define a workflow using a DSL block
			def define_workflow(name, &block)
				workflow = WorkflowDefinition.new(name)
				workflow.instance_eval(&block)
				@workflows[name.to_sym] = workflow

				Blackbox::EventBus.publish('orchestrator.workflow_defined', {
					orchestrator: @name,
					workflow: name,
					steps: workflow.steps.size
				})

				workflow
			end

			# Execute a workflow by name
			def execute_workflow(name, context = {})
				workflow = @workflows[name.to_sym]
				raise NotFoundError, "Workflow not found: #{name}" unless workflow

				Blackbox::EventBus.publish('orchestrator.workflow_started', {
					orchestrator: @name,
					workflow: name
				})

				execution = WorkflowExecution.new(self, workflow, context.dup)
				result = execution.execute(@hooks)

				Blackbox::EventBus.publish('orchestrator.workflow_completed', {
					orchestrator: @name,
					workflow: name,
					status: result[:status]
				})

				result
			end

			# Register a lifecycle hook
			def on(type, &block)
				@hooks[type] << block if @hooks.key?(type) && block_given?
				self
			end

			# Boot all registered agents with a workspace
			def boot_all!(workspace:)
				@agents.each_value do |agent|
					agent.boot!(workspace: workspace) unless agent.active?
				end
			end

			# Snapshot
			def to_h
				{
					name: @name,
					agents: @agents.transform_values(&:to_h),
					workflows: @workflows.keys,
					registry: @registry.to_h
				}
			end

			private

			def setup_default_hooks
				# Log workflow steps through the event bus
				on(:before_step) do |step, context|
					Blackbox::EventBus.publish('orchestrator.step_started', {
						orchestrator: @name,
						step: step[:name],
						agent: step[:agent]
					})
				end

				on(:after_step) do |step, step_data, context|
					Blackbox::EventBus.publish('orchestrator.step_completed', {
						orchestrator: @name,
						step: step[:name],
						status: step_data[:status]
					})
				end

				on(:on_error) do |step, error, context|
					Blackbox::EventBus.publish('orchestrator.step_error', {
						orchestrator: @name,
						step: step[:name],
						error: error.message
					})
				end
			end
		end

		# Workflow definition using a DSL similar to Chi::Orchestrator::WorkflowDefinition
		class WorkflowDefinition
			attr_reader :name, :steps

			def initialize(name)
				@name = name
				@steps = []
				@on_error = nil
				@on_complete = nil
			end

			# Define a step in the workflow
			def step(name, agent:, action:, inputs: {}, outputs: {})
				@steps << {
					name: name,
					agent: agent.to_sym,
					action: action,
					inputs: inputs,
					outputs: outputs
				}
			end

			def on_error(&block)
				@on_error = block
			end

			def on_complete(&block)
				@on_complete = block
			end

			def error_handler = @on_error
			def completion_handler = @on_complete
		end

		# Workflow execution engine
		class WorkflowExecution
			def initialize(orchestrator, workflow, context)
				@orchestrator = orchestrator
				@workflow = workflow
				@context = context
			end

			def execute(hooks = {})
				results = { steps: [], context: {} }

				@workflow.steps.each do |step|
					# Fire before hooks
					hooks[:before_step]&.each { |h| h.call(step, @context) }

					begin
						agent = @orchestrator.agent(step[:agent])

						# Build inputs from context
						inputs = step[:inputs].transform_values { |src| extract_value(src) }

						# Enhance context with agent capabilities
						agent.enhance_context(@context) if agent.respond_to?(:enhance_context)

						# Execute the step
						step_result = if step[:action] == :process_flow && inputs[:flow_name]
							agent.process_flow(inputs[:flow_name], @context)
						elsif step[:action] == :process && inputs[:prompt]
							agent.process(inputs[:prompt], @context)
						else
							agent.send(step[:action], inputs, @context)
						end

						# Map outputs back to context
						step[:outputs].each do |source, dest|
							@context[dest] = step_result[source] if step_result.is_a?(Hash)
						end

						step_data = {
							name: step[:name],
							agent: step[:agent],
							action: step[:action],
							status: :success,
							result: step_result
						}
						results[:steps] << step_data

						# Fire after hooks
						hooks[:after_step]&.each { |h| h.call(step, step_data, @context) }

					rescue => e
						step_data = {
							name: step[:name],
							agent: step[:agent],
							action: step[:action],
							status: :error,
							error: e
						}
						results[:steps] << step_data

						# Fire error hooks
						hooks[:on_error]&.each { |h| h.call(step, e, @context) }

						# Try workflow error handler
						if @workflow.error_handler
							error_result = @workflow.error_handler.call(step, e, @context)
							next if error_result == :continue
						end

						# Default: abort
						results[:status] = :error
						results[:error] = e
						return results
					end
				end

				results[:status] = :complete
				results[:context] = @context.dup

				# Fire completion hooks
				hooks[:on_complete]&.each { |h| h.call(results, @context) }

				# Call workflow completion handler
				@workflow.completion_handler&.call(results, @context)

				results
			end

			private

			def extract_value(source)
				case source
				when Symbol then @context[source]
				when Proc then source.call(@context)
				else source
				end
			end
		end
	end
end
