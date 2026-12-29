module Blackbox
  module Crownfall
    module WiredIntegration
      class CrownfallBehaviorStackManager
        attr_reader :stacks

        def initialize
          @stacks = {}
          @loaded = false
        end

        def load_i18n!
          return if @loaded
          path = File.expand_path('../../../config/locales/wired_crownfall.en.yml', __dir__)
          if File.exist?(path)
            require 'yaml'
            data = YAML.load_file(path)
            if data && data['en'] && data['en']['wired_locations'] && data['en']['wired_locations']['crownfall']
              @stacks = data['en']['wired_locations']['crownfall']
            end
          end
          @loaded = true
        rescue => e
          Blackbox::EventBus.publish('crownfall.wired_error', { error: "i18n load failed: #{e.message}" })
          @loaded = true
        end

        def apply_stack(wired_agent, phase, state)
          return state unless Blackbox::Wired.active?

          phase_config = @stacks[phase.to_s] || @stacks[phase]
          return state unless phase_config

          factors = phase_config['environmental_factors'] || {}
          result = state.dup

          factors.each do |key, val|
            result[key.to_sym] = val
          end

          result[:stance] = determine_stance(wired_agent, state)
          result[:pressure_trend] = factors['pressure_trend'] || 'normal'
          result[:resource_pressure] = factors['resource_pressure'] || 0.0

          result
        end

        private

        def determine_stance(wired_agent, state)
          territory_count = state[:territory_count] || 0
          if territory_count < 3
            :desperate
          elsif territory_count > 8
            :dominant
          else
            :contested
          end
        end
      end
    end
  end
end
