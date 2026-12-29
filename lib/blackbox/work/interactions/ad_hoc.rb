module Blackbox
	module Work
		module Interactions
			class AdHoc < Base

				attr_reader :guidelines, :constraints

				def self.desc
					"An AdHoc Interaction is a minimal-structure interaction type designed for exploratory " \
					"or self-directed activities where rigid protocols are unnecessary or counter-productive. " \
					"Agents operate with high autonomy, guided only by loose guidelines and constraints."
				end

				def initialize(workspace: nil, supervisor: nil, guidelines: {}, constraints: {}, **options)
					super(workspace: workspace, supervisor: supervisor, **options.slice(:context))

					@guidelines = guidelines || {}
					@constraints = constraints || {}

					register_event_handlers
				end

				def start(initial_context = {})
					return false unless ready? || @agents.empty?

					@state = :active
					@started_at = Time.now

					distribute_guidelines

					context = {
						type: :ad_hoc,
						started_at: @started_at,
						supervisor: @supervisor,
						agents: @agents.keys,
						guidelines: @guidelines,
						constraints: @constraints
					}.merge(initial_context)

					publish_event(:interaction_started, context)
					true
				end

				def stop
					return false unless active?

					publish_event(:interaction_stopped, {
						type: :ad_hoc,
						stopped_at: Time.now,
						duration: duration
					})
					@state = :completed
					@completed_at = Time.now
					true
				end

				# Guideline management (live updates distributed when active)
				def add_guideline(key, value)
					@guidelines[key] = value
					distribute_guidelines if active?
					true
				end

				def remove_guideline(key)
					return false unless @guidelines.key?(key)

					@guidelines.delete(key)
					distribute_guidelines if active?
					true
				end

				# Constraint management (live updates distributed when active)
				def add_constraint(key, value)
					@constraints[key] = value
					distribute_constraints if active?
					true
				end

				def remove_constraint(key)
					return false unless @constraints.key?(key)

					@constraints.delete(key)
					distribute_constraints if active?
					true
				end

				# AdHoc always allows agent initiative and never requires supervisor approval
				def allow_agent_initiative? = true
				def requires_supervisor_approval? = false

				def call(pipeline_context = nil)
					return super(pipeline_context) if pipeline_context

					start
					self
				end

				private

				def distribute_guidelines
					return unless active?

					broadcast_message({ type: :guidelines, content: @guidelines, timestamp: Time.now })
				end

				def distribute_constraints
					return unless active?

					broadcast_message({ type: :constraints, content: @constraints, timestamp: Time.now })
				end

				def register_event_handlers
					@event_handlers[:agent_initiative] = [method(:handle_agent_initiative)]
					@event_handlers[:guideline_violation] = [method(:handle_guideline_violation)]
					@event_handlers[:constraint_violation] = [method(:handle_constraint_violation)]
				end

				def handle_agent_initiative(event)
					log_event(:info, "Agent initiative accepted", event)
					notify_supervisor(:agent_initiative, event)
					true
				end

				def handle_guideline_violation(event)
					log_event(:warn, "Guideline violation detected", event)
					notify_supervisor(:guideline_violation, event)
					true
				end

				def handle_constraint_violation(event)
					log_event(:error, "Constraint violation detected", event)
					notify_supervisor(:constraint_violation, event)

					if event.dig(:data, :metadata, :critical) == true
						pause
						notify_supervisor(:interaction_paused, { reason: :critical_constraint_violation, event: event })
					end

					true
				end
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
