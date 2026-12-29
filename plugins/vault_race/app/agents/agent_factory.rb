require_relative 'escape_agent'
require_relative 'profiles/profiles'

module Blackbox
  module VaultRace
    module AgentFactory
      class << self
        def create(team_id:, agent_index:, role:, profile:, provider: nil,
                   wired_engine: nil, starting_room:, model: nil, name: nil)
          profile_mod = if profile.is_a?(Module)
            profile
          elsif profile.is_a?(Symbol) || profile.is_a?(String)
            Profiles[profile]
          else
            profile
          end

          raise ArgumentError, "Unknown profile: #{profile}" unless profile_mod

          actor_profile = if profile_mod.respond_to?(:build_profile)
            profile_mod.build_profile
          else
            profile_mod
          end

          profile_name = if profile_mod.respond_to?(:const_defined?, false) && profile_mod.const_defined?(:NAME, false)
            profile_mod::NAME
          else
            profile_mod.to_s
          end

          agent_name = name || "#{profile_name}_#{team_id}_#{agent_index}"
          agent_id = "#{profile_name}_#{team_id}_#{agent_index}"

          EscapeAgent.new(
            id: agent_id,
            name: agent_name,
            role: role,
            team_id: team_id,
            current_room_id: starting_room,
            profile: actor_profile,
            profile_name: profile_name,
            provider: provider,
            wired_engine: wired_engine
          )
        end

        def create_team(team_id:, roles:, provider: nil, wired_engine: nil,
                        starting_room:, models: nil)
          roles.each_with_index.map do |role, i|
            profile_mod = Profiles[role]
            model = models&.dig(i)
            create(
              team_id: team_id,
              agent_index: i,
              role: role,
              profile: profile_mod,
              provider: provider,
              wired_engine: wired_engine,
              starting_room: starting_room,
              model: model
            )
          end
        end
      end
    end
  end
end
