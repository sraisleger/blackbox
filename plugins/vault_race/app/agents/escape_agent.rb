module Blackbox
  module VaultRace
    class EscapeAgent < AgentAdapter::Base
      attr_reader :profile, :profile_name, :provider, :wired_engine
      attr_accessor :session_messages

      def initialize(id:, name:, role:, team_id:, current_room_id:,
                     profile:, profile_name:, provider: nil,
                     wired_engine: nil, **opts)
        super(id: id, name: name, role: role, team_id: team_id,
              current_room_id: current_room_id, adapter_type: :escape_agent, **opts)
        @profile = profile
        @profile_name = profile_name
        @provider = provider
        @wired_engine = wired_engine
        @session_messages = []
      end

      def decide(room_state)
        prompt = build_prompt(room_state)
        response = process_with_llm(prompt)
        parse_action(response, room_state)
      end

      def attach_wired_engine(engine)
        @wired_engine = engine
        self
      end

      def reset_for_new_tick!
        @session_messages = []
      end

      private

      def build_prompt(room_state)
        base = SystemPrompt.build(profile: @profile, room_state: room_state)
        return base unless @wired_engine
        @wired_engine.enhance_prompt(base, self, room_state)
      rescue => e
        EventBus.publish('vault_race.wired_error', { agent_id: @id, error: e.message })
        base
      end

      def process_with_llm(prompt)
        return stub_response if @provider.nil?

        begin
          messages = [
            { role: 'system', content: build_system_content },
            { role: 'user', content: prompt }
          ]
          response = @provider.chat(messages: messages)
          content = extract_content(response)
          @session_messages << { role: 'assistant', content: content }
          content
        rescue => e
          EventBus.publish('vault_race.agent_error', { agent_id: @id, error: e.message })
          stub_response
        end
      end

      def build_system_content
        if @profile.nil?
          profile_name || "You are an escape room agent."
        elsif @profile.respond_to?(:instructions) && !@profile.instructions.nil?
          Array(@profile.instructions).join("\n\n")
        elsif @profile.is_a?(Module) && @profile.const_defined?(:INSTRUCTIONS, false)
          @profile::INSTRUCTIONS
        else
          @profile.to_s
        end
      end

      def extract_content(response)
        return response if response.is_a?(String)
        return response.content if response.respond_to?(:content)
        return response[:content] if response.is_a?(Hash) && response[:content]
        response.to_s
      end

      def stub_response = "ACTION: WAIT"

      def parse_action(response, room_state)
        match = response.match(/ACTION:\s*(.+)/i)
        return [Action.wait] unless match

        parts = match[1].strip.split
        type = parts[0]&.downcase&.to_sym

        case type
        when :move          then [Action.move(parts[1])]
        when :inspect       then [Action.inspect(parts[1])]
        when :combine       then [Action.combine(parts[1], parts[2])]
        when :share_clue    then [Action.share_clue(parts[1])]
        when :attempt       then [Action.attempt(parts[1], parts[2..].join(' '))]
        when :request_hint  then [Action.request_hint(parts[1])]
        when :wait          then [Action.wait]
        else [Action.wait]
        end
      end
    end
  end
end
