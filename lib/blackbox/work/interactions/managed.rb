module Blackbox
	module Work
		module Interactions
			class Managed < Base

				attr_reader :manager, :workers

				def self.desc
					"A Managed Interaction is a variation of supervision where the manager acts more as a " \
					"facilitator and resource provider than a strict authority. While the manager retains " \
					"responsibility for the outcome, their primary role is to support the workers, remove " \
					"blockers, and ensure they have what they need to succeed."
				end

				def initialize(manager:, workspace:, context: {})
					super(supervisor: manager, workspace: workspace, context: context)

					@manager = manager
					@workers = []

					add_agent(manager, :manager)

					@context[:interaction_type] = :managed
					@context[:manager_id] = resolve_id(manager)
					@context[:worker_ids] = []

					setup_event_listeners
				end

				def add_worker(worker)
					worker_id = resolve_id(worker)

					add_agent(worker, :worker)
					@workers << worker unless @workers.include?(worker)
					@context[:worker_ids] << worker_id unless @context[:worker_ids].include?(worker_id)

					manager.monitor_agent(worker) if manager.respond_to?(:monitor_agent)

					publish_event(:worker_added, { worker_id: worker_id })
					worker
				end

				def remove_worker(worker)
					worker_id = resolve_id(worker)

					manager.stop_monitoring_agent(worker) if manager.respond_to?(:stop_monitoring_agent)
					@workers.delete(worker)
					@context[:worker_ids].delete(worker_id)
					remove_agent(worker)

					publish_event(:worker_removed, { worker_id: worker_id })
					true
				end

				def assign_task(worker, task)
					return false unless @workers.include?(worker)
					return false unless worker.respond_to?(:accept_task)

					manager_id = resolve_id(@manager)

					task_data = case task
					when String
						{ id: SecureRandom.uuid, title: task, description: task, assigned_by: manager_id, status: :pending }
					when Hash
						task.key?(:id) ? task : task.merge(id: SecureRandom.uuid, assigned_by: manager_id)
					else
						{ id: SecureRandom.uuid, task: task, assigned_by: manager_id, status: :pending }
					end

					result = worker.accept_task(task_data)

					if result
						publish_event(:task_assigned, {
							worker_id: resolve_id(worker),
							task_id: task_data[:id]
						})
					end

					result
				end

				def broadcast_message(message, metadata = {})
					manager_id = resolve_id(@manager)

					@workers.each do |worker|
						next unless worker.respond_to?(:receive_message)

						handle_message(
							from: manager_id,
							to: resolve_id(worker),
							content: message,
							metadata: metadata.merge(broadcast: true)
						)
					end

					true
				end

				def get_all_work_logs
					@workers.each_with_object({}) do |worker, logs|
						next unless worker.respond_to?(:get_work_log)

						logs[resolve_id(worker)] = worker.get_work_log
					end
				end

				def get_all_tasks
					tasks = { pending: [], in_progress: [], completed: [] }

					@workers.each do |worker|
						next unless worker.respond_to?(:get_assigned_tasks) &&
						            worker.respond_to?(:get_current_task) &&
						            worker.respond_to?(:get_completed_tasks)

						worker_id = resolve_id(worker)

						worker.get_assigned_tasks.each { |t| tasks[:pending] << t.merge(worker_id: worker_id) }

						if (current = worker.get_current_task)
							tasks[:in_progress] << current.merge(worker_id: worker_id)
						end

						worker.get_completed_tasks.each { |t| tasks[:completed] << t.merge(worker_id: worker_id) }
					end

					tasks
				end

				def call(pipeline_context = nil)
					return super(pipeline_context) if pipeline_context

					start
					self
				end

				private

				def setup_event_listeners
					on(:work_task_completed) do |event_data|
						task_id = event_data[:data][:task_id]
						worker_id = event_data[:data][:worker_id]

						if @manager.respond_to?(:receive_message)
							@manager.receive_message(
								from: worker_id,
								content: "Task #{task_id} has been completed",
								metadata: { event_type: :task_completed, task_id: task_id }
							)
						end
					end

					on(:work_task_progress_updated) do |event_data|
						task_id = event_data[:data][:task_id]
						worker_id = event_data[:data][:worker_id]
						progress = event_data[:data][:progress]

						if progress.to_i % 25 == 0 && @manager.respond_to?(:receive_message)
							@manager.receive_message(
								from: worker_id,
								content: "Task #{task_id} progress: #{progress}%",
								metadata: { event_type: :task_progress, task_id: task_id, progress: progress }
							)
						end
					end
				end
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
