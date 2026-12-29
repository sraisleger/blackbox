module Blackbox
	module Wired
		class EventBridge

			# Map of Blackbox event patterns to Wired event type prefixes.
			# Events matching these patterns are forwarded to EventStore.
			EVENT_MAP = {
			  'agent.*'           => 'blackbox.agent',
			  'workspace.*'       => 'blackbox.workspace',
			  'session.*'         => 'blackbox.session',
			  'tool.*'            => 'blackbox.tool',
			  'actor.*'           => 'blackbox.actor',
			  'llm.*'             => 'blackbox.llm',
			  'file.*'            => 'blackbox.file',
			  'files.*'           => 'blackbox.files'
			}.freeze

			class << self
			  attr_reader :installed

			  # Install the bridge by subscribing to EventBus for all mapped patterns.
			  # Idempotent — safe to call multiple times.
			  def install!
			    return if @installed

			    EVENT_MAP.each do |pattern, prefix|
			      Blackbox::EventBus.subscribe(pattern) do |event|
			        forward(event, prefix)
			      end
			    end

			    @installed = true
			  end

			  # Uninstall the bridge (mainly for testing).
			  # Note: EventBus doesn't support targeted unsubscribe, so we just
			  # disable the flag. The subscriptions remain but forward! will no-op.
			  def uninstall!
			    @installed = false
			  end

			  # Forward a single EventBus event to Wired's EventStore.
			  #
			  # @param event [Blackbox::EventBus::Event] the EventBus event
			  # @param prefix [String] the Wired event type prefix
			  def forward(event, prefix)
			    return unless installed
			    return unless Blackbox::Wired.active?
			    return unless defined?(Blackbox::Wired::Events::EventStore)

			    data = event.data || {}
			    aggregate_id = data[:agent_id] || data[:session_id] ||
			                   data[:aggregate_id] || data[:box_name] ||
			                   'blackbox.system'

			    Blackbox::Wired::Events::EventStore.append(
			      aggregate_id.to_s,
			      event_type: "#{prefix}.#{event.name}",
			      payload: data
			    )
			  rescue => e
			    # Non-fatal — don't block EventBus propagation
			    warn "[Blackbox::Wired::EventBridge] #{e.message}" if ENV['BLACKBOX_DEBUG']
			  end
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
