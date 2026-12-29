# Blackbox Agent Layer
# Date: 2026-02-12
#
# Bridges Guise (agent definitions/behaviors) and Chi (state machines/workflows)
# into the Blackbox execution runtime. Agents are the active participants
# in workspace sessions — they execute flows, use tools, and emit events.
#
# Architecture:
#   Guise::Actor → Guise::Agent → Blackbox::Agent::Base
#   Chi::Agent (mixin) provides flow execution hooks
#   Blackbox::EventBus handles event propagation
#   Blackbox::Session::Session provides conversation state

require 'securerandom'
require 'leashed'

module Blackbox
	module Agent
		class Error < Blackbox::Error; end
		class NotFoundError < Error; end
		class StateError < Error; end
		class ProvisionError < Error; end

		# Agent modes aligned with service_stack.md lifecycle
		MODES = %i[
			idle
			standby
			booting
			active
			paused
			held
			halted
			stopping
		].freeze

		# Base agent class — wraps Guise::Agent behavior for BB runtime
		# Designed to work standalone (no Guise gem required) with
		# optional Guise/Chi integration when those gems are available.
		
		class Base
			attr_reader :id, :name, :mode, :workspace, :session, :metadata
			attr_reader :traits, :instructions, :role, :tools, :model
			attr_accessor :orchestrator

			def initialize(name:, workspace: nil, role: nil, **options)
				@id = options[:id] || "agent_#{SecureRandom.hex(8)}"
				@name = name
				@mode = :idle
				@workspace = workspace
				@role = role
				@model = options[:model] || 'anthropic/claude-haiku-4.5'
				@traits = []
				@instructions = []
				@tools = {}
				@metadata = options[:metadata] || {}
				@session = nil
				@flow_history = []
				@hooks = { before_action: [], after_action: [], on_error: [] }
				@llm_chat = nil

				# Parse instructions if provided
				Array(options[:instructions]).each { |i| add_instruction(i) }

				# Register tools if provided
				Array(options[:tools]).each { |t| register_tool(t) }

				publish_event('agent.created', agent_snapshot)
			end

			# === Lifecycle (service_stack.md API) ===

			# Transition to standby — agent is registered and ready to boot
			def standby!
				transition_to(:standby)
				self
			end

			# Boot the agent — prepare workspace, load context
			def boot!(workspace: nil)
				@workspace = workspace if workspace
				raise StateError, "Cannot boot without a workspace" unless @workspace

				transition_to(:booting)

				# Create a session for this agent in the workspace
				@session = Blackbox::Session::Session.create(
					workspace: @workspace,
					metadata: { agent_id: @id, agent_name: @name, role: @role }
				)

				transition_to(:active)
				self
			end

			# Activate (alias for boot when already booted)
			def activate!
				return boot! if @mode == :idle || @mode == :standby
				transition_to(:active) if @mode == :paused || @mode == :held
				self
			end

			# Pause — temporarily suspend, can resume
			def pause!
				raise StateError, "Cannot pause from #{@mode}" unless active?
				transition_to(:paused)
				self
			end

			# Hold — supervisor-initiated pause, requires explicit resume
			def hold!
				raise StateError, "Cannot hold from #{@mode}" unless active? || paused?
				transition_to(:held)
				self
			end

			# Resume from paused/held state
			def resume!
				raise StateError, "Cannot resume from #{@mode}" unless paused? || held?
				transition_to(:active)
				self
			end

			# Halt — immediate stop, preserves state
			def halt!
				transition_to(:halted)
				self
			end

			# Stop — graceful shutdown
			def stop!
				transition_to(:stopping)
				@session&.complete!
				transition_to(:idle)
				self
			end

			# Restart — stop then boot
			def restart!
				ws = @workspace
				stop!
				boot!(workspace: ws)
			end

			# Reset — clear all state, return to idle
			def reset!
				@session = nil
				@flow_history = []
				@metadata = {}
				transition_to(:idle)
				publish_event('agent.reset', { agent_id: @id })
				self
			end

			# === State Queries ===

			def active? = @mode == :active
			def paused? = @mode == :paused
			def held? = @mode == :held
			def idle? = @mode == :idle
			def halted? = @mode == :halted

			def ready?
				active? && @workspace && @session
			end

			# === Agent Actions ===

			# Process a prompt — the main interaction point
			# Override in subclasses for actual LLM calls
			def process(prompt, context = {})
				raise StateError, "Agent not active (currently: #{@mode})" unless active?

				# Leashed governance gate check
			if defined?(::Leashed) && Leashed.booted?
				Leashed::Control::Gate.new(Leashed.config).check!(actor: self, action: :dispatch)
			end

			run_hooks(:before_action, { type: :process, prompt: prompt })

				# Add user message to session
				@session.add_message(role: :user, content: prompt)

				# Delegate to implementation
				result = execute_prompt(prompt, context)

				# Add assistant response to session
				@session.add_message(role: :assistant, content: result[:content]) if result[:content]

				run_hooks(:after_action, { type: :process, result: result })

				publish_event('agent.processed', {
					agent_id: @id,
					prompt_length: prompt.length,
					result_status: result[:status]
				})

				result
			end

			# Execute a tool by name
			def use_tool(tool_name, **params)
				raise StateError, "Agent not active" unless active?

				tool = @tools[tool_name.to_sym]
				raise NotFoundError, "Tool not registered: #{tool_name}" unless tool

				# Check workspace permissions if tool requires it
				if tool.respond_to?(:requires_permission?) && @workspace
					tool.requires_permission?
					unless @workspace.permissions.can_execute?(tool_name.to_s)
						raise Blackbox::PermissionError, "No permission for tool: #{tool_name}"
					end
				end

				result = tool.call(**params)

				publish_event('agent.tool_used', {
					agent_id: @id,
					tool: tool_name,
					status: :success
				})

				result
			rescue => e
				publish_event('agent.tool_error', {
					agent_id: @id,
					tool: tool_name,
					error: e.message
				})
				raise
			end

			# === Chi Integration ===
			# These methods satisfy the Chi::Agent interface so agents
			# can participate in Chi-managed workflows.

			# Process a flow (Chi::Agent interface)
			def process_flow(flow_name, context)
				raise StateError, "Agent not active" unless active?

				publish_event('agent.flow_started', {
					agent_id: @id,
					flow: flow_name
				})

				result = execute_flow(flow_name, context)

				@flow_history << {
					flow: flow_name,
					result: result[:status],
					timestamp: Time.now
				}

				result
			end

			# Hook: before state transition (Chi::Agent interface)
			def on_transition(flow_name, from_state, to_state, context)
				publish_event('agent.flow_transition', {
					agent_id: @id,
					flow: flow_name,
					from: from_state,
					to: to_state
				})
			end

			# Hook: flow completed (Chi::Agent interface)
			def on_flow_complete(flow_name, context, result)
				publish_event('agent.flow_complete', {
					agent_id: @id,
					flow: flow_name,
					status: result[:status]
				})
			end

			# Hook: flow error (Chi::Agent interface)
			def on_flow_error(flow_name, state, error, context)
				publish_event('agent.flow_error', {
					agent_id: @id,
					flow: flow_name,
					state: state,
					error: error&.message
				})

				run_hooks(:on_error, { flow: flow_name, state: state, error: error })
			end

			# Enhance flow context with agent capabilities (Chi::Agent interface)
			def enhance_context(context)
				context[:agent_id] = @id
				context[:agent_name] = @name
				context[:agent_role] = @role
				context[:workspace_name] = @workspace&.box_name
				context[:available_tools] = @tools.keys
				context
			end

			# === Configuration ===

			def add_instruction(instruction, type: :general)
				entry = case instruction
				when Hash then instruction
				when String then { content: instruction, type: type }
				else { content: instruction.to_s, type: type }
				end
				@instructions << entry
				self
			end

			def register_tool(tool)
				name = case tool
				when Symbol, String then tool
				when Hash then tool[:name]
				else tool.respond_to?(:tool_name) ? tool.tool_name : tool.class.name.split('::').last.downcase
				end
				@tools[name.to_sym] = tool
				self
			end

			def add_trait(trait)
				@traits << trait.to_sym unless @traits.include?(trait.to_sym)
				self
			end

			# Register a lifecycle hook
			def on(event, &block)
				@hooks[event] << block if @hooks.key?(event)
				self
			end

			# System prompt built from role + instructions
			def system_prompt
				parts = []
				parts << "You are #{@name}, an AI agent#{@role ? " with the role of #{@role}" : ""}."
				@instructions.each { |i| parts << i[:content] }
				parts.join("\n\n")
			end

			# Snapshot for serialization / event payloads
			def agent_snapshot
				{
					id: @id,
					name: @name,
					mode: @mode,
					role: @role,
					model: @model,
					workspace: @workspace&.box_name,
					session_id: @session&.id,
					tools: @tools.keys,
					traits: @traits,
					instruction_count: @instructions.size
				}
			end

			def to_h = agent_snapshot

			private

			# Transition to a new mode with event emission
			def transition_to(new_mode)
				raise ArgumentError, "Unknown mode: #{new_mode}" unless MODES.include?(new_mode)

				old_mode = @mode
				@mode = new_mode

				publish_event('agent.mode_changed', {
					agent_id: @id,
					from: old_mode,
					to: new_mode
				})
			end

			# Prompt execution — uses Blackbox::LLM::Provider when available, stub otherwise
			def execute_prompt(prompt, context)
				return execute_prompt_stub(prompt, context) unless llm_available?

				provider = llm_provider
				response = provider.chat(
					messages: [
						{ role: 'system', content: system_prompt },
						{ role: 'user', content: prompt }
					],
					tools: registered_tool_classes
				)

				publish_event('agent.llm_response', {
					agent_id: @id,
					model: @model,
					input_tokens: nil,
					output_tokens: nil
				})

				{
					status: :success,
					content: response,
					metadata: {
						model: @model
					}
				}
			rescue => e
				publish_event('agent.llm_error', { agent_id: @id, error: e.message })
				{ status: :error, content: nil, metadata: { error: e.message } }
			end

			# Stub for when no LLM provider is available (tests, offline mode)
			def execute_prompt_stub(prompt, context)
				{ status: :success, content: nil, metadata: { stub: true } }
			end

			# Lazily create / reuse the LLM provider
			def llm_provider
				@llm_provider ||= Blackbox::LLM::Provider.new(model: @model)
			end

			def llm_available?
				defined?(Blackbox::LLM::Provider)
			end

			def registered_tool_classes
				@tools.values.map { |t| t.is_a?(Class) ? t : t.class }.uniq
			end

			# Default flow execution — override or use orchestrator
			def execute_flow(flow_name, context)
				if @orchestrator
					@orchestrator.execute_workflow(flow_name, context)
				else
					{ status: :success, message: "No orchestrator configured" }
				end
			end

			def run_hooks(type, payload)
				@hooks[type]&.each { |h| h.call(payload) }
			rescue => e
				# Don't let hook errors break execution
				publish_event('agent.hook_error', {
					agent_id: @id,
					hook_type: type,
					error: e.message
				})
			end

			def publish_event(name, data)
				Blackbox::EventBus.publish(name, data.merge(timestamp: Time.now))
			rescue => e
				# Event bus failures should never crash the agent
				$stderr.puts "[Blackbox::Agent] EventBus error: #{e.message}" if ENV['BLACKBOX_DEBUG']
			end
		end
	end
end
