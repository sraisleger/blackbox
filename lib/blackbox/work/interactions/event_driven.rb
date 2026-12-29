module Blackbox
	module Work
		module Interactions
			class EventDriven < Base

				attr_reader :event_rules, :event_subscriptions, :event_history

				def self.desc
					"An EventDriven Interaction inverts the typical control flow — agent actions are " \
					"triggered by system events rather than predetermined schedules or direct commands. " \
					"This reactive model allows for highly responsive systems that can adapt to changing " \
					"conditions in real-time. Ideal for monitoring systems, interrupt-driven workflows, " \
					"or environments where state changes unpredictably."
				end

				def initialize(workspace: nil, supervisor: nil, event_bus: nil, **options)
					super(workspace: workspace, supervisor: supervisor, **options.slice(:context))

					@event_rules = {}
					@event_subscriptions = {}
					@event_history = []
					@event_bus = event_bus || find_event_bus

					register_events
				end

				def start(initial_context = {})
					return false unless ready?

					@state = :active
					@started_at = Time.now

					connect_to_event_bus unless @event_bus.nil?
					update_agent_subscriptions

					context = {
						type: :event_driven,
						started_at: @started_at,
						supervisor: @supervisor,
						agents: @agents.keys,
						event_rules: @event_rules.keys
					}.merge(initial_context)

					publish_event(:interaction_started, context)
					true
				end

				def stop
					return false unless active?

					disconnect_from_event_bus

					publish_event(:interaction_stopped, {
						type: :event_driven,
						stopped_at: Time.now,
						duration: Time.now - (@started_at || Time.now),
						event_count: @event_history.size
					})

					@state = :completed
					@completed_at = Time.now
					true
				end

				def add_event_rule(event_pattern, handler = nil, &block)
					handler = block if block_given?
					return false unless handler.respond_to?(:call)

					@event_rules[event_pattern] = handler

					subscribe_to_event(event_pattern) if @event_bus && active?
					true
				end

				def remove_event_rule(event_pattern)
					return false unless @event_rules.key?(event_pattern)

					unsubscribe_from_event(event_pattern) if @event_bus && active?
					@event_rules.delete(event_pattern)
					true
				end

				def subscribe_agent_to_events(agent, event_patterns)
					agent_id = resolve_id(agent)
					return false unless @agents.key?(agent_id)

					@event_subscriptions[agent_id] ||= []

					Array(event_patterns).each do |pattern|
						@event_subscriptions[agent_id] << pattern unless @event_subscriptions[agent_id].include?(pattern)
					end

					notify_agent_of_subscriptions(agent_id) if active?
					true
				end

				def unsubscribe_agent_from_events(agent, event_patterns)
					agent_id = resolve_id(agent)
					return false unless @agents.key?(agent_id) && @event_subscriptions[agent_id]

					Array(event_patterns).each { |pattern| @event_subscriptions[agent_id].delete(pattern) }

					notify_agent_of_subscriptions(agent_id) if active?
					true
				end

				def trigger_event(event_type, payload = {}, metadata = {})
					event = {
						type: event_type,
						payload: payload,
						metadata: metadata.merge(timestamp: Time.now, source: :interaction)
					}

					process_event(event)
					@event_bus.publish(event_type.to_s, event) if active? && @event_bus&.respond_to?(:publish)
					true
				end

				def allows_agent_initiative? = false
				def requires_supervisor_approval? = false

				def call(pipeline_context = nil)
					return super(pipeline_context) if pipeline_context

					start
					self
				end

				private

				def register_events
					on(:agent_event_triggered) { |event| handle_agent_event(event) }
					on(:subscription_changed) { |event| handle_subscription_changed(event) }
				end

				def find_event_bus
					return @workspace.event_bus if @workspace&.respond_to?(:event_bus) && @workspace.event_bus
					return Vent::EventBus.new if defined?(Vent::EventBus)

					nil
				end

				def connect_to_event_bus
					return false unless @event_bus&.respond_to?(:subscribe)

					@event_rules.each_key { |pattern| subscribe_to_event(pattern) }
					true
				end

				def disconnect_from_event_bus
					return false unless @event_bus&.respond_to?(:unsubscribe)

					@event_subscriptions.values.flatten.uniq.each { |pattern| unsubscribe_from_event(pattern) }
					true
				end

				def subscribe_to_event(event_pattern)
					return false unless @event_bus&.respond_to?(:subscribe)

					@event_bus.subscribe(event_pattern.to_s) do |event|
						process_event(event.merge(pattern: event_pattern))
					end

					true
				end

				def unsubscribe_from_event(event_pattern)
					return false unless @event_bus&.respond_to?(:unsubscribe)

					subscription_id = "interaction_#{object_id}_#{event_pattern}"
					@event_bus.unsubscribe(subscription_id)
					true
				end

				def process_event(event)
					@event_history << event

					@event_rules.each do |pattern, handler|
						next unless pattern_matches?(pattern, event[:type])

						begin
							handler.call(event)
						rescue => e
							log_event(:error, "Error processing event rule #{pattern}", { event: event, error: e.message })
						end
					end

					distribute_event_to_agents(event)
					true
				end

				def pattern_matches?(pattern, event_type)
					return true if pattern == :* || pattern == '*'
					return true if pattern.to_s == event_type.to_s

					if pattern.to_s.end_with?('.*')
						prefix = pattern.to_s.chomp('.*')
						return event_type.to_s.start_with?(prefix)
					end

					false
				end

				def distribute_event_to_agents(event)
					@event_subscriptions.each do |agent_id, patterns|
						next unless patterns.any? { |pattern| pattern_matches?(pattern, event[:type]) }

						if (agent = get_agent(agent_id.to_s))&.respond_to?(:receive_message)
							agent.receive_message(
								from: "event_bus",
								content: event[:type].to_s,
								metadata: { event_type: :event_received, event: event }
							)
						end
					end
				end

				def update_agent_subscriptions
					@event_subscriptions.each_key { |agent_id| notify_agent_of_subscriptions(agent_id) }
				end

				def notify_agent_of_subscriptions(agent_id)
					return unless @agents[agent_id]

					subscriptions = @event_subscriptions[agent_id] || []
					if (agent = get_agent(agent_id.to_s))&.respond_to?(:receive_message)
						agent.receive_message(
							from: "system",
							content: "subscription_update",
							metadata: { event_type: :subscription_updated, subscriptions: subscriptions, timestamp: Time.now }
						)
					end
				end

				def handle_agent_event(event)
					event_type = event.dig(:data, :payload, :event_type)
					return true unless event_type

					trigger_event(
						event_type,
						event.dig(:data, :payload, :payload) || {},
						event.dig(:data, :payload, :metadata) || { source_agent: event.dig(:data, :agent_id) }
					)

					true
				end

				def handle_subscription_changed(event)
					agent_id = event.dig(:data, :agent_id)
					return false unless @agents[agent_id]

					payload = event.dig(:data, :payload) || {}
					patterns = payload[:patterns]

					if payload[:subscribe]
						subscribe_agent_to_events(agent_id, patterns)
					elsif payload[:unsubscribe]
						unsubscribe_agent_from_events(agent_id, patterns)
					end

					true
				end
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
