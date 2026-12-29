module Blackbox
  module Poker
    module WiredIntegration
      class PokerWiredPromptEnhancer
        attr_reader :stack_manager

        def initialize(stack_manager)
          @stack_manager = stack_manager
        end

        def enhance(prompt, poker_agent, wired_agent, game_state)
          sections = []

          behavioral_state = compute_behavioral_state(wired_agent, game_state)
          sections << behavioral_state_section(behavioral_state) if behavioral_state.any?

          street_instructions = @stack_manager.street_instructions(
            poker_agent.profile_name,
            game_state.street
          )
          sections << street_instructions_section(street_instructions) if street_instructions

          dim_context = dimension_context(wired_agent)
          sections << dimension_section(dim_context) if dim_context.any?

          pressure = pressure_analysis(behavioral_state, game_state)
          sections << pressure_section(pressure) if pressure

          enhanced = sections.join("\n\n")
          enhanced.empty? ? prompt : "#{prompt}\n\n---\n\n## Behavioral Context\n\n#{enhanced}"
        end

        private

        def compute_behavioral_state(wired_agent, game_state)
          state = @stack_manager.apply_to_agent(
            wired_agent,
            game_state.street,
            {
              pot: game_state.pot,
              current_bet: game_state.current_bet,
              stack: game_state.stack,
              position: game_state.position,
              hand_number: game_state.hand_number
            }
          )
          state.reject { |k, _| [:agent, :street].include?(k) }
        rescue => e
          {}
        end

        def behavioral_state_section(state)
          lines = state.map { |k, v| "- #{k}: #{format_value(v)}" }
          "### Effective Behavioral State\n#{lines.join("\n")}"
        end

        def street_instructions_section(instructions)
          "### Street-Specific Guidance\n#{instructions.strip}"
        end

        def dimension_context(wired_agent)
          context = {}
          profile = wired_agent.profile

          if profile&.respond_to?(:dimension)
            pref = profile.dimension(:pref)
            if pref
              prefs = pref.current_state.dig(:preferences, :global)
              context[:playing_style] = prefs[:playing_style] if prefs
              context[:aggression_level] = prefs[:aggression] if prefs
              context[:looseness] = prefs[:looseness] if prefs
            end

            identity = profile.dimension(:identity)
            if identity
              id_state = identity.current_state
              context[:group_memberships] = id_state[:group_memberships] if id_state[:group_memberships]&.any?
            end

            cuffs = profile.dimension(:cuffs)
            if cuffs
              cuff_state = cuffs.current_state
              context[:penalty_multiplier] = cuff_state[:penalty_multiplier] if cuff_state[:penalty_multiplier] != 1.0
            end
          end

          context
        end

        def dimension_section(context)
          lines = context.map { |k, v| "- #{k}: #{format_value(v)}" }
          "### Dimensional Context\n#{lines.join("\n")}"
        end

        def pressure_analysis(state, game_state)
          pressures = []

          stack_pressure = if game_state.stack < 200
            "HIGH — short stack, survival mode"
          elsif game_state.stack < 500
            "MEDIUM — moderate pressure"
          else
            "LOW — comfortable stack"
          end
          pressures << "- Resource pressure: #{stack_pressure}"

          if state[:focus_level]
            pressures << "- Focus level: #{state[:focus_level]} (#{state[:focus_level] > 0.7 ? 'narrow attention' : 'broad attention'})"
          end

          if state[:creativity_boost]
            pressures << "- Creativity boost: #{state[:creativity_boost]} (#{state[:creativity_boost] > 0.5 ? 'creative play encouraged' : 'standard play'})"
          end

          if state[:relaxation_factor]
            pressures << "- Constraint relaxation: #{state[:relaxation_factor]} (bluffing is more viable)"
          end

          pressures.any? ? "### Pressure Analysis\n#{pressures.join("\n")}" : nil
        end

        def pressure_section(pressure)
          pressure
        end

        def format_value(value)
          case value
          when Float
            value.round(2).to_s
          when Array
            value.join(", ")
          when Hash
            value.map { |k, v| "#{k}=#{v}" }.join(", ")
          else
            value.to_s
          end
        end
      end
    end
  end
end
