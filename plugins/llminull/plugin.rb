# frozen_string_literal: true

# LLMINULL plugin — Psychological liminal space exploration
# Requires all app files so they're available when the plugin manifest is loaded

# Services
require_relative "app/services/game_state"
require_relative "app/services/environment_state"
require_relative "app/services/game_events"
require_relative "app/services/hallucination_processor"
require_relative "app/services/system_prompt"
require_relative "app/services/image_alignment_service"

# Data
require_relative "app/data/rooms"

# Tools
require_relative "app/tools/navigate_hallway"
require_relative "app/tools/inspect_hook"
require_relative "app/tools/enter_room"

# Behaviors — dimensions
require_relative "app/behaviors/dimensions/rumination_dimension"
require_relative "app/behaviors/dimensions/lucidity_dimension"
require_relative "app/behaviors/dimensions/narrative_dimension"
require_relative "app/behaviors/dimensions/progression_dimension"

# Behaviors — clocks
require_relative "app/behaviors/clocks/rumination_clock"
require_relative "app/behaviors/clocks/hallucination_clock"

# Behaviors — engine
require_relative "app/behaviors/psych_engine"

# Agents
require_relative "app/agents/narrator"

# Interaction
require_relative "app/interactions/exploration_loop"

Blackbox::PluginSystem.register("llminull") do
  name "LLMINULL"
  version "0.1.0"
  author "Scott"
  description "Psychological liminal space exploration with a reflective LLM narrator and Wired-driven sanity mechanics"
  icon "fa-solid fa-door-open"
  category [:interaction, :tool, :agent, :behavior]

  add_interaction "Llminull::ExplorationLoop"
  add_tool "Llminull::Tool::NavigateHallway"
  add_tool "Llminull::Tool::InspectHook"
  add_tool "Llminull::Tool::EnterRoom"
  add_agent "Llminull::Agent::Narrator"
  add_behavior "Llminull::Wired::PsychEngine"

  dashboard "llminull" do
    layout :canvas_overlay
    events "llminull.**"
    hitl false
  end
end
