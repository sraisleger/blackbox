module Blackbox
	module Work
		module Interfaces
			class TaskPool < Interface



				def description
				<<~DESC 
				This interface is for working with the workspace task pool.
				You can:
				- List available tasks
				- Assign tasks to yourself
				- Return tasks when you're done
				- Complete tasks when you've finished
				DESC
				end 	

				def available_tasks
				    return [] unless active?
				      @pool.tasks_for_agent(@agent)
				    end

				    def assign_task(task_id)
				      return false unless active?
				      task = @pool.find_task(task_id)
				      return false unless task && task.assignable_to?(@agent)

				      if @pool.assign_task(task, @agent)
				        publish_event(:task_assigned, { task_id: task_id })
				        true
				      else
				        false
				      end
				    end

				    def return_task(task_id, reason = nil)
				      return false unless active?
				      task = @pool.find_task(task_id)
				      return false unless task && task.assigned_to?(@agent)

				      if @pool.return_task(task, reason)
				        publish_event(:task_returned, { task_id: task_id, reason: reason })
				        true
				      else
				        false
				      end
				    end

				    def complete_task(task_id, result)
				      return false unless active?
				      task = @pool.find_task(task_id)
				      return false unless task && task.assigned_to?(@agent)

				      if @pool.complete_task(task, result)
				        publish_event(:task_completed, { task_id: task_id, result: result })
				        true
				      else
				        false
				      end
				    end

				    protected

				    def setup
				      @pool = @workspace.task_pool
				    end

				    private

				    def handle_task_update(event)
				      case event.type
				      when :task_added
				        notify_if_qualified(event.payload[:task])
				      when :task_removed
				        # Handle task removal if needed
				      end
				    end

				    def notify_if_qualified(task)
				      if task.qualifies?(@agent)
				        publish_event(:task_available, { task_id: task.id })
				      end
				    end
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
