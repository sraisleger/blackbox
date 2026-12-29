require_relative '../../../../lib/blackbox/wired'
require_relative 'vault_wired_workspace'
require_relative 'vault_interaction_hierarchy'
require_relative 'vault_behavior_stack_manager'
require_relative 'vault_prompt_enhancer'

module Blackbox
  module VaultRace
    module WiredIntegration
      class VaultWiredEngine
        attr_reader :workspace, :interactions, :stack_manager, :prompt_enhancer, :active

        def initialize
          @active = false
        end

        def activate!(load_i18n: true)
          Blackbox::Wired.activate!(boot: true)

          @workspace = VaultWiredWorkspace.new
          @interactions = VaultInteractionHierarchy.new
          @stack_manager = VaultBehaviorStackManager.new
          @prompt_enhancer = VaultPromptEnhancer.new(@stack_manager)

          @stack_manager.load_i18n! if load_i18n
          @active = true
          self
        end

        def active? = @active

        def register_agent(escape_agent)
          return unless @active
          @workspace.register_agent(escape_agent)
        end

        def enhance_prompt(base_prompt, agent, room_state)
          return base_prompt unless @active
          @prompt_enhancer.enhance(base_prompt, agent, room_state)
        end

        def start_race!(team_count)
          return unless @active
          @interactions.start_race!(team_count, @workspace.wired_workspace)
        end

        def end_race!
          return unless @active
          @interactions.end_race!
        end

        def start_team_run!(team_id, agents)
          return unless @active
          @interactions.start_team_run!(team_id, agents.map(&:wired_agent).compact)
        end

        def advance_phase!(team_id, phase)
          return unless @active
          @interactions.advance_checkpoint!(team_id, phase)
        end

        def run_reflection!(agents)
          return unless @active
          @interactions.run_reflection!(agents.map(&:wired_agent).compact,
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
