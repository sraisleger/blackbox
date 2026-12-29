module Blackbox
	module Work
		module Routers
			class ContinuousLoopRouter < BaseRouter

				# Router that maintains continuous communication loops between endpoints
				    def initialize(workspace, config = {})
				      super
				      @active_loops = {}
				      @loop_counters = {}
				      @tick_subscription = nil
				    end

				    def route_message(from:, to:, message:)
				      return failure(:unauthorized) unless can_communicate?(from: from, to: to)

				      loop_id = find_or_create_loop(from, to)
				      publish(Blackbox::Work::Events::MessageSent.new(from: from, to: to, message: message, loop_id: loop_id, sequence: next_sequence(loop_id)))
				      success(message: "Message routed in continuous loop")
				    end

				    def route_resource_request(agent:, resource:, request:)
				      return failure(:unauthorized) unless can_access_resource?(agent: agent, resource: resource)  
				      loop_id = find_or_create_loop(agent, resource)        
				      publish(Blackbox::Work::Events::ResourceRequested.new(agent: agent, resource: resource, request: request, loop_id: loop_id, sequence: next_sequence(loop_id)))
				      success(message: "Resource request added to continuous loop")
				    end

				    def route_task(task:, agent:, supervisor:)
				      return failure(:unauthorized) unless supervisor.can_assign_to?(agent)

				      loop_id = find_or_create_loop(supervisor, agent)

				      publish(Blackbox::Work::Events::TaskAssigned.new( task: task, agent: agent, supervisor: supervisor, loop_id: loop_id, sequence: next_sequence(loop_id)))
				      success(message: "Task assignment added to continuous loop")
				    end

				    def start_tick_driven_loop!
				      return if @tick_subscription
				      @tick_subscription = Blackbox::EventBus.subscribe("wired.tick.*") do |event|
				        process_tick(event)
				      end
				    end

				    def stop_tick_driven_loop!
				      @tick_subscription = nil
				    end

				    private

				    def process_tick(event)
				      return if @active_loops.empty?

				      data = event.data || {}
				      scale = data[:scale]&.to_sym || :realtime

				      @active_loops.each_value do |loop_id|
				        Blackbox::EventBus.publish("work.tick_processed", {
				          loop_id: loop_id,
				          tick: @loop_counters[loop_id] || 0,
				          scale: scale,
				          clock_source: data[:clock_source]
				        })
				      end
				    rescue => e
				      warn "[ContinuousLoopRouter] tick error: #{e.message}" if ENV["BLACKBOX_DEBUG"]
				    end

				    def find_or_create_loop(endpoint1, endpoint2)
				      key = loop_key(endpoint1, endpoint2)
				      @active_loops[key] ||= SecureRandom.uuid
				    end

				    def next_sequence(loop_id)
				      @loop_counters[loop_id] ||= 0
				      @loop_counters[loop_id] += 1
				    end

				    def loop_key(endpoint1, endpoint2)
				      [endpoint1.id, endpoint2.id].sort.join("-")
				    end

				    def default_config
				      super.merge(max_loops: 100, loop_timeout: 300, sequence_wrap: 1000)
				    end
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
