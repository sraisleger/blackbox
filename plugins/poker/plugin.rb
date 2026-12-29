# frozen_string_literal: true

# poker plugin — migrated from demos/poker/
# Texas Hold'em poker with LLM agents, tool calling, and Wired behavioral integration

Blackbox::PluginSystem.register("poker") do
  name "Poker"
  version "1.0.0"
  author "Blackbox"
  description "Texas Hold'em poker with LLM agents, tool calling, and Wired behavioral integration"
  icon "fa-solid fa-spade"
  category [:interaction, :tool, :agent, :behavior]

  add_interaction "Poker::Game"
  add_tool "Poker::Tool::EvaluateHand"
  add_tool "Poker::Tool::CalculatePotOdds"
  add_agent "Poker::Agent::PokerAgent"
  add_behavior "Poker::Wired::PokerWiredEngine"

  dashboard "poker" do
    layout :game_table
    events "poker.**"
    hitl true
  end
end
