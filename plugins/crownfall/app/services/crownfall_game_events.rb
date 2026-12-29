module Blackbox
  module Crownfall
    module GameEvents
      class << self
        def publish_game_started(mode, num_factions, starting_treasury)
          Blackbox::EventBus.publish('crownfall.game_started', {
            mode: mode.to_s,
            num_factions: num_factions,
            starting_treasury: starting_treasury
          })
        end

        def publish_turn_started(round_number, era)
          Blackbox::EventBus.publish('crownfall.turn_started', {
            round_number: round_number,
            era: era.to_s
          })
        end

        def publish_phase_started(round_number, phase)
          Blackbox::EventBus.publish('crownfall.phase_started', {
            round_number: round_number,
            phase: phase.to_s
          })
        end

        def publish_diplomacy_action(round_number, faction_id, action)
          Blackbox::EventBus.publish('crownfall.diplomacy_action', {
            round_number: round_number,
            faction_id: faction_id,
            action_type: action.type.to_s,
            target: action.target
          })
        end

        def publish_production(round_number, faction_id, units_built, cost)
          Blackbox::EventBus.publish('crownfall.production', {
            round_number: round_number,
            faction_id: faction_id,
            units_built: units_built,
            cost: cost
          })
        end

        def publish_combat(round_number, attacker_id, defender_id, territory_id,
                           attacker_units, defender_units, result)
          Blackbox::EventBus.publish('crownfall.combat', {
            round_number: round_number,
            attacker_id: attacker_id,
            defender_id: defender_id,
            territory_id: territory_id,
            attacker_units: attacker_units,
            defender_units: defender_units,
            result: result.territory_captured ? 'captured' : 'repelled',
            attacker_losses: result.attacker_losses,
            defender_losses: result.defender_losses
          })
        end

        def publish_territory_changed(round_number, territory_id, from_faction, to_faction)
          Blackbox::EventBus.publish('crownfall.territory_changed', {
            round_number: round_number,
            territory_id: territory_id,
            from: from_faction,
            to: to_faction
          })
        end

        def publish_faction_eliminated(faction_id, round_number)
          Blackbox::EventBus.publish('crownfall.faction_eliminated', {
            faction_id: faction_id,
            round_number: round_number
          })
        end

        def publish_era_advanced(new_era, era_modifier)
          Blackbox::EventBus.publish('crownfall.era_advanced', {
            era: new_era.to_s,
            era_modifier: era_modifier
          })
        end

        def publish_game_completed(final_results)
          Blackbox::EventBus.publish('crownfall.game_completed', {
            final_results: final_results
          })
        end

        def publish_action_invalid(round_number, phase, faction_id, action, errors)
          Blackbox::EventBus.publish('crownfall.action_invalid', {
            round_number: round_number,
            phase: phase.to_s,
            faction_id: faction_id,
            attempted_action: action.type.to_s,
            errors: errors
          })
        end

        def publish_faction_absorbed(victor_id, absorbed_id, round_number)
          Blackbox::EventBus.publish('crownfall.faction_absorbed', {
            victor: victor_id, absorbed: absorbed_id,
            round_number: round_number
          })
        end
      end
    end
  end
end
