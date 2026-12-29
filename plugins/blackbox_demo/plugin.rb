# frozen_string_literal: true

# Blackbox Demo Plugin — exercises every subsystem integration
# Tests: PluginSystem, Workspace, EventBus, Agent, Tool::Registry,
# Work::Interactions, Wired (behavior stacks, clocks, dimensions),
# LLM::Provider resolution, Plugin AR model + DB sync.
#
# App files are loaded by the test runner or via autoload paths.

Blackbox::PluginSystem.register("blackbox_demo") do
  name "Blackbox Demo"
  version "1.0.0"
  author "Blackbox"
  description "Comprehensive integration test plugin that exercises all Blackbox + Wired subsystems"
  icon "fa-solid fa-vial"
  category [:interaction, :tool, :agent, :behavior]

  add_interaction "DemoInteraction"
  add_tool "DemoTool"
  add_agent "DemoAgent"
  add_behavior "DemoBehaviorStack"
end
