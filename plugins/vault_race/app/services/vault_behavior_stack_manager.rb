module Blackbox
  module VaultRace
    module WiredIntegration
      class VaultBehaviorStackManager
        PHASE_PATHS = {
          exploration: 'vault.exploration',
          deduction: 'vault.deduction',
          time_pressure: 'vault.time_pressure',
          endgame: 'vault.endgame'
        }.freeze

        attr_reader :stacks, :i18n_loaded

        def initialize
          @stacks = {}
          @i18n_loaded = false
        end

        def load_i18n!(base_path: nil)
          return if @i18n_loaded

          Blackbox::Wired.activate!(boot: true)

          require 'i18n'
          yaml_path = File.expand_path(
            'config/locales/wired_vault_race.en.yml',
            base_path || File.expand_path('../../../..', __dir__)
          )

          unless I18n.load_path.include?(yaml_path)
            I18n.load_path << yaml_path
          end
          I18n.reload!

          begin
            ::Wired::I18n::LocationLoader.load!(
              router: ::Wired::Routing::StackRegistry,
              base_path: base_path || File.expand_path('../../../..', __dir__),
              load_path_globs: ['config/locales/wired_vault_race.*.yml']
            )
          rescue => e
            warn "[VaultWired] LocationLoader error: #{e.message}"
          end

          @i18n_loaded = true
          build_stacks!
        end

        def build_stacks!
          PHASE_PATHS.each do |phase, path|
            stack = build_stack_for_phase(phase, path)
            @stacks[phase] = stack if stack
          end
        end

        def get_stack(phase)
          @stacks[phase] || build_stack_for_phase(phase, PHASE_PATHS[phase])
        end

        def apply_stack(wired_agent, phase, state = {})
          stack = get_stack(phase)
          return state unless stack && !stack.empty?

          base_state = wired_agent.profile_state.merge(state)
          base_state[:agent] = wired_agent
          base_state[:phase] = phase
          stack.call(base_state)
        end

        private

        def build_stack_for_phase(phase, path)
          stack = ::Wired::Layers::BehaviorStack.new("vault_#{phase}")

          layers_for_phase(phase).each do |entry|
            type = entry[:type]
            opts = entry.reject { |k, _| k == :type }
            layer = Blackbox::Wired::BehaviorStackIntegration.build_layer(type, **opts)
            stack.add_layer(layer) if layer
          end

          stack
        end

        def layers_for_phase(phase)
          case phase
          when :exploration
            [
              { type: :focus, amplification: 0.6 },
              { type: :creativity, amplification: 0.5 },
              { type: :environmental }
            ]
          when :deduction
            [
              { type: :role_overlay },
              { type: :focus, amplification: 0.75 },
              { type: :environmental }
            ]
          when :time_pressure
            [
              { type: :environmental },
              { type: :collective },
              { type: :adaptive }
            ]
          when :endgame
            [
              { type: :role_overlay },
              { type: :constraint_relax },
              { type: :adaptive }
            ]
          else
            []
          end
        end
      end
    end
  end
end
