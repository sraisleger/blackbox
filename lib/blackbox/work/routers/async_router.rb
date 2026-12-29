module Blackbox
	module Work
		module Routers
			class AsyncRouter < BaseRouter


				def initialize(workspace, config = {})
				  super
				  @message_queue = Queue.new
				  @resource_queue = Queue.new
				  @task_queue = Queue.new
				  start_worker_threads
				end

				def route_message(from:, to:, message:)
				  return failure(:unauthorized) unless can_communicate?(from: from, to: to)

				  @message_queue << {
				    event: Blackbox::Work::Events::MessageSentEvent.new(
				      from: from,
				      to: to,
				      message: message,
				      async: true
				    ),
				    attempts: 0,
				    created_at: Time.current
				  }

				  success(message: "Message queued for async delivery")
				end

				def route_resource_request(agent:, resource:, request:)
				  return failure(:unauthorized) unless can_access_resource?(agent: agent, resource: resource)

				  @resource_queue << {
				    event: Blackbox::Work::Events::ResourceRequestedEvent.new(
				      agent: agent,
				      resource: resource,
				      request: request,
				      async: true
				    ),
				    attempts: 0,
				    created_at: Time.current
				  }

				  success(message: "Resource request queued for async processing")
				end

				def route_task(task:, agent:, supervisor:)
				  return failure(:unauthorized) unless supervisor.can_assign_to?(agent)

				  @task_queue << {
				    event: Blackbox::Work::Events::TaskAssignedEvent.new(
				      task: task,
				      agent: agent,
				      supervisor: supervisor,
				      async: true
				    ),
				    attempts: 0,
				    created_at: Time.current
				  }

				  success(message: "Task assignment queued for async delivery")
				end

				private

				def start_worker_threads
				  @workers = []
				  @workers << Thread.new { process_message_queue }
				  @workers << Thread.new { process_resource_queue }
				  @workers << Thread.new { process_task_queue }

				  at_exit { stop_worker_threads }
				end

				def stop_worker_threads
				  @workers.each(&:exit)
				end

				def process_message_queue
				  loop do
				    item = @message_queue.pop
				    process_queued_item(item) { |event| publish(event) }
				  end
				end

				def process_resource_queue
				  loop do
				    item = @resource_queue.pop
				    process_queued_item(item) { |event| publish(event) }
				  end
				end

				def process_task_queue
				  loop do
				    item = @task_queue.pop
				    process_queued_item(item) { |event| publish(event) }
				  end
				end

				def process_queued_item(item)
				  return if item[:attempts] >= @config[:retry_attempts]
				  return if Time.current - item[:created_at] > @config[:timeout]

				  begin
				    yield item[:event]
				  rescue => e
				    item[:attempts] += 1
				    log_event(:processing_error, { error: e.message, item: item })
				    sleep(backoff_delay(item[:attempts]))
				    retry
				  end
				end

				def backoff_delay(attempt)
				  [2 ** attempt, 30].min # Exponential backoff capped at 30 seconds
				end

				def default_config
				  super.merge(
				    worker_threads: 3,
				    queue_size: 1000,
				    dead_letter_queue: true
				  )
				end
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
