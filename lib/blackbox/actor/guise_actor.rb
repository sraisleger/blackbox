module Blackbox
  module Actor
    # GuiseActor wraps a Guise::Agent (or compatible) and integrates it into
    # Blackbox's actor model. Guise agents bring role-based behavior, sessions,
    # workgroups, and autonomous capabilities (goals, knowledge base, reflection).
    #
    # Guise agents support:
    #   - process(prompt, context) — primary execution entrypoint
    #   - activate! / standby! — mode transitions
    #   - assign_role(role) — behavioral role assignment
    #   - add_instruction(text) — dynamic instructions
    #   - system_prompt — role-aware prompt generation
    #   - goals, knowledge_base, capabilities (for autonomous agents)
    #   - reflect — self-improvement cycle
    #
    # GuiseActor translates Blackbox tasks into Guise-compatible prompts and
    # manages the agent's lifecycle (activation, role assignment, reflection).
    #
    class GuiseActor < Base
      attr_reader :role, :mode

      def initialize(agent:, profile:, workspace: nil, session: nil, name: nil,
                     role: nil, instructions: nil)
        super(agent: agent, profile: profile, workspace: workspace, session: session, name: name)
        @role = role
        @mode = :standby

        assign_role(role) if role && guise_compatible?
        add_instructions(instructions) if instructions && guise_compatible?
      end

      # Execute a task through the Guise agent's process method.
      def execute(task)
        raise Error, "Actor has no workspace" unless @workspace
        raise Error, "Actor has no session" unless @session

        raise Error, "Agent is not Guise-compatible (missing process)" unless guise_compatible?

        ensure_active!

        check_permissions!(task)
        check_tools!(task)

        publish_event('actor.executing', {
          actor_id: @id,
          task_type: task.is_a?(Hash) ? task[:type] : :guise_process,
          role: @role,
          mode: @mode
        })

        start_time = Time.now

        begin
          prompt = translate_in(task)
          context = build_context(task)
          result = @agent.process(prompt, context)
          output = translate_out(result)

          consider_reflection

          publish_event('actor.executed', {
            actor_id: @id,
            duration: Time.now - start_time,
            role: @role,
            status: output[:status] || :success
          })

          output
        rescue => e
          publish_event('actor.error', {
            actor_id: @id,
            duration: Time.now - start_time,
            error: e.message,
            error_class: e.class.name
          })
          raise
        end
      end

      # Translate a Blackbox task into a Guise-compatible prompt string.
      def translate_in(task)
        case task
        when Hash
          task[:prompt] || task[:content] || task.to_s
        when String
          task
        else
          task.to_s
        end
      end

      # Translate Guise result to Blackbox actor output format.
      def translate_out(result)
        case result
        when Hash
          result[:status] ||= :success
          result
        when String
          { status: :success, content: result }
        else
          { status: :success, content: result.to_s, raw: result }
        end
      end

      # Check if the wrapped agent is Guise-compatible.
      def guise_compatible?
        @agent.respond_to?(:process)
      end

      # Assign a role to the underlying Guise agent.
      def assign_role(new_role)
        return self unless @agent.respond_to?(:assign_role)

        @agent.assign_role(new_role)
        @role = new_role
        publish_event('actor.role_assigned', {
          actor_id: @id,
          role: new_role
        })
        self
      end

      # Add instructions to the underlying Guise agent.
      def add_instructions(instructions)
        Array(instructions).each do |instruction|
          if @agent.respond_to?(:add_instruction)
            @agent.add_instruction(instruction)
          end
        end
        self
      end

      # Activate the agent (set mode to :active).
      def activate!
        @agent.activate! if @agent.respond_to?(:activate!)
        @mode = :active
        publish_event('actor.activated', { actor_id: @id })
        self
      end

      # Put the agent in standby mode.
      def standby!
        @agent.standby! if @agent.respond_to?(:standby!)
        @mode = :standby
        publish_event('actor.standby', { actor_id: @id })
        self
      end

      # Check if the agent is active.
      def active?
        return @agent.active? if @agent.respond_to?(:active?)
        @mode == :active
      end

      # Trigger reflection on the agent if supported.
      def reflect
        return { status: :skipped, reason: "Agent does not support reflection" } unless @agent.respond_to?(:reflect)

        result = @agent.reflect
        publish_event('actor.reflected', { actor_id: @id })
        result
      end

      # Get the agent's goals (if autonomous).
      def goals
        return [] unless @agent.respond_to?(:goals)
        @agent.goals
      end

      # Add a goal to the agent (if autonomous).
      def add_goal(goal, priority = :medium)
        return { status: :error, error: "Agent does not support goals" } unless @agent.respond_to?(:add_goal)

        @agent.add_goal(goal, priority)
      end

      # Get agent's knowledge base (if supported).
      def knowledge_base
        return {} unless @agent.respond_to?(:knowledge_base)
        @agent.knowledge_base
      end

      # List agent's capabilities (if supported).
      def capabilities
        return [] unless @agent.respond_to?(:list_capabilities)
        @agent.list_capabilities
      end

      # Override system_prompt to delegate to Guise agent's role-aware prompt.
      def system_prompt
        if @agent.respond_to?(:system_prompt) && !@agent.system_prompt.nil?
          @agent.system_prompt
        else
          super
        end
      end

      # Enhanced snapshot with Guise-specific fields.
      def actor_snapshot
        super.merge(
          role: @role,
          mode: @mode,
          active: active?,
          goals: goals.size,
          capabilities: capabilities.size
        )
      end

      private

      def ensure_active!
        activate! unless active?
      end

      def build_context(task)
        ctx = {
          actor_id: @id,
          workspace: @workspace&.box_name,
          session_id: @session&.id,
          role: @role
        }
        if task.is_a?(Hash)
          ctx[:task_type] = task[:type]
          ctx[:metadata] = task[:metadata]
        end
        ctx.compact
      end

      def consider_reflection
        return unless @agent.respond_to?(:reflect)
        return unless @agent.respond_to?(:instance_variable_get)
        interval = @agent.instance_variable_get(:@reflection_interval) || 10
        since = @agent.instance_variable_get(:@tasks_since_reflection) || 0
        reflect if since >= interval
      end
    end
  end
end
