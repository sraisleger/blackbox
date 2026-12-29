# frozen_string_literal: true

module Tools
  # Demo tool that exercises the Tool::BaseTool + Tool::Registry pipeline,
  # EventBus event publishing, and workspace permission checks.
  class DemoTool < Blackbox::Tool::BaseTool
    self.tool_name = "demo_status_check"
    self.tool_description = "Returns a status snapshot of the current workspace, agent registry, and plugin system."

    parameter :scope, type: "string", description: "What to inspect: workspace, agents, plugins, or all", required: false

    def self.execute(scope: "all", **_args)
      result = {}

      if scope == "all" || scope == "workspace"
        result[:workspace] = {
          root_path: defined?(Blackbox::Workspace) ? "available" : "not_loaded",
          event_bus_events: Blackbox::EventBus.recent_events(5).map(&:name)
        }
      end

      if scope == "all" || scope == "agents"
        result[:agents] = {
          registry_loaded: defined?(Blackbox::Agent::Registry),
          tool_registry: Blackbox::Tool::Registry.list
        }
      end

      if scope == "all" || scope == "plugins"
        result[:plugins] = {
          count: Blackbox::PluginSystem.registry.count,
          identifiers: Blackbox::PluginSystem.registry.all.map(&:identifier),
          interaction_types: defined?(InteractionPlugin) ? InteractionPlugin.all_types : [],
          tool_types: defined?(ToolPlugin) ? ToolPlugin.all_types : [],
          agent_types: defined?(AgentPlugin) ? AgentPlugin.all_types : [],
          behavior_types: defined?(BehaviorPlugin) ? BehaviorPlugin.all_types : []
        }
      end

      Blackbox::EventBus.publish("demo.tool_executed", { scope: scope, result_keys: result.keys })
      result
    end

    def self.allowed?(_workspace)
      true
    end
  end
end
