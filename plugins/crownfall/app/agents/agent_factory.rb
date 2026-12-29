module Blackbox
  module Crownfall
    module AgentFactory
      class << self
        def create(faction_index:, treasury:, profile:, workspace: nil,
                   provider: nil, wired_engine: nil, model: nil, name: nil)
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
          elsif profile_mod.is_a?(Blackbox::Actor::Profile)
            profile_mod.name
          else
            profile_mod.to_s
          end

          agent_name = name || "#{profile_name}_#{faction_index}"
          agent_id = "#{profile_name}_#{faction_index}"

          RTSAgent.new(
            id: agent_id,
            name: agent_name,
            seat: faction_index,
            faction_id: agent_id,
            profile: actor_profile,
            profile_name: profile_name,
            provider: provider,
            wired_engine: wired_engine,
            starting_treasury: treasury
          )
        end

        def create_lineup(num_factions:, treasury:, provider: nil, wired_engine: nil)
          profiles = Profiles::ALL_PROFILES.take(num_factions)
          profiles.each_with_index.map do |profile_mod, i|
            create(
              faction_index: i,
              treasury: treasury,
              profile: profile_mod,
              provider: provider,
              wired_engine: wired_engine,
              name: "#{profile_mod::NAME}_#{i}"
            )
          end
        end
      end
    end
  end
end
