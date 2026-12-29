module Blackbox
	module Work
		module Spaces
			class Standard < Base

				attr_reader :id, :router, :workstations, :resources, :interaction

				# Class-level configuration (Dry::Configurable if available, direct attrs otherwise)
				DEFAULT_TIMEOUT = 30
				MAX_CONCURRENT_TASKS = 10

				def initialize(id: SecureRandom.uuid, router: nil, **options)
					@id = id
					@router = router
					@workstations = {}
					@resources = options[:resources]
					@interaction = nil
					@roster = []
					@options = options

					setup_event_handlers

					super(options[:name] || @id.to_sym, **options.except(:name, :resources))
				end

				# --- Pipeline contract (Blackbox::Work::Spaces::Base) ---

				def call(context)
					# Accept a bare PipelineContext or upgrade a hash
					unless context.respond_to?(:[]) && context.respond_to?(:[]=)
						raise ArgumentError, "Standard workspace expects a context object, got #{context.class}"
					end

					started_at = Process.clock_gettime(Process::CLOCK_MONOTONIC)

					# Pre-interaction hook
					pre_result = run_pre(context)
					return pre_result if pre_result&.first == :error

					# Core interaction phase
					status, response, context = run_core(context)

					# Post-interaction hook
					run_post(context)

					duration = Process.clock_gettime(Process::CLOCK_MONOTONIC) - started_at

					context.advance!(@name, status, duration) if context.respond_to?(:advance!)

					[status, response.merge(workspace_id: @id), context]
				rescue => e
					[:error, { error: e.message, workspace_id: @id }, context]
				end

				# --- Workstation management ---

				def create_workstation(agent)
					return @workstations[agent.id] if @workstations[agent.id]

					workstation = Workstation.new(agent, workspace: self)
					@workstations[agent.id] = workstation

					publish_event(:workstation_created, { agent_id: agent.id, workstation_id: workstation.object_id })
					workstation
				end

				def remove_workstation(agent_id)
					workstation = @workstations[agent_id]
					return false unless workstation

					workstation.close
					@workstations.delete(agent_id)

					publish_event(:workstation_removed, { agent_id: agent_id })
					true
				end

				def get_workstation(agent_id)
					@workstations[agent_id]
				end

				def active_workstations
					@workstations.values.select(&:active?)
				end

				# --- Resource management ---

				def allocate_resource(agent_id, resource_type, options = {})
					workstation = get_workstation(agent_id)
					return nil unless workstation&.active?

					resource = @resources&.allocate(resource_type, options)

					publish_event(:resource_allocated, { agent_id: agent_id, resource_type: resource_type }) if resource
					resource
				end

				def reallocate_resource(agent_id, resource)
					workstation = get_workstation(agent_id)
					return false unless workstation&.active?

					if @resources&.deallocate(resource)
						publish_event(:resource_deallocated, { agent_id: agent_id, resource_type: resource.type })
						true
					else
						false
					end
				end

				# --- Broadcast ---

				def broadcast_message(message, exclude_agents: [])
					@workstations.each do |agent_id, workstation|
						next if exclude_agents.include?(agent_id)
						next unless workstation.active?

						workstation.receive_message(message)
					end
				end

				# --- Interaction lifecycle (standalone mode) ---

				def pre
					return unless @interaction || @workstations.any?

					@interaction ||= Interactions::Collaborative.new(supervisor: nil, workspace: self)

					@roster.each do |agent|
						workstation = create_workstation(agent)
						@interaction.add_agent(agent)
					end
				end

				def run
					@interaction&.call
					self
				end

				def post
					# Cleanup — override in subclasses for custom teardown
				end

				# --- Router delegation ---

				def load_router(new_router)
					@router = new_router
					self
				end

				def import(*tasks)
					# Push tasks into the workspace task pool (if configured)
					Blackbox::Work::TaskPool << tasks if defined?(Blackbox::Work::TaskPool)
					self
				end

				def to_h
					{
						id: @id,
						workstations: @workstations.count,
						active_workstations: active_workstations.count,
						interaction: @interaction&.to_h,
						options: @options
					}
				end

				private

				def run_pre(context)
					nil # Hook for subclasses / before-filters
				end

				def run_core(context)
					if @interaction
						status, response, context = @interaction.call(context)
					else
						status = :ok
						response = { ran: false, reason: :no_interaction_configured }
					end

					[status, response || {}, context]
				end

				def run_post(context)
					nil # Hook for subclasses / after-filters
				end

				def setup_event_handlers
					@event_handlers = {
						workstation_created: nil,
						workstation_removed: nil,
						resource_allocated: nil,
						resource_reallocated: nil
					}
				end

				def publish_event(type, payload)
					if @router.respond_to?(:publish)
						@router.publish(type, payload.merge(workspace_id: @id))
					elsif defined?(Blackbox::EventBus)
						Blackbox::EventBus.publish("work.workspace.#{type}", payload.merge(workspace_id: @id))
					end
				end
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
