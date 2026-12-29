module Blackbox
  module Poker
    module WiredIntegration
      class PokerBehaviorStackManager
        STREET_PATHS = {
          preflop: 'poker.table.preflop',
          flop: 'poker.table.flop',
          turn: 'poker.table.turn',
          river: 'poker.table.river',
          showdown: 'poker.table.showdown'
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
            'config/locales/poker.en.yml',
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
              load_path_globs: ['config/locales/poker.*.yml']
            )
          rescue => e
            warn "[PokerWired] LocationLoader error: #{e.message}"
          end

          @i18n_loaded = true
          build_stacks!
        end

        def build_stacks!
          STREET_PATHS.each do |street, path|
            stack = build_stack_for_street(street, path)
            @stacks[street] = stack if stack
          end
        end

        def get_stack(street)
          @stacks[street] || build_stack_for_street(street, STREET_PATHS[street])
        end

        def apply_to_agent(wired_agent, street, extra_state = {})
          stack = get_stack(street)
          return extra_state unless stack && !stack.empty?

          base_state = wired_agent.profile_state.merge(extra_state)
          base_state[:agent] = wired_agent
          base_state[:street] = street
          stack.call(base_state)
        end

        SHORT_PROFILE_NAMES = {
          'tight_aggressive' => 'tag',
          'loose_aggressive' => 'lag',
          'tight_passive' => 'rock',
          'loose_passive' => 'station',
          'gto_balanced' => 'gto',
          'maniac' => 'maniac'
        }.freeze

        def street_instructions(profile_name, street)
          return nil unless @i18n_loaded

          short_name = SHORT_PROFILE_NAMES[profile_name.to_s] || profile_name.to_s
          path = STREET_PATHS[street]
          ::I18n.t("#{path}.roles.#{short_name}.instructions", default: nil)
        end

        private

        def build_stack_for_street(street, path)
          stack = ::Wired::Layers::BehaviorStack.new("poker_#{street}")

          layers_for_street(street).each do |entry|
            type = entry[:type]
            opts = entry.reject { |k, _| k == :type }
            layer = Blackbox::Wired::BehaviorStackIntegration.build_layer(type, **opts)
            stack.add_layer(layer) if layer
          end

          stack
        end

        def layers_for_street(street)
          case street
          when :preflop
            [
              { type: :role_overlay },
              { type: :focus, amplification: 0.8 },
              { type: :environmental }
            ]
          when :flop
            [
              { type: :role_overlay },
              { type: :creativity, amplification: 0.6 },
              { type: :environmental }
            ]
          when :turn
            [
              { type: :role_overlay },
              { type: :focus, amplification: 0.7 },
              { type: :adaptive }
            ]
          when :river
            [
              { type: :role_overlay },
              { type: :constraint_relax },
              { type: :adaptive }
            ]
          when :showdown
            [
              { type: :role_overlay }
            ]
          else
            []
          end
        end
      end
    end
  end
end
