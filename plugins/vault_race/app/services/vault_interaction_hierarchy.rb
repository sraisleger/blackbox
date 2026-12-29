module Blackbox
  module VaultRace
    module WiredIntegration
      class VaultInteractionHierarchy
        attr_reader :ecosystem_interaction, :team_interactions

        def initialize
          @ecosystem_interaction = nil
          @team_interactions = {}
        end

        def start_race!(team_count, wired_workspace)
          @ecosystem_interaction = Blackbox::Wired::InteractionIntegration.create(
            type: :ecosystem,
            workspace: wired_workspace,
            participants: [],
            name: "vault_race",
            max_children: team_count
          )
          Blackbox::Wired::InteractionIntegration.execute(@ecosystem_interaction)
        end

        def end_race!
          @ecosystem_interaction = nil
          @team_interactions.clear
        end

        def start_team_run!(team_id, wired_agents)
          @team_interactions[team_id] = Blackbox::Wired::InteractionIntegration.create(
            type: :temporal,
            workspace: @ecosystem_interaction&.workspace,
            participants: wired_agents,
            name: "#{team_id}_run",
            checkpoints: [:exploration, :deduction, :time_pressure, :endgame]
          )
          Blackbox::Wired::InteractionIntegration.execute(@team_interactions[team_id])
        end

        def advance_checkpoint!(team_id, phase)
          return unless @team_interactions[team_id]
          EventBus.publish('vault_race.wired.checkpoint_advanced', {
            team_id: team_id, phase: phase.to_s
          })
        end

        def run_reflection!(wired_agents, wired_workspace)
          reflection = Blackbox::Wired::InteractionIntegration.create(
            type: :reflective,
            workspace: wired_workspace,
            participants: wired_agents,
            name: "post_phase_reflection"
          )
          Blackbox::Wired::InteractionIntegration.execute(reflection)
        end
      end
    end
  end
end
