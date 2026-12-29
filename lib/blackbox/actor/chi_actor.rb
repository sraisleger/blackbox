module Blackbox
  module Actor
    # ChiActor wraps a Chi-compatible agent that includes the Chi::Agent module
    # (or implements its interface). It integrates Chi's flow-based orchestration
    # and state machine workflows into Blackbox's actor model.
    #
    # Chi agents support:
    #   - process_flow(flow_name, context) — execute a named flow
    #   - analyze_flow(flow_name, context) — inspect a flow before execution
    #   - validate_flow(flow_name, context) — check for errors
    #   - dynamic_flow(*steps, context) — exploratory workflows
    #   - on_transition / on_flow_complete / on_flow_error hooks
    #   - enhance_context(context) — add agent capabilities to context
    #
    # When the task hash includes a :flow_name key, ChiActor routes execution
    # through the agent's process_flow method. Otherwise it falls back to the
    # standard agent.call / agent.process path.
    #
    class ChiActor < Base
      attr_reader :orchestrator

      def initialize(agent:, profile:, workspace: nil, session: nil, name: nil,
                     orchestrator: nil)
        super(agent: agent, profile: profile, workspace: workspace, session: session, name: name)
        @orchestrator = orchestrator
      end

      # Execute a task. If the task includes :flow_name, routes through
      # Chi flow processing. Otherwise delegates to the standard Base#execute.
      def execute(task)
        return flow_execute(task) if flow_task?(task)

        super
      end

      # Translate incoming task for Chi flow processing.
      # Ensures the task has a context hash and flow_name.
      def translate_in(task)
        return task unless task.is_a?(Hash)
        return task unless flow_task?(task)

        task[:context] ||= {}
        task[:context][:actor_id] = @id
        task[:context][:workspace] = @workspace&.box_name
        task
      end

      # Translate Chi flow result to Blackbox actor output format.
      def translate_out(result)
        case result
        when Hash
          result[:status] ||= :success
          result
        else
          { status: :success, content: result.to_s, raw: result }
        end
      end

      # Check if the wrapped agent is Chi-compatible.
      def chi_compatible?
        @agent.respond_to?(:process_flow)
      end

      # Analyze a flow before execution (delegates to agent if supported).
      def analyze_flow(flow_name, context = {})
        return { status: :error, error: "Agent not Chi-compatible" } unless chi_compatible?

        @agent.analyze_flow(flow_name, context)
      end

      # Validate a flow for correctness (delegates to agent if supported).
      def validate_flow(flow_name, context = {})
        return { status: :error, error: "Agent not Chi-compatible" } unless chi_compatible?

        @agent.validate_flow(flow_name, context)
      end

      # Execute a dynamic flow with ad-hoc steps.
      def dynamic_flow(steps, context = {})
        return { status: :error, error: "Agent not Chi-compatible" } unless chi_compatible?

        @agent.dynamic_flow(*steps, context: context)
      end

      # Register this actor with a Chi::Orchestrator for multi-agent workflows.
      def register_with_orchestrator(orch = @orchestrator)
        return nil unless orch

        orch.register_agent(@name, @agent)
        @orchestrator = orch
        self
      end

      # Execute a multi-agent workflow via the orchestrator.
      def execute_workflow(workflow_name, context = {})
        return { status: :error, error: "No orchestrator configured" } unless @orchestrator

        @orchestrator.execute_workflow(workflow_name, context)
      end

      private

      def flow_task?(task)
        task.is_a?(Hash) && task.key?(:flow_name)
      end

      def flow_execute(task)
        raise Error, "Actor has no workspace" unless @workspace
        raise Error, "Actor has no session" unless @session

        raise Error, "Agent is not Chi-compatible (missing process_flow)" unless chi_compatible?

        publish_event('actor.executing', {
          actor_id: @id,
          task_type: :chi_flow,
          flow_name: task[:flow_name]
        })

        start_time = Time.now

        begin
          translated = translate_in(task)
          flow_name = translated[:flow_name]
          context = translated[:context] || {}

          context = @agent.enhance_context(context) if @agent.respond_to?(:enhance_context)

          result = @agent.process_flow(flow_name, context)
          output = translate_out(result)

          publish_event('actor.executed', {
            actor_id: @id,
            duration: Time.now - start_time,
            flow_name: flow_name,
            status: output[:status] || :success
          })

          output
        rescue => e
          if @agent.respond_to?(:on_flow_error)
            @agent.on_flow_error(task[:flow_name], nil, e, task[:context] || {})
          end

          publish_event('actor.error', {
            actor_id: @id,
            duration: Time.now - start_time,
            flow_name: task[:flow_name],
            error: e.message,
            error_class: e.class.name
          })
          raise
        end
      end
    end
  end
end
