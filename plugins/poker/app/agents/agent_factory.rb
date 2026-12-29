require_relative 'poker_agent'
require_relative 'profiles/profiles'

module Blackbox
  module Poker
    module AgentAdapter
      class AgentFactory
        def self.create(seat:, stack:, profile:, provider: nil, model: nil, name: nil, wired_engine: nil)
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
          agent_name = name || "#{profile_name}_#{seat}"
          agent_id = "#{profile_name}_#{seat}"

          PokerAgent.new(
            id: agent_id,
            name: agent_name,
            seat: seat,
            stack: stack,
            profile: actor_profile,
            provider: provider,
            model: model,
            wired_engine: wired_engine
          )
        end

        def self.create_lineup(num_players:, stack:, provider: nil, models: nil, wired_engine: nil)
          profiles = Profiles::ALL_PROFILES.take(num_players)
          profiles.each_with_index.map do |profile_mod, i|
            model = models&.dig(i)
            create(
              seat: i,
              stack: stack,
              profile: profile_mod,
              provider: provider,
              model: model,
              name: "#{profile_mod::NAME}_#{i}",
              wired_engine: wired_engine
            )
          end
        end

        def self.create_mixed_lineup(configs:, stack:, wired_engine: nil)
          configs.each_with_index.map do |config, i|
            provider = config[:provider]
            if !provider && config[:model] && defined?(Blackbox::LLM::Provider)
              provider = Blackbox::LLM::Provider.new(model: config[:model])
            end

            create(
              seat: i,
              stack: stack,
              profile: config[:profile],
              provider: provider,
              model: config[:model],
              name: config[:name],
              wired_engine: wired_engine
            )
          end
        end
      end
    end
  end
end
