module Blackbox
  module Crownfall
    module WiredIntegration
      class CrownfallWiredEngine
        attr_reader :workspace, :interactions, :stack_manager, :prompt_enhancer, :active

        def initialize
          @active = false
        end

        def activate!(load_i18n: true)
          Blackbox::Wired.activate!(boot: true)

          @workspace = CrownfallWiredWorkspace.new
          @interactions = CrownfallInteractionHierarchy.new
          @stack_manager = CrownfallBehaviorStackManager.new
          @prompt_enhancer = CrownfallPromptEnhancer.new(@stack_manager)

          @stack_manager.load_i18n! if load_i18n
          @active = true
          self
        end

        def active?
          @active
        end

        def register_agent(rts_agent)
          return unless @active
          @workspace.register_agent(rts_agent)
        end

        def enhance_prompt(base_prompt, agent, game_state)
          return base_prompt unless @active
          @prompt_enhancer.enhance(base_prompt, agent, game_state)
        end

        def start_game!(num_factions:)
          return unless @active
          @interactions.start_game!(num_factions, @workspace.wired_workspace)
        end

        def end_game!
          return unless @active
          @interactions.end_game!
        end

        def start_turn!(turn_number, factions)
          return unless @active
          @interactions.start_turn!(turn_number, factions.map(&:wired_agent).compact)
        end

        def end_turn!(turn_number)
          return unless @active
          @interactions.end_turn!(turn_number)
        end

        def advance_phase!(turn_number, phase)
          return unless @active
          @interactions.advance_checkpoint!(turn_number, phase)
        end

        def start_combat!(combat)
          return unless @active
          @interactions.start_combat!(combat, @workspace.wired_workspace)
        end

        def end_combat!(combat)
          return unless @active
          @interactions.end_combat!(combat)
        end

        def run_reflection!(factions)
          return unless @active
          @interactions.run_reflection!(factions.map(&:wired_agent).compact,
                                         @workspace.wired_workspace)
        end

        def apply_behavior_stack(wired_agent, phase, state)
          return state unless @active
          @stack_manager.apply_stack(wired_agent, phase, state)
        end
      end
    end
  end
end
