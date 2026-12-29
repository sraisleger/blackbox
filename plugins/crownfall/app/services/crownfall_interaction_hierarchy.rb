module Blackbox
  module Crownfall
    module WiredIntegration
      class CrownfallInteractionHierarchy
        attr_reader :ecosystem_interaction, :current_turn_interaction

        def initialize
          @ecosystem_interaction = nil
          @current_turn_interaction = nil
          @active_combats = []
        end

        def start_game!(num_factions, wired_workspace)
          @ecosystem_interaction = Blackbox::Wired::InteractionIntegration.create(
            type: :ecosystem,
            workspace: wired_workspace,
            participants: [],
            name: "crownfall_war",
            max_children: num_factions
          )
          Blackbox::Wired::InteractionIntegration.execute(@ecosystem_interaction)
        end

        def end_game!
          @ecosystem_interaction = nil
        end

        def start_turn!(turn_number, wired_agents)
          @current_turn_interaction = Blackbox::Wired::InteractionIntegration.create(
            type: :temporal,
            workspace: @ecosystem_interaction&.workspace,
            participants: wired_agents,
            name: "turn_#{turn_number}",
            checkpoints: [:diplomacy, :production, :movement_attack, :resolution]
          )
          Blackbox::Wired::InteractionIntegration.execute(@current_turn_interaction)
        end

        def end_turn!(turn_number)
          @current_turn_interaction = nil
          @active_combats.clear
        end

        def advance_checkpoint!(turn_number, phase)
          return unless @current_turn_interaction
          # Advance the TemporalInteraction to the next checkpoint
          EventBus.publish('crownfall.wired.checkpoint_advanced', {
            turn_number: turn_number,
            phase: phase.to_s
          })
        end

        def start_combat!(combat, wired_workspace)
          # Single battle: BaseInteraction scoped to attacker + defender only
          participants = [
            combat[:attacker].wired_agent,
            combat[:defender_wired_agent]
          ].compact

          combat_interaction = Blackbox::Wired::InteractionIntegration.create(
            type: :base,
            workspace: wired_workspace,
            participants: participants,
            name: "combat_#{combat[:attacker].id}_vs_#{combat[:defender_id]}_at_#{combat[:territory_id]}"
          )
          @active_combats << combat_interaction
        end

        def end_combat!(combat)
          @active_combats.pop
        end

        def run_reflection!(wired_agents, wired_workspace)
          # Post-resolution ReflectiveInteraction: factions update grudge/trust memory
          reflection = Blackbox::Wired::InteractionIntegration.create(
            type: :reflective,
            workspace: wired_workspace,
            participants: wired_agents,
            name: "post_resolution_reflection"
          )
          Blackbox::Wired::InteractionIntegration.execute(reflection)
        end
      end
    end
  end
end
