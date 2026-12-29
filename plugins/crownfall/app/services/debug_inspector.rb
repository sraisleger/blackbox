module Blackbox
  module Crownfall
    class DebugInspector
      def initialize(wired_engine)
        @engine = wired_engine
      end

      def dump_faction_state(faction_id)
        wired_agent = @engine.workspace.get_wired_agent(faction_id)
        return "No Wired agent for #{faction_id}" unless wired_agent

        lines = []
        lines << "=== #{faction_id} Behavioral State ==="

        # InteractionAware: grudge/trust matrix
        ia_dim = Blackbox::Wired::DimensionIntegration.agent_dimension(wired_agent, :interaction_aware)
        if ia_dim&.respond_to?(:state)
          state = ia_dim.state
          lines << "  Trust: #{state[:trust].inspect}"
          lines << "  Grudges: #{state[:grudges].inspect}"
          lines << "  Momentum: #{state[:momentum]}"
        end

        # Roles: current stance
        roles_dim = Blackbox::Wired::DimensionIntegration.agent_dimension(wired_agent, :roles)
        if roles_dim&.respond_to?(:state)
          lines << "  Stance: #{roles_dim.state[:stance]}"
        end

        lines.join("\n")
      end

      def dump_all_factions
        @engine.workspace.wired_agents.keys.map { |id| dump_faction_state(id) }.join("\n\n")
      end
    end
  end
end
