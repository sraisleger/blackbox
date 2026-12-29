module Blackbox
  module VaultRace
    module WiredIntegration
      class VaultPromptEnhancer
        def initialize(stack_manager)
          @stack_manager = stack_manager
        end

        def enhance(base_prompt, escape_agent, room_state)
          return base_prompt unless Blackbox::Wired.active?

          wired_agent = escape_agent.wired_agent
          return base_prompt unless wired_agent

          effective_state = @stack_manager.apply_stack(
            wired_agent, room_state.phase,
            { tick: room_state.tick, role: escape_agent.role,
              team_id: escape_agent.team_id }
          )

          behavioral_context = build_behavioral_context(effective_state, room_state)
          base_prompt + "\n\n---\n\n## Behavioral Context\n#{behavioral_context}"
        end

        private

        def build_behavioral_context(state, room_state)
          lines = []
          lines << "Phase Pressure: #{state[:pressure_trend] || 'normal'}"
          lines << "Team Synergy: #{state[:team_synergy]&.round(2) || 'n/a'}"
          lines << "Frustration: #{state[:frustration]&.round(2) || 'n/a'}"

          rp = room_state.rival_pressure
          if rp && rp[:ahead_or_behind] != :even
            direction = rp[:ahead_or_behind] == :ahead ? "ahead of" : "behind"
            lines << "Rival Signal: Your team is #{direction} the other team (gap: #{rp[:gap_estimate]})"
          end

          if state[:rival_bias]
            bias = state[:rival_bias] == :risk_up ?
              "Consider taking calculated risks — time matters" :
              "You have time to verify before committing"
            lines << "Strategy Bias: #{bias}"
          end

          lines.join("\n")
        end
      end
    end
  end
end
