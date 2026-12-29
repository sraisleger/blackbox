module Blackbox
	module Work
		module Interactions
			class Base

				VALID_STATES = %i[initialized active paused completed failed].freeze

				attr_reader :workspace, :supervisor, :context, :state, :agents,
				            :started_at, :completed_at

				def initialize(workspace:, supervisor: nil, context: {})
					@workspace = workspace
					@supervisor = supervisor
					@context = context.is_a?(Hash) ? context.dup : context.to_h
					@agents = {}
					@event_handlers = {}
					@state = :initialized
					@id = SecureRandom.uuid
					@started_at = nil
					@completed_at = nil
				end

				def id
					@id
				end

				# Pipeline contract — wraps the interaction run as a workspace step
				def call(pipeline_context)
					start unless active?

					result = run_interaction(pipeline_context)

					[:ok, { interaction_id: @id, result: result }, pipeline_context]
				rescue => e
					[:error, { error: e.message, interaction_id: @id }, pipeline_context]
				end

				# Lifecycle controls
				def start
					return false unless @state == :initialized

					@state = :active
					@started_at = Time.now
					publish_event(:interaction_started, { id: @id, type: interaction_type })
					true
				end

				def pause
					return false unless @state == :active

					@state = :paused
					publish_event(:interaction_paused, { id: @id })
					true
				end

				def resume
					return false unless @state == :paused

					@state = :active
					publish_event(:interaction_resumed, { id: @id })
					true
				end

				def stop
					return false unless %i[active paused].include?(@state)

					@state = :completed
					@completed_at = Time.now
					publish_event(:interaction_stopped, { id: @id, duration: duration })
					true
				end

				def fail!(reason = nil)
					@state = :failed
					@completed_at = Time.now
					publish_event(:interaction_failed, { id: @id, reason: reason })
				end

				# State query methods
				def initialized? = @state == :initialized
				def active? = @state == :active
				def paused? = @state == :paused
				def completed? = @state == :completed
				def failed? = @state == :failed
				def finished? = %i[completed failed].include?(@state)

				def ready?
					@state == :initialized && @agents.any?
				end

				def duration
					return nil unless @started_at

					((@completed_at || Time.now) - @started_at).round(3)
				end

				# Agent management
				def add_agent(agent, role = nil)
					return unless agent

					agent_id = resolve_id(agent)
					@agents[agent_id] = { agent: agent, role: role, joined_at: Time.now }
					publish_event(:agent_joined, { agent_id: agent_id, role: role&.to_s })
					agent
				end

				def remove_agent(agent)
					agent_id = resolve_id(agent)
					entry = @agents.delete(agent_id)
					publish_event(:agent_left, { agent_id: agent_id }) if entry
					!entry.nil?
				end

				def get_agent(agent_id)
					agent_id = agent_id.to_s
					@agents[agent_id]&.fetch(:agent)
				end

				def agent_ids
					@agents.keys
				end

				def agent_count
					@agents.size
				end

				# Messaging — routes through workspace router if available
				def handle_message(from:, to:, content:, metadata: {})
					message = {
						from: from.to_s,
						to: to.to_s,
						content: content,
						metadata: metadata.merge(interaction_id: @id),
						sent_at: Time.now
					}

					if @workspace.respond_to?(:router) && @workspace.router.respond_to?(:route_message)
						@workspace.router.route_message(**message.slice(:from, :to, :message))
					else
						# Direct delivery fallback
					target = get_agent(to.to_s)
					target.receive_message(from: message[:from], content: message[:content], metadata: message[:metadata]) if target.respond_to?(:receive_message)
					end

					publish_event(:message_routed, { from: message[:from], to: message[:to] })
					message
				end

				def broadcast_message(content, metadata = {})
					sender_id = resolve_id(@supervisor) if @supervisor

					@agents.each_key do |agent_id|
						next if agent_id == sender_id

						handle_message(
							from: sender_id || :interaction,
							to: agent_id,
							content: content,
							metadata: metadata.merge(broadcast: true)
						)
					end

					true
				end

				# Supervisor notification helper
				def notify_supervisor(event_type, data = {})
					return false unless @supervisor
					return false unless @supervisor.respond_to?(:receive_message)

					@supervisor.receive_message(
						from: @id,
						content: event_type.to_s,
						metadata: { event_type: event_type, data: data }
					)
				end

				# Event pub/sub
				def on(event_type, &block)
					@event_handlers[event_type.to_sym] ||= []
					@event_handlers[event_type.to_sym] << block
				end

				def publish_event(event_type, payload = {})
					# Fire local handlers first
					handlers = @event_handlers[event_type.to_sym] || []
					handlers.each { |h| h.call({ type: event_type, data: payload, interaction_id: @id }) }

					# Delegate to EventBus if available
					Blackbox::EventBus.publish(
						"work.interaction.#{event_type}",
						payload.merge(interaction_id: @id, interaction_type: interaction_type)
					) if defined?(Blackbox::EventBus)
				end

				# Interaction type identifier — subclasses can override
				def interaction_type
					self.class.name.split('::').last
						.gsub(/([A-Z])/, '_\1')
						.downcase
						.delete_prefix('_')
						.delete_suffix('_interaction')
						.to_sym
				end

				# Class-level description — subclasses should override
				def self.desc
					"A base interaction type"
				end

				def to_h
					{
						id: @id,
						type: interaction_type,
						state: @state,
						agent_count: agent_count,
						started_at: @started_at,
						completed_at: @completed_at,
						duration: duration
					}
				end

				def inspect
					"#<#{self.class.name} id=#{@id} state=#{@state} agents=#{agent_count}>"
				end

				# Convenience: log via EventBus or STDERR
				def log_event(level, message, data = {})
					payload = { level: level, message: message, data: data, interaction_id: @id }
					Blackbox::EventBus.publish("work.interaction.log", payload) if defined?(Blackbox::EventBus)
				rescue
					$stderr.puts "[#{level.upcase}] #{message}" if [:warn, :error].include?(level)
				end

				private

				# Subclasses override this to implement their core logic
				def run_interaction(pipeline_context)
					{}
				end

				def resolve_id(entity)
					entity.respond_to?(:id) ? entity.id.to_s : entity.to_s
				end
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
