module Blackbox
	module Wired 
		module WorkspaceIntegration

			attr_reader :wired_workspace

			# Called from Workspace#initialize when wired: true
			def init_wired!
			  Blackbox::Wired.activate!(boot: true)
			  @wired_workspace = Blackbox::Wired::Workspace.new(@box_name)
			  @wired_clock = nil
			  self
			end

			# Returns true if this workspace has Wired behavioral physics enabled.
			def wired?
			  !@wired_workspace.nil?
			end

			# Start a clock for periodic tick processing.
			#
			# @param interval [Numeric] seconds between ticks (default: 1.0)
			# @param clock_name [Symbol] name for the clock
			def start_wired_clock!(interval: 1.0, clock_name: :system)
			  return unless wired?

			  @wired_clock = Blackbox::Wired::Clocks::SystemClock.new(
			    name: clock_name,
			    interval: interval
			  )
			  @wired_clock.start!
			  self
			end

			# Stop the Wired clock if running.
			def stop_wired_clock!
			  return unless wired? && @wired_clock

			  @wired_clock.stop!
			  @wired_clock = nil
			  self
			end

			# Fire a single Wired tick manually (useful for testing or
			# event-driven workflows without a running clock).
			def wired_tick!
			  return unless wired?

			  @wired_workspace.tick!
			  self
			end

			# Register a Wired agent with this workspace's behavioral layer.
			#
			# @param agent [Blackbox::Wired::Agent] the agent to register
			def register_wired_agent(agent)
			  return unless wired?

			  @wired_workspace.register_agent(agent)
			  self
			end

			# Deregister a Wired agent from the behavioral layer.
			#
			# @param agent_id [String] the agent's id
			def deregister_wired_agent(agent_id)
			  return unless wired?

			  @wired_workspace.deregister_agent(agent_id)
			  self
			end

			# Start a Wired interaction within this workspace.
			#
			# @param interaction [Blackbox::Wired::Interactions::BaseInteraction] the interaction
			def start_wired_interaction!(interaction)
			  return unless wired?

			  interaction.workspace = @wired_workspace
			  interaction.start!
			  self
			end

			# Override boot! to also emit Wired lifecycle events
			def boot!
			  result = super
			  if wired?
			    EventBus.publish('workspace.wired_booting', { box_name: @box_name })
			    EventBus.publish('workspace.wired_active', { box_name: @box_name })
			  end
			  result
			end

			# Override stop! to also stop Wired clock
			def stop!
			  stop_wired_clock! if wired?
			  super
			end

			# Override reset! to also clean up Wired
			def reset!
			  stop_wired_clock! if wired?
			  @wired_workspace = nil if wired?
			  super
			end

			# Override snapshot to include Wired state
			def snapshot
			  snap = super
			  if wired?
			    snap[:wired] = {
			      active: true,
			      agent_count: @wired_workspace&.registered_agents&.size || 0,
			      clock_running: @wired_clock&.running? || false
			    }
			  end
			  snap
			end
		end
	end
end

# Install into the workspace — prepended so #snapshot wraps the class's own.
Blackbox::Workspace.prepend(Blackbox::Wired::WorkspaceIntegration) if defined?(Blackbox::Workspace)

# ────────────────────────────────────────────────────────────────────────────────
