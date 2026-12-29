module Blackbox
	module Work
		module Interactions
			module Roles
				module Worker


					# Worker role for interactions
					# This role provides task handling capabilities for agents
					# assigned to perform specific work within an interaction

					# Lifecycle hooks
					def on_interaction_start(interaction)
						# Initialize worker state
						@work_context = interaction
						@work_state = {
							assigned_tasks: [],
							completed_tasks: [],
							current_task: nil,
							work_log: []
						}

						# Register as active worker
						publish_work_event(:worker_started)
					end

					def on_interaction_end(interaction)
						# Finalize any pending work
						if @work_state[:current_task]
							abandon_task(@work_state[:current_task][:id], reason: "Interaction ended")
						end

						publish_work_event(:worker_stopped, 
							completed_tasks: @work_state[:completed_tasks].size,
							pending_tasks: @work_state[:assigned_tasks].size
						)

						@work_context = nil
						@work_state = nil
					end

					# Core worker methods
					def accept_task(task)
						return false unless @work_context

						task_id = task.is_a?(Hash) ? task[:id] : task.respond_to?(:id) ? task.id : nil
						return false unless task_id

						# Convert task to standardized format if needed
						task_data = standardize_task(task)

						# Add to assigned tasks if not already there
						unless @work_state[:assigned_tasks].any? { |t| t[:id] == task_id }
							@work_state[:assigned_tasks] << task_data

							publish_work_event(:task_accepted, task_id: task_id)

							# Log the assignment
							log_work_event("Accepted task: #{task_data[:title]}")
						end

						true
					end

					def start_task(task_id)
						# Find the task from assigned tasks
						task = @work_state[:assigned_tasks].find { |t| t[:id] == task_id }
						return false unless task

						# Check if already working on a task
						if @work_state[:current_task]
							return false # Already working on a task
						end

						# Set as current task
						@work_state[:current_task] = task
						@work_state[:assigned_tasks].delete(task)

						# Update task state
						task[:started_at] = Time.now
						task[:status] = :in_progress

						publish_work_event(:task_started, task_id: task_id)

						# Log the start
						log_work_event("Started task: #{task[:title]}")

						true
					end

					def complete_task(task_id, result = nil)
						# Only complete if it's the current task or in assigned tasks
						task = if @work_state[:current_task] && @work_state[:current_task][:id] == task_id
							@work_state[:current_task]
						else
							@work_state[:assigned_tasks].find { |t| t[:id] == task_id }
						end

						return false unless task

						# Update task state
						task[:completed_at] = Time.now
						task[:status] = :completed
						task[:result] = result if result

						# Move to completed tasks
						@work_state[:completed_tasks] << task

						# Clear current task if it was the current one
						if @work_state[:current_task] && @work_state[:current_task][:id] == task_id
							@work_state[:current_task] = nil
						else
							@work_state[:assigned_tasks].delete(task)
						end

						publish_work_event(:task_completed, 
							task_id: task_id,
							has_result: !result.nil?
						)

						# Log the completion
						log_work_event("Completed task: #{task[:title]}")

						true
					end

					def abandon_task(task_id, reason: nil)
						# Only abandon if it's the current task or in assigned tasks
						task = if @work_state[:current_task] && @work_state[:current_task][:id] == task_id
							@work_state[:current_task]
						else
							@work_state[:assigned_tasks].find { |t| t[:id] == task_id }
						end

						return false unless task

						# Update task state
						task[:abandoned_at] = Time.now
						task[:status] = :abandoned
						task[:abandon_reason] = reason if reason

						# Move back to assigned tasks if it was current
						if @work_state[:current_task] && @work_state[:current_task][:id] == task_id
							@work_state[:assigned_tasks] << task
							@work_state[:current_task] = nil
						end

						publish_work_event(:task_abandoned, 
							task_id: task_id,
							reason: reason
						)

						# Log the abandonment
						log_work_event("Abandoned task: #{task[:title]}#{reason ? " - Reason: #{reason}" : ''}")

						true
					end

					def update_task_progress(task_id, progress, notes = nil)
						# Only update if it's the current task or in assigned tasks
						task = if @work_state[:current_task] && @work_state[:current_task][:id] == task_id
							@work_state[:current_task]
						else
							@work_state[:assigned_tasks].find { |t| t[:id] == task_id }
						end

						return false unless task

						# Update progress
						task[:progress] = progress
						task[:progress_updated_at] = Time.now
						task[:progress_notes] = notes if notes

						publish_work_event(:task_progress_updated, 
							task_id: task_id,
							progress: progress
						)

						# Log the progress update
						log_work_event("Updated task progress: #{task[:title]} - #{progress}%#{notes ? " - #{notes}" : ''}")

						true
					end

					def get_current_task
						@work_state[:current_task]
					end

					def get_assigned_tasks
						@work_state[:assigned_tasks]
					end

					def get_completed_tasks
						@work_state[:completed_tasks]
					end

					def get_task(task_id)
						if @work_state[:current_task] && @work_state[:current_task][:id] == task_id
							@work_state[:current_task]
						elsif task = @work_state[:assigned_tasks].find { |t| t[:id] == task_id }
							task
						else
							@work_state[:completed_tasks].find { |t| t[:id] == task_id }
						end
					end

					def get_work_log
						@work_state[:work_log]
					end

					def log_work_event(message)
						@work_state[:work_log] << {
							timestamp: Time.now,
							message: message,
							agent_id: respond_to?(:id) ? id : to_s
						}
					end

					private

					def standardize_task(task)
						if task.is_a?(Hash)
							# Already a hash, ensure it has all required fields
							{
								id: task[:id] || SecureRandom.uuid,
								title: task[:title] || "Untitled Task",
								description: task[:description] || "",
								status: task[:status] || :pending,
								priority: task[:priority] || :normal,
								assigned_at: Time.now,
								deadline: task[:deadline],
								assigned_by: task[:assigned_by],
								metadata: task[:metadata] || {},
								progress: 0
							}
						else
							# Convert object to hash
							{
								id: task.respond_to?(:id) ? task.id : SecureRandom.uuid,
								title: task.respond_to?(:title) ? task.title : "Untitled Task",
								description: task.respond_to?(:description) ? task.description : "",
								status: :pending,
								priority: task.respond_to?(:priority) ? task.priority : :normal,
								assigned_at: Time.now,
								deadline: task.respond_to?(:deadline) ? task.deadline : nil,
								assigned_by: task.respond_to?(:assigned_by) ? task.assigned_by : nil,
								metadata: task.respond_to?(:metadata) ? task.metadata : {},
								progress: 0
							}
						end
					end

					def publish_work_event(event_type, data = {})
						return unless @work_context

						@work_context.publish_event("work.#{event_type}", data.merge(
							worker_id: respond_to?(:id) ? id : to_s
						))
					end
				end
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
