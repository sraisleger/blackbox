# frozen_string_literal: true

# Vybz Plugin — Agentic music production (Reaper DAW control, AI roles, technique system)
# Converted from standalone vybz gem to Blackbox plugin.

Blackbox::PluginSystem.register("vybz") do
  name "Vybz"
  version "0.9.0"
  author "Scott"
  description "Agentic music production — Reaper DAW control, AI roles, technique system"
  icon "fa-solid fa-music"
  category [:agent, :tool, :interaction, :behavior]

  add_agent "Vybz::Agent::Producer"
  add_agent "Vybz::Agent::Songwriter"
  add_agent "Vybz::Agent::SoundEngineer"
  add_agent "Vybz::Agent::Arranger"
  add_agent "Vybz::Agent::Lyricist"
  add_agent "Vybz::Agent::StudioAssistant"

  add_tool "Vybz::Tool::ReaperAction"
  add_tool "Vybz::Tool::AudioAnalysis"
  add_tool "Vybz::Tool::SongwriterToolset"
  add_tool "Vybz::Tool::AudioSequencer"
  add_tool "Vybz::Tool::VstPluginPresetter"

  add_interaction "Vybz::Interaction::ProductionSession"

  add_behavior "Vybz::Behavior::GenerativeEngine"

  dashboard "vybz" do
    layout :studio
    events "vybz.**"
    hitl true
  end
end
