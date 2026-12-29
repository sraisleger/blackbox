# Blackbox Workspace Lifecycle
# Date: 2026-02-12
#
# Implements the service_stack.md workspace API:
#   lock → unlock → boot → [active] → pause/hold/resume → halt!/stop → reset
#
# Extends the existing Blackbox::Workspace with lifecycle state management,
# agent registration, and RSVP-style session management from Workgroup.

module Blackbox
	class Workspace
		# Lifecycle states
		LIFECYCLE_STATES = %i[
			unlocked
			locked
			booting
			active
			paused
			held
			halted
			stopped
		].freeze

		attr_reader :lifecycle_state, :agent_registry, :rsvp

		# Lock the workspace — claim exclusive access
		def lock!(owner: nil)
			raise Agent::StateError, "Workspace already locked" if locked?

			@lifecycle_state = :locked
			@lock_owner = owner
			@locked_at = Time.now

			EventBus.publish('workspace.locked', {
				box_name: @box_name,
				owner: owner
			})

			self
		end

		# Unlock the workspace — release exclusive access
		def unlock!
			raise Agent::StateError, "Workspace not locked" unless locked?

			@lifecycle_state = :unlocked
			@lock_owner = nil

			EventBus.publish('workspace.unlocked', { box_name: @box_name })
			self
		end

		# Boot the workspace — initialize agent registry, prepare for work
		def boot!
			# Leashed governance gate check
			if defined?(::Leashed) && Leashed.booted?
				gate = Leashed::Control::Gate.new(Leashed.config)
				gate.check!(action: :workspace_boot)

				# Wire project_root to this workspace's root path
				Leashed.config.project_root = @root_path if Leashed.config.respond_to?(:project_root=)
			end

			@lifecycle_state = :booting
			@agent_registry = Agent::Registry.new
			@booted_at = Time.now

			EventBus.publish('workspace.booting', { box_name: @box_name })

			@lifecycle_state = :active

			EventBus.publish('workspace.active', { box_name: @box_name })
			self
		end

		# Pause — all agents pause, workspace preserves state
		def pause!
			raise Agent::StateError, "Cannot pause from #{@lifecycle_state}" unless workspace_active?

			@lifecycle_state = :paused
			@agent_registry&.active&.each(&:pause!)

			EventBus.publish('workspace.paused', { box_name: @box_name })
			self
		end

		# Hold — supervisor-initiated pause
		def hold!
			raise Agent::StateError, "Cannot hold from #{@lifecycle_state}" unless workspace_active? || workspace_paused?

			@lifecycle_state = :held
			@agent_registry&.active&.each(&:hold!)

			EventBus.publish('workspace.held', { box_name: @box_name })
			self
		end

		# Resume from pause/hold
		def resume!
			raise Agent::StateError, "Cannot resume from #{@lifecycle_state}" unless workspace_paused? || workspace_held?

			@lifecycle_state = :active
			# Don't auto-resume agents — supervisor decides which to activate

			EventBus.publish('workspace.resumed', { box_name: @box_name })
			self
		end

		# Halt — immediate stop, preserve state
		def halt!
			@lifecycle_state = :halted
			@agent_registry&.halt_all!

			EventBus.publish('workspace.halted', { box_name: @box_name })
			self
		end

		# Stop — graceful shutdown
		def stop!
			@lifecycle_state = :stopped
			@agent_registry&.stop_all!

			EventBus.publish('workspace.stopped', { box_name: @box_name })
			self
		end

		# Restart — stop and reboot
		def restart!
			stop!
			boot!
		end

		# Reset — clear all state
		def reset!
			stop! unless @lifecycle_state == :stopped || @lifecycle_state.nil?
			@agent_registry&.clear!
			@agent_registry = nil
			@lifecycle_state = nil
			@lock_owner = nil

			EventBus.publish('workspace.reset', { box_name: @box_name })
			self
		end

		# RSVP — reserve a workspace session (from Workgroup concept)
		def rsvp(register: nil, prep: nil, open: nil, start: nil, until_time: nil)
			@rsvp = {
				register: register,
				prep: prep,
				open: open,
				start: start,
				until: until_time || (start ? start + 3600 : nil)
			}.compact

			EventBus.publish('workspace.rsvp_created', {
				box_name: @box_name,
				rsvp: @rsvp
			})

			@rsvp
		end

		# === State Queries ===

		def locked? = @lifecycle_state == :locked
		def workspace_active? = @lifecycle_state == :active
		def workspace_paused? = @lifecycle_state == :paused
		def workspace_held? = @lifecycle_state == :held
		def workspace_halted? = @lifecycle_state == :halted
		def workspace_stopped? = @lifecycle_state == :stopped
		def workspace_booted? = [:active, :paused, :held].include?(@lifecycle_state)

		# Override snapshot to include lifecycle
		alias_method :_original_snapshot, :snapshot

		def snapshot
			_original_snapshot.merge(
				lifecycle_state: @lifecycle_state,
				lock_owner: @lock_owner,
				locked_at: @locked_at,
				booted_at: @booted_at,
				agent_count: @agent_registry&.count || 0,
				rsvp: @rsvp
			)
		end
	end
end
