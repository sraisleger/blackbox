module Blackbox
	module Wired
		class WorkBridge

			TICK_EVENT_PREFIX = "wired.tick"

			class << self
			  attr_reader :installed

			  def install!
			    return if @installed
			    return unless defined?(Blackbox::Wired::TickBus)

			    Blackbox::Wired::TickBus.subscribe do |msg|
			      forward_tick(msg)
			    end

			    @installed = true
			    Rails.logger.info("[Blackbox::Wired::WorkBridge] Installed") if defined?(Rails) && ENV["BLACKBOX_DEBUG"]
			  end

			  def uninstall!
			    @installed = false
			  end

			  private

			  def forward_tick(msg)
			    return unless installed
			    return unless Blackbox::Wired.active?

			    data = msg.respond_to?(:data) ? msg.data : msg
			    return unless data.is_a?(Hash) || data.respond_to?(:to_h)

			    payload = data.to_h
			    event_name = "#{TICK_EVENT_PREFIX}.#{payload[:clock_source] || 'default'}"

			    Blackbox::EventBus.publish(event_name, payload)
			  rescue => e
			    warn "[Blackbox::Wired::WorkBridge] #{e.message}" if ENV["BLACKBOX_DEBUG"]
			  end
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
