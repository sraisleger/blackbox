require_relative 'agent_adapter'
require_relative '../services/system_prompt'
require_relative '../services/action_parser'

module Blackbox
  module Poker
    module AgentAdapter
      class PokerAgent < Base
        attr_reader :profile, :provider, :model, :session_messages, :wired_engine
        attr_accessor :stack, :hole_cards, :current_bet, :folded, :all_in,
                      :has_acted_this_round, :seat, :id, :name

        def initialize(id:, name:, seat:, stack:, profile:, provider: nil, model: nil, wired_engine: nil)
          super(id: id, name: name, seat: seat, stack: stack, adapter_type: :poker_agent)
          @profile = profile
          @provider = provider
          @model = model
          @wired_engine = wired_engine
          @session_messages = []
          @hole_cards = nil
          @current_bet = 0
          @folded = false
          @all_in = false
          @has_acted_this_round = false
        end

        def decide(game_state)
          prompt = SystemPrompt.build(profile: @profile, game_state: game_state)
          prompt = enhance_with_wired(prompt, game_state) if wired_engine&.active?
          response = process_with_llm(prompt)
          ActionParser.parse(response)
        end

        def attach_wired_engine(engine)
          @wired_engine = engine
          engine.register_agent(self) if engine.active?
          self
        end

        def reset_for_new_hand!
          @hole_cards = nil
          @current_bet = 0
          @folded = false
          @all_in = false
          @has_acted_this_round = false
          @session_messages = []
        end

        def reset_for_new_round!
          @has_acted_this_round = false
          @current_bet = 0
        end

        def can_act?
          !@folded && !@all_in && @stack > 0
        end

        def profile_name
          @profile.respond_to?(:name) ? @profile.name : @profile::NAME
        end

        def adapter_type
          :poker_agent
        end

        private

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
            EventBus.publish('poker.agent_error', { player_id: @id, error: e.message })
            stub_response
          end
        end

        def build_system_content
          instructions = @profile.respond_to?(:instructions) ? @profile.instructions : @profile::INSTRUCTIONS
          instructions
        end

        def extract_content(response)
          return response if response.is_a?(String)
          return response.content if response.respond_to?(:content)
          return response[:content] if response.is_a?(Hash) && response[:content]
          response.to_s
        end

        def stub_response
          "ACTION: fold"
        end

        def enhance_with_wired(prompt, game_state)
          @wired_engine.enhance_prompt(prompt, self, game_state)
        rescue => e
          EventBus.publish('poker.wired_error', { player_id: @id, error: e.message })
          prompt
        end
      end
    end
  end
end
