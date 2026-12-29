module Blackbox
  module VaultRace
    class DebugInspector
      def initialize(wired_engine)
        @engine = wired_engine
      end

      def dump_agent_state(agent_id)
        wired_agent = @engine.workspace.get_wired_agent(agent_id)
        return "No Wired agent for #{agent_id}" unless wired_agent

        lines = []
        lines << "=== #{agent_id} Behavioral State ==="

        ia_dim = Blackbox::Wired::DimensionIntegration.agent_dimension(wired_agent, :interaction_aware)
        if ia_dim&.respond_to?(:state)
          state = ia_dim.state
          lines << "  Team Synergy: #{state[:team_synergy]}"
          lines << "  Frustration: #{state[:frustration]}"
          lines << "  Rival Pressure: #{state[:rival_pressure]}"
          lines << "  Failed Attempt Streak: #{state[:failed_attempt_streak]}"
        end

        roles_dim = Blackbox::Wired::DimensionIntegration.agent_dimension(wired_agent, :roles)
        if roles_dim&.respond_to?(:state)
          lines << "  Role: #{roles_dim.state[:role]}"
          lines << "  Phase Modifier: #{roles_dim.state[:phase_modifier]}"
        end

        loc_dim = Blackbox::Wired::DimensionIntegration.agent_dimension(wired_agent, :loc)
        if loc_dim&.respond_to?(:state)
          lines << "  Current Room: #{loc_dim.state[:current_room]}"
          lines << "  Rooms Visited: #{loc_dim.state[:visited]&.size || 0}"
        end

        lines.join("\n")
      end

      def dump_team(team_agent_ids)
        team_agent_ids.map { |id| dump_agent_state(id) }.join("\n\n")
      end
    end
  end
end
