module Blackbox
  module Crownfall
    class RTSAgent < AgentAdapter::Base
      attr_reader :faction_id, :profile_name, :profile, :provider, :wired_engine
      attr_accessor :session_messages

      def initialize(id:, name:, seat:, faction_id:, profile:, provider: nil,
                     profile_name:, wired_engine: nil, **opts)
        super(id: id, name: name, seat: seat, adapter_type: :rts_agent, **opts)
        @faction_id = faction_id
        @profile = profile
        @provider = provider
        @profile_name = profile_name
        @wired_engine = wired_engine
        @session_messages = []
      end

      def decide(game_state)
        prompt = build_prompt(game_state)
        response = process_with_llm(prompt, game_state)
        parse_actions(response, game_state)
      end

      def attach_wired_engine(engine)
        @wired_engine = engine
        self
      end

      def reset_for_new_turn!
        @session_messages = []
      end

      def can_act?
        !@eliminated && @territories.any?
      end

      def active?
        !@eliminated && @territories.any?
      end

      private

      def build_prompt(game_state)
        base = SystemPrompt.build(profile: @profile, game_state: game_state)
        return base unless @wired_engine
        @wired_engine.enhance_prompt(base, self, game_state)
      rescue => e
        Blackbox::EventBus.publish('crownfall.wired_error', { faction_id: @id, error: e.message })
        base
      end

      def process_with_llm(prompt, game_state)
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
          Blackbox::EventBus.publish('crownfall.agent_error', { faction_id: @id, error: e.message })
          stub_response
        end
      end

      def build_system_content
        # Profile#instructions returns an array; join for LLM consumption
        if @profile.respond_to?(:instructions)
          Array(@profile.instructions).join("\n\n")
        else
          @profile::INSTRUCTIONS
        end
      end

      def extract_content(response)
        return response if response.is_a?(String)
        return response.content if response.respond_to?(:content)
        return response[:content] if response.is_a?(Hash) && response[:content]
        response.to_s
      end

      def stub_response
        "ACTION: HOLD"
      end

      def parse_actions(response, game_state)
        actions = []
        lines = response.lines

        current_action = nil
        lines.each do |line|
          line = line.strip
          if line =~ /ACTION:\s*(.+)/i
            if current_action
              actions << current_action
            end
            current_action = parse_action_line($1.strip, game_state)
          elsif line =~ /FOLLOW_UP:\s*(.+)/i && current_action
            fu = parse_action_line($1.strip, game_state)
            current_action.follow_up = fu if current_action && fu
          end
        end
        actions << current_action if current_action
        actions.empty? ? [Action.hold] : actions
      end

      def parse_action_line(line, game_state)
        parts = line.split
        type = parts[0]&.downcase&.to_sym
        case type
        when :propose_pact
          Action.propose_pact(parts[1], parts[2]&.to_sym || :non_aggression)
        when :accept_pact
          Action.accept_pact(parts[1])
        when :reject_pact
          Action.reject_pact(parts[1])
        when :break_pact
          Action.break_pact(parts[1])
        when :build
          if parts[1] && parts[1].to_s =~ /^(ground|air|naval|autonomous)$/i
            Action.build_unit(parts[1].to_sym, parts[2]&.to_i || 0)
          else
            Action.build(parts[1]&.to_i || 0)
          end
        when :move
          Action.move(parts[1], parts[3], parts[4]&.to_i || 0)
        when :attack
          target = parts[1]
          amount = parts[2]&.to_i || parts[3]&.to_i || 0
          Action.attack(target, amount)
        when :hold
          Action.hold
        when :withdraw
          Action.withdraw(parts[1], parts[3], parts[4]&.to_i || 0)
        when :fortify
          Action.fortify(parts[1], parts[2]&.to_i || 1)
        when :invest_tech
          Action.invest_tech(parts[1]&.to_i || 0)
        when :relocate_capital
          Action.relocate_capital(parts[1])
        when :send_delegate
          Action.send_delegate(parts[1])
        when :withdraw_delegate
          Action.withdraw_delegate(parts[1])
        when :accept_delegate
          Action.accept_delegate(parts[1])
        when :reject_delegate
          Action.reject_delegate(parts[1])
        when :send_ambassador
          Action.send_ambassador(parts[1])
        when :expel_ambassador
          Action.expel_ambassador(parts[1])
        when :send_spy
          mission = parts[2]&.to_sym || :intel
          Action.send_spy(parts[1], mission)
        when :propose_trade
          Action.propose_trade(parts[1], parts[2]&.to_sym || :standard)
        when :accept_trade
          Action.accept_trade(parts[1])
        when :break_trade
          Action.break_trade(parts[1])
        else
          Action.hold
        end
      end
    end
  end
end
