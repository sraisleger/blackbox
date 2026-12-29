# frozen_string_literal: true

# vault_race plugin — migrated from demos/vault_race/
# Escape room race with multi-agent cooperation, puzzle solving, and Wired behavioral physics

Blackbox::PluginSystem.register("vault_race") do
  name "VaultRace"
  version "1.0.0"
  author "Blackbox"
  description "Escape room race with multi-agent cooperation, puzzle solving, and Wired behavioral physics"
  icon "fa-solid fa-key"
  category [:interaction, :tool, :agent, :behavior]

  add_interaction "VaultRace::Race"
  add_tool "VaultRace::Tool::InspectObject"
  add_tool "VaultRace::Tool::AttemptLock"
  add_agent "VaultRace::Agent::EscapeAgent"
  add_behavior "VaultRace::Wired::VaultWiredEngine"

  dashboard "vault_race" do
    layout :split_panel
    events "vault_race.**"
    hitl true
  end
end
