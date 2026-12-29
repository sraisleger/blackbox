module Blackbox
	module Work
		module Interfaces
			class Interface



				def self.description 
				  "interfaces are loaded into workstations and provide capabilities and resources to the agent throught the interaction. ony interfaces which the agent needs/is authorized for are loaded into the workstation.
				  interfaces may have multiple mime types, 1 for an ai agent (usually a structured data representation), another for users (html view), or a markdown file for both). 
				  there is also a workspace view which shows the collective workgroup interaction in real-time."
				end  
				attr_reader :agent, :workspace, :state

				def initialize(agent:, workspace:, **config)
				  @agent = agent
				  @workspace = workspace
				  @state = :initialized
				  @config = config
				  setup
				end

				def open
				  return false if @state == :open
				  @state = :open
				  subscribe_to_events
				  true
				end

				def close
				  return false if @state == :closed
				  unsubscribe_from_events
				  cleanup
				  @state = :closed
				  true
				end

				def active?
				  @state == :open
				end

				protected

				def setup
				  # Override in subclass
				end

				def cleanup
				  # Override in subclass
				end

				def subscribe_to_events
				  return unless @workspace
				  @workspace.router.subscribe_interface(self, interface_type)
				end

				def unsubscribe_from_events
				  return unless @workspace
				  @workspace.router.unsubscribe_interface(self, interface_type)
				end

				def publish_event(event_type, payload)
				  return unless @workspace
				  @workspace.router.route_interface_event(
				    interface_type: interface_type,
				    event_type: event_type,
				    agent: @agent,
				    payload: payload
				  )
				end

				private

				def interface_type
				  self.class.name.demodulize.underscore.sub(/_interface$/, '').to_sym
				end
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
