module Blackbox
	module Work
		class Pipeline

			attr_reader :name, :steps

			def initialize(name = :default, **options)
				@name = name
				@options = options
				@steps = []
				@error_handler = options[:on_error]
				@event_bus = options[:event_bus]
			end

			# Add a workspace step to the pipeline
			def use(workspace, **options)
				workspace = coerce_workspace(workspace)
				@steps << { workspace: workspace, options: options }
				self
			end

			# Add a conditional workspace step
			def use_when(condition, workspace, **options)
				workspace = coerce_workspace(workspace)
				@steps << { workspace: workspace, options: options, condition: condition }
				self
			end

			# Execute the pipeline
			def call(context)
				context = ensure_pipeline_context(context)
				context[:_pipeline] = context[:_pipeline].merge(total: @steps.size) if context[:_pipeline]

				emit(:pipeline_started, { name: @name, steps: @steps.size })

				final_status = :ok
				final_response = {}

				@steps.each_with_index do |step, index|
					# Check condition if present
					if step[:condition]
						unless step[:condition].call(context)
							emit(:step_skipped, { name: step[:workspace].name, index: index, reason: :condition_not_met })
							next
						end
					end

					# Apply context protection mode if specified
					workspace_context = apply_context_mode(context, step[:options][:context_mode])

					emit(:step_started, { name: step[:workspace].name, index: index })

					status, response, workspace_context = step[:workspace].call(workspace_context)

					# Merge workspace context changes back to pipeline context
					context = merge_context_back(context, workspace_context, step[:options][:context_mode])

					emit(:step_completed, {
						name: step[:workspace].name,
						index: index,
						status: status,
						duration: response[:duration]
					})

					# Short-circuit on non-:ok status
					unless status == :ok
						final_status = status
						final_response = response
						emit(:pipeline_short_circuited, { name: @name, at_step: index, status: status })
						break
					end

					final_response = response
				end

				context.complete! if context.respond_to?(:complete!)
				emit(:pipeline_completed, { name: @name, status: final_status })

				[final_status, final_response, context]
			rescue => e
				handle_pipeline_error(e, context)
			end

			# Pipeline composition
			def >>(other)
				combined = Pipeline.new(:"#{@name}>>#{other.name}")
				@steps.each { |step| combined.steps << step }
				other.steps.each { |step| combined.steps << step }
				combined
			end

			def to_s
				step_names = @steps.map { |s| s[:workspace].name }.join(' >> ')
				"#<Pipeline #{@name}: #{step_names}>"
			end

			def inspect
				to_s
			end

			private

			def coerce_workspace(workspace)
				case workspace
				when Spaces::Base then workspace
				when Proc then Spaces::Lambda.new(:inline, callable: workspace)
				when Symbol then resolve_workspace(workspace)
				else
					if workspace.respond_to?(:call)
						Spaces::Lambda.new(:callable, callable: workspace)
					else
						raise ArgumentError, "Cannot coerce #{workspace.class} into a workspace"
					end
				end
			end

			def resolve_workspace(name)
				# Future: use Reg registry to resolve workspace by name
				raise ArgumentError, "Cannot resolve workspace by symbol yet: #{name.inspect}"
			end

			def ensure_pipeline_context(context)
				return context if context.is_a?(PipelineContext)

				case context
				when Hash then PipelineContext.build(context)
				when Ops::Context then PipelineContext.new(context.to_h)
				else
					raise ArgumentError, "Cannot build pipeline context from #{context.class}"
				end
			end

			def apply_context_mode(context, mode)
				case mode
				when :append_only then context.protected_view
				when :frozen then context.frozen_snapshot
				when nil then context
				else
					raise ArgumentError, "Unknown context mode: #{mode.inspect}"
				end
			end

			def merge_context_back(pipeline_ctx, workspace_ctx, mode)
				# For append_only modes, merge new keys back into the pipeline context
				if mode == :append_only && workspace_ctx.respond_to?(:to_h)
					new_values = workspace_ctx.to_h.reject { |k, _| pipeline_ctx.to_h.key?(k) }
					pipeline_ctx.merge!(new_values) unless new_values.empty?
				end

				# For standard mode, the workspace already modified the shared context
				pipeline_ctx
			end

			def handle_pipeline_error(error, context)
				emit(:pipeline_error, { name: @name, error: error.message })

				if @error_handler
					@error_handler.call(error, context)
				else
					[:error, { error: error.message, error_class: error.class.name }, context]
				end
			end

			def emit(event_type, payload)
				return unless @event_bus

				@event_bus.publish("work.pipeline.#{event_type}", payload.merge(pipeline: @name))
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
