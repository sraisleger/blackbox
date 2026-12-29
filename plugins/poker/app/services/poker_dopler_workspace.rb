require_relative '../../../../lib/blackbox/wired'

module Blackbox
  module Poker
    module WiredIntegration
      class PokerWiredWorkspace
        attr_reader :wired_workspace, :wired_agents, :profile_map

        def initialize(name = 'poker_game')
          Blackbox::Wired.activate!(boot: true)
          @wired_workspace = ::Wired::Workspace.new(name)
          @wired_agents = {}
          @profile_map = {}
        end

        def register_poker_agent(poker_agent)
          wired_agent = ::Wired::Agent.new(
            id: poker_agent.id,
            name: poker_agent.name,
            workspace: @wired_workspace
          )

          seed_dimensions(wired_agent, poker_agent)
          @wired_workspace.register_agent(wired_agent)
          @wired_agents[poker_agent.id] = wired_agent
          @profile_map[poker_agent.id] = poker_agent
          wired_agent
        end

        def get_wired_agent(poker_agent_id)
          @wired_agents[poker_agent_id]
        end

        def all_wired_agents
          @wired_agents.values
        end

        def tick!
          @wired_workspace.tick!
        end

        private

        def seed_dimensions(wired_agent, poker_agent)
          profile = wired_agent.profile
          profile_name = poker_agent.profile_name
          traits = poker_agent_profile_traits(profile_name)

          seed_pref_dimension(profile, traits)
          seed_identity_dimension(profile, poker_agent)
          seed_roles_dimension(profile, poker_agent)
          seed_cuffs_dimension(profile, traits)
          seed_interaction_aware_dimension(profile)
          seed_loc_dimension(profile, poker_agent)
        end

        def seed_pref_dimension(profile, traits)
          dim = ::Wired::Dimensions::PrefDimension.new(profile, {})
          dim.set_preference(:playing_style, traits[:style] || :balanced)
          dim.set_preference(:aggression, traits[:aggression] || 0.5)
          dim.set_preference(:looseness, traits[:looseness] || 0.5)
          dim.set_preference(:bluff_frequency, traits[:bluff_frequency] || 0.3)
          profile.add_dimension(:pref, dim)
        end

        def seed_identity_dimension(profile, poker_agent)
          dim = ::Wired::Dimensions::IdentityDimension.new(profile, {})
          dim.join_group(:poker_table)
          dim.register_to_system(:poker_game, poker_agent.id)
          profile.add_dimension(:identity, dim)
        end

        def seed_roles_dimension(profile, poker_agent)
          dim = ::Wired::Dimensions::RolesDimension.new(profile, {})
          profile.add_dimension(:roles, dim)
        end

        def seed_cuffs_dimension(profile, traits)
          dim = ::Wired::Dimensions::CuffsDimension.new(profile, {})
          profile.add_dimension(:cuffs, dim)
        end

        def seed_interaction_aware_dimension(profile)
          dim = ::Wired::Dimensions::InteractionAwareDimension.new(profile, {})
          profile.add_dimension(:interaction_aware, dim)
        end

        def seed_loc_dimension(profile, poker_agent)
          dim = ::Wired::Dimensions::LocDimension.new(profile, {})
          dim.enter_space(:poker_table)
          profile.add_dimension(:loc, dim)
        end

        def poker_agent_profile_traits(profile_name)
          profile_mod = Blackbox::Poker::Profiles[profile_name.to_sym]
          return {} unless profile_mod

          {
            style: profile_name.to_sym,
            aggression: profile_mod::TRAITS[:aggression],
            looseness: profile_mod::TRAITS[:looseness],
            bluff_frequency: profile_mod::TRAITS[:bluff_frequency]
          }
        rescue
          {}
        end
      end
    end
  end
end
