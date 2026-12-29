module Blackbox
  module Crownfall
    module WiredIntegration
      class CrownfallWiredWorkspace
        attr_reader :wired_workspace, :wired_agents

        def initialize
          @wired_workspace = ::Wired::Workspace.new("crownfall")
          @wired_agents = {}
        end

        def register_agent(rts_agent)
          # Create a Wired::Agent from the RTSAgent
          wired_agent = ::Wired::Agent.new(
            id: rts_agent.id,
            name: rts_agent.name
          )

          # Seed dimensions with wargame-relevant state
          seed_dimensions(wired_agent, rts_agent)

          @wired_workspace.register_agent(wired_agent)
          @wired_agents[rts_agent.id] = wired_agent
          rts_agent.instance_variable_set(:@wired_agent, wired_agent)

          wired_agent
        end

        def get_wired_agent(faction_id)
          @wired_agents[faction_id]
        end

        private

        def seed_dimensions(wired_agent, rts_agent)
          profile = rts_agent.profile
          profile_data = profile.respond_to?(:metadata) ? profile.metadata : {}

          # PrefDimension — doctrine/playstyle from profile metadata
          pref_data = profile_data.dig(:pref_dimension) || {}
          WiredIntegration::DimensionIntegration.create_dimension(
            :pref, wired_agent.profile, pref_data
          )

          # IdentityDimension — faction banner and reputation
          WiredIntegration::DimensionIntegration.create_dimension(
            :identity, wired_agent.profile,
            { faction_name: rts_agent.name, banner: rts_agent.profile_name,
              reputation: :neutral }
          )

          # LocDimension — territory holdings and frontier exposure
          WiredIntegration::DimensionIntegration.create_dimension(
            :loc, wired_agent.profile,
            { territories: [], frontiers: [], region_control: {} }
          )

          # RolesDimension — current stance (shifts turn to turn)
          WiredIntegration::DimensionIntegration.create_dimension(
            :roles, wired_agent.profile,
            { stance: :neutral, last_stance: :neutral }
          )

          # CuffsDimension — supply/unit-cap constraints
          WiredIntegration::DimensionIntegration.create_dimension(
            :cuffs, wired_agent.profile,
            { unit_cap: 100, upkeep_per_unit: 1, treasury_floor: 0 }
          )

          # InteractionAwareDimension — grudge/trust memory per rival
          WiredIntegration::DimensionIntegration.create_dimension(
            :interaction_aware, wired_agent.profile,
            { grudges: {}, trust: {}, betrayal_history: [], momentum: 0 }
          )
        end
      end
    end
  end
end
