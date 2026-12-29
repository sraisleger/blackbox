require 'securerandom'
require 'leashed'

module Blackbox
  module Actor
    class Error < Blackbox::Error; end
    class PermissionDenied < Error; end
    class TranslationError < Error; end

    class Base
      attr_reader :id, :agent, :profile, :workspace, :session, :name

      def initialize(agent:, profile:, workspace: nil, session: nil, name: nil)
        @id = "actor_#{SecureRandom.hex(8)}"
        @agent = agent
        @profile = profile
        @workspace = workspace
        @session = session
        @name = name || profile.name || derive_name_from_agent

        publish_event('actor.created', actor_snapshot)
      end

      def execute(task)
        raise Error, "Actor has no workspace" unless @workspace
        raise Error, "Actor has no session" unless @session

        check_permissions!(task)
        check_tools!(task)

        publish_event('actor.executing', {
          actor_id: @id,
          task_type: task.is_a?(Hash) ? task[:type] : task.class.name
        })

        start_time = Time.now

        begin
          translated = translate_in(task)
          result = @agent.respond_to?(:process) ? @agent.process(translated) : @agent.call(translated)
          output = translate_out(result)

          publish_event('actor.executed', {
            actor_id: @id,
            duration: Time.now - start_time,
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

      def translate_in(task)
        task
      end

      def translate_out(result)
        case result
        when Hash then result
        when String then { status: :success, content: result }
        else { status: :success, content: result.to_s, raw: result }
        end
      end

      def system_prompt
        @profile.system_prompt_fragments
      end

      def allowed_tools
        return [] unless @workspace
        all_tools = Tool::Registry.resolve(@workspace)
        all_tools.select { |t| @profile.allow_tool?(t.tool_name) }
      end

      def actor_snapshot
        {
          id: @id,
          name: @name,
          agent_class: @agent.class.name,
          profile: @profile.to_h,
          workspace: @workspace&.box_name,
          session_id: @session&.id
        }
      end

      def to_h
        actor_snapshot
      end

      def inspect
        "#<#{self.class.name} id=#{@id} name=#{@name} agent=#{@agent.class.name}>"
      end

      private

      def check_permissions!(task)
        return unless @workspace&.respond_to?(:permissions)
        perms = @workspace.permissions
        override = @profile.permissions_override
        perms = Blackbox::Permissions.new(override.merge(perms.to_h)) if override

        if task.is_a?(Hash) && task[:path]
          raise PermissionDenied, "Read denied: #{task[:path]}" unless perms.can_read?(task[:path])
        end
        if task.is_a?(Hash) && task[:write_path]
          raise PermissionDenied, "Write denied: #{task[:write_path]}" unless perms.can_write?(task[:write_path])
        end

        # Leashed policy check
        if defined?(::Leashed) && Leashed.booted? && task.is_a?(Hash) && task[:path]
          decision = Leashed.rules.decision_for(
            uri: "file://#{task[:path]}", role: @profile&.role || :agent, action: task[:action] || :write
          )
          raise PermissionDenied, "Policy denied: #{decision.reason}" unless decision.allowed
        end
      end

      def check_tools!(task)
        return unless task.is_a?(Hash) && task[:tool]
        unless @profile.allow_tool?(task[:tool])
          raise PermissionDenied, "Tool not allowed by profile: #{task[:tool]}"
        end
      end

      def derive_name_from_agent
        return @agent.name if @agent.respond_to?(:name) && @agent.name
        @agent.class.name.split('::').last
      end

      def publish_event(name, data)
        Blackbox::EventBus.publish(name, data.merge(timestamp: Time.now))
      rescue => e
        $stderr.puts "[Blackbox::Actor] EventBus error: #{e.message}" if ENV['BLACKBOX_DEBUG']
      end
    end
  end
end
