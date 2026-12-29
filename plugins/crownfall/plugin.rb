# frozen_string_literal: true

# crownfall plugin — migrated from demos/crownfall/
# RTS-style territory conquest with LLM agents, diplomacy, and Wired behavioral integration

Blackbox::PluginSystem.register("crownfall") do
  name "Crownfall"
  version "1.0.0"
  author "Blackbox"
  description "RTS-style territory conquest with LLM agents, diplomacy, and Wired behavioral integration"
  icon "fa-solid fa-chess-rook"
  category [:interaction, :tool, :agent, :behavior]

  add_interaction "Crownfall::Game"
  add_tool "Crownfall::Tool::EvaluateBoardState"
  add_tool "Crownfall::Tool::CalculateAttackOdds"
  add_agent "Crownfall::Agent::RtsAgent"
  add_behavior "Crownfall::Wired::CrownfallWiredEngine"

  dashboard "crownfall" do
    layout :map_view
    events "crownfall.**"
    hitl true
  end
end
