module Blackbox
  module VaultRace
    module WiredIntegration
      class VaultWiredWorkspace
        attr_reader :wired_workspace, :wired_agents

        def initialize
          @wired_workspace = ::Wired::Workspace.new("vault_race")
          @wired_agents = {}
        end

        def register_agent(escape_agent)
          wired_agent = ::Wired::Agent.new(id: escape_agent.id, name: escape_agent.name)
          seed_dimensions(wired_agent, escape_agent)
          @wired_workspace.register_agent(wired_agent)
          @wired_agents[escape_agent.id] = wired_agent
          escape_agent.instance_variable_set(:@wired_agent, wired_agent)
          wired_agent
        end

        def get_wired_agent(agent_id) = @wired_agents[agent_id]

        private

        def seed_dimensions(wired_agent, escape_agent)
          profile = escape_agent.profile
          profile_data = profile.respond_to?(:metadata) ? profile.metadata : {}

          Blackbox::Wired::DimensionIntegration.create_dimension(
            :pref, wired_agent.profile,
            profile_data.dig(:pref_dimension) || {}
          )

          Blackbox::Wired::DimensionIntegration.create_dimension(
            :identity, wired_agent.profile,
            { agent_name: escape_agent.name, team: escape_agent.team_id, role: escape_agent.role }
          )

          Blackbox::Wired::DimensionIntegration.create_dimension(
            :loc, wired_agent.profile,
            { current_room: escape_agent.current_room_id, visited: [], distance_to_exit: nil }
          )

          Blackbox::Wired::DimensionIntegration.create_dimension(
            :roles, wired_agent.profile,
            { role: escape_agent.role, phase_modifier: nil }
          )

          Blackbox::Wired::DimensionIntegration.create_dimension(
            :cuffs, wired_agent.profile,
            { requires_items: true, requires_clues: true, max_hint_tiers: 3 }
          )

          Blackbox::Wired::DimensionIntegration.create_dimension(
            :interaction_aware, wired_agent.profile,
            { team_synergy: 0.5, frustration: 0.0, rival_pressure: :even,
              failed_attempt_streak: 0 }
          )
        end
      end
    end
  end
end
