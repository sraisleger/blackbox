module Blackbox
  module Crownfall
    module WiredIntegration
      class CrownfallPromptEnhancer
        def initialize(stack_manager)
          @stack_manager = stack_manager
        end

        def enhance(base_prompt, rts_agent, game_state)
          return base_prompt unless Blackbox::Wired.active?

          wired_agent = rts_agent.wired_agent
          return base_prompt unless wired_agent

          # Apply phase-specific BehaviorStack to get effective state
          effective_state = @stack_manager.apply_stack(
            wired_agent, game_state.phase,
            { turn: game_state.turn_number, era: game_state.era,
              treasury: rts_agent.treasury, territory_count: rts_agent.territories.size }
          )

          # Build behavioral context section
          behavioral_context = build_behavioral_context(effective_state, game_state.phase)

          # Inject into prompt before the output format section
          base_prompt + "\n\n---\n\n## Behavioral Context\n#{behavioral_context}"
        end

        private

        def build_behavioral_context(state, phase)
          lines = []
          lines << "Phase Pressure: #{state[:pressure_trend] || 'normal'}"
          lines << "Resource Pressure: #{state[:resource_pressure]&.round(2) || 'n/a'}"
          lines << "Stance: #{state[:stance] || 'neutral'}"
          if state[:trust]
            lines << "Trust Assessment: #{format_trust(state[:trust])}"
          end
          if state[:momentum]
            lines << "Momentum: #{state[:momentum] > 0 ? 'winning' : 'losing'} streak"
          end
          lines.join("\n")
        end

        def format_trust(trust)
          trust.map { |faction, score| "#{faction}: #{score > 0.5 ? 'trusted' : 'distrusted'}" }.join(', ')
        end
      end
    end
  end
end
