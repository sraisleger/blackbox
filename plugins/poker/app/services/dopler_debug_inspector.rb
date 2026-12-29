module Blackbox
  module Poker
    module WiredIntegration
      class WiredDebugInspector
        attr_reader :engine

        def initialize(engine)
          @engine = engine
        end

        def inspect_agent(player_id)
          wired_agent = engine.get_wired_agent(player_id)
          return nil unless wired_agent

          {
            agent_id: wired_agent.id,
            dimensions: inspect_dimensions(wired_agent),
            effective_state: inspect_effective_state(wired_agent)
          }
        end

        def inspect_dimensions(wired_agent)
          dims = wired_agent.profile.dimensions
          dims.map do |key, dim|
            state = dim.current_state
            {
              name: key,
              type: dim.class.name,
              state: state
            }
          end
        end

        def inspect_effective_state(wired_agent)
          state = wired_agent.effective_state rescue nil
          state || wired_agent.profile_state || {}
        end

        def inspect_stack_state(player_id, street)
          wired_agent = engine.get_wired_agent(player_id)
          return nil unless wired_agent

          state = engine.apply_behavior_stack(wired_agent, street, {})
          {
            street: street,
            state_keys: state.keys,
            state: state
          }
        end

        def inspect_interactions
          {
            ecosystem: engine.interactions.ecosystem_interaction&.interaction_id,
            temporal: engine.interactions.temporal_interactions.map do |hn, ti|
              { hand_number: hn, interaction_id: ti.interaction_id, status: ti.status }
            end
          }
        end

        def full_report(player_id = nil)
          lines = []
          lines << "=== Wired Debug Report ==="
          lines << "Engine active: #{engine.active?}"
          lines << "i18n loaded: #{engine.stack_manager.i18n_loaded}"
          lines << "Agents registered: #{engine.workspace.wired_agents.size}"
          lines << ""

          inter = inspect_interactions
          lines << "Interactions:"
          lines << "  Ecosystem: #{inter[:ecosystem] || 'none'}"
          inter[:temporal].each do |t|
            lines << "  Hand #{t[:hand_number]}: #{t[:interaction_id]} (#{t[:status]})"
          end
          lines << ""

          if player_id
            agent_info = inspect_agent(player_id)
            if agent_info
              lines << "Agent: #{player_id}"
              agent_info[:dimensions].each do |d|
                lines << "  #{d[:name]} (#{d[:type].split('::').last}):"
                d[:state].each do |k, v|
                  lines << "    #{k}: #{v.inspect}"
                end
              end
              lines << ""
              lines << "Effective state keys: #{(agent_info[:effective_state] || {}).keys.inspect}"
            else
              lines << "Agent #{player_id} not found"
            end
          end

          lines.join("\n")
        end
      end
    end
  end
end
