require_relative '../../../../lib/blackbox/wired'
require_relative 'poker_dopler_workspace'
require_relative 'poker_interaction_hierarchy'
require_relative 'poker_behavior_stack_manager'
require_relative 'poker_dopler_prompt_enhancer'

module Blackbox
  module Poker
    module WiredIntegration
      class PokerWiredEngine
        attr_reader :workspace, :interactions, :stack_manager, :prompt_enhancer

        def initialize
          @workspace = PokerWiredWorkspace.new
          @interactions = PokerInteractionHierarchy.new(workspace.wired_workspace)
          @stack_manager = PokerBehaviorStackManager.new
          @prompt_enhancer = PokerWiredPromptEnhancer.new(@stack_manager)
          @active = false
        end

        def active?
          @active
        end

        def activate!(load_i18n: true)
          return if @active

          @stack_manager.load_i18n! if load_i18n
          @active = true
          self
        end

        def register_agent(poker_agent)
          @workspace.register_poker_agent(poker_agent)
        end

        def start_game!(num_players: 6)
          @interactions.start_game!(num_players: num_players)
        end

        def start_hand!(hand_number, participants = [])
          wired_participants = participants.map do |p|
            @workspace.get_wired_agent(p.respond_to?(:id) ? p.id : p.to_s)
          end.compact
          @interactions.start_hand!(hand_number, wired_participants)
        end

        def advance_street!(hand_number, street)
          @interactions.advance_to_checkpoint!(hand_number, street)
        end

        def end_hand!(hand_number)
          @interactions.end_hand!(hand_number)
        end

        def end_game!
          @interactions.end_game!
          @active = false
        end

        def enhance_prompt(prompt, poker_agent, game_state)
          return prompt unless @active

          wired_agent = @workspace.get_wired_agent(poker_agent.id)
          return prompt unless wired_agent

          @prompt_enhancer.enhance(prompt, poker_agent, wired_agent, game_state)
        end

        def tick!
          @workspace.tick!
        end

        def get_wired_agent(poker_agent_id)
          @workspace.get_wired_agent(poker_agent_id)
        end

        def apply_behavior_stack(wired_agent, street, extra_state = {})
          @stack_manager.apply_to_agent(wired_agent, street, extra_state)
        end
      end
    end
  end
end
