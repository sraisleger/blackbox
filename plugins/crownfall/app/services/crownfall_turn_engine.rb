module Blackbox
  module Crownfall
    class TurnEngine
      attr_reader :game, :factions, :map, :supply, :wired_engine

      def initialize(game, factions, map, supply_manager, wired_engine = nil)
        @game = game
        @factions = factions
        @map = map
        @supply = supply_manager
        @wired_engine = wired_engine
        @diplomacy_ledger = game.diplomacy_ledger || {}
        @action_history = game.action_history || []
        @queued_combats = []
      end

      def execute!
        @wired_engine&.start_turn!(@game.turn_count, @factions.reject(&:eliminated))

        diplomacy_phase!
        production_phase!
        movement_attack_phase!
        resolution_phase!

        @wired_engine&.end_turn!(@game.turn_count)
      end

      private

      def diplomacy_phase!
        GameEvents.publish_phase_started(@game.turn_count, :diplomacy)
        @wired_engine&.advance_phase!(@game.turn_count, :diplomacy)

        @factions.reject(&:eliminated).each do |faction|
          game_state = build_game_state(faction, :diplomacy)
          actions = with_tool_context(faction) { faction.decide(game_state) }
          apply_diplomacy_actions!(faction, actions)
        end
      end

      def production_phase!
        GameEvents.publish_phase_started(@game.turn_count, :production)
        @wired_engine&.advance_phase!(@game.turn_count, :production)

        @factions.reject(&:eliminated).each do |faction|
          game_state = build_game_state(faction, :production)
          actions = with_tool_context(faction) { faction.decide(game_state) }
          apply_production_actions!(faction, actions)
        end
      end

      def movement_attack_phase!
        GameEvents.publish_phase_started(@game.turn_count, :movement_attack)
        @wired_engine&.advance_phase!(@game.turn_count, :movement_attack)

        @factions.reject(&:eliminated).each do |faction|
          game_state = build_game_state(faction, :movement_attack)
          actions = with_tool_context(faction) { faction.decide(game_state) }
          validated = TurnValidator.validate_all(actions, faction, @map, @supply)
          queue_combats!(validated, faction)
          apply_movement_actions!(faction, validated)
        end
      end

      def resolution_phase!
        GameEvents.publish_phase_started(@game.turn_count, :resolution)
        @wired_engine&.advance_phase!(@game.turn_count, :resolution)

        resolve_all_combats!
        charge_upkeep_and_credit_income!
        eliminate_defeated_factions!

        @wired_engine&.run_reflection!(@factions.reject(&:eliminated)) if @wired_engine
      end

      def resolve_all_combats!
        @queued_combats.each do |combat|
          @wired_engine&.start_combat!(combat) if @wired_engine

          result = CombatResolver.resolve(
            attacker_units: combat[:attacker_units],
            defender_units: combat[:defender_units],
            defensibility: combat[:defensibility],
            era_modifier: @game.era_modifier
          )

          apply_combat_result!(combat, result)

          @wired_engine&.end_combat!(combat) if @wired_engine
        end
        @queued_combats.clear
      end

      def apply_combat_result!(combat, result)
        attacker = combat[:attacker]
        territory = @map.territories[combat[:territory_id].to_s] || @map.territories[combat[:territory_id]]

        GameEvents.publish_combat(
          @game.turn_count, attacker.id, combat[:defender_id],
          combat[:territory_id], combat[:attacker_units], combat[:defender_units], result
        )

        if result.territory_captured && territory
          old_owner = territory.owner_id
          territory.owner_id = attacker.id
          territory.units = [combat[:attacker_units] - result.attacker_losses, 1].max

          attacker.territories << territory
          defender = @factions.find { |f| f.id == combat[:defender_id] }
          defender&.territories&.delete(territory)

          GameEvents.publish_territory_changed(@game.turn_count, territory.id, old_owner, attacker.id)
        elsif territory
          territory.units = [territory.units - result.defender_losses, 0].max
        end

        @action_history << {
          faction_id: attacker.id, action: :attack,
          target: combat[:territory_id], turn: @game.turn_count
        }
      end

      def queue_combats!(validated_actions, faction)
        validated_actions.select { |a| a.type == :attack }.each do |action|
          territory = @map.territories[action.target.to_s] || @map.territories[action.target]
          next unless territory

          attacker_units = action.amount.to_i
          from_territory = find_attack_source(faction, territory)
          next unless from_territory

          from_territory.units -= attacker_units

          @queued_combats << {
            attacker: faction,
            defender_id: territory.owner_id,
            territory_id: action.target.to_s,
            attacker_units: attacker_units,
            defender_units: territory.units,
            defensibility: territory.defensibility
          }
        end
      end

      def find_attack_source(faction, target_territory)
        @map.neighbors_of(target_territory.id).each do |neighbor_id|
          neighbor = @map.territories[neighbor_id.to_s] || @map.territories[neighbor_id]
          next unless neighbor && neighbor.owner_id == faction.id && neighbor.units > 0
          return neighbor
        end
        faction.territories.find { |t| t.units > 0 }
      end

      def apply_diplomacy_actions!(faction, actions)
        actions.each do |action|
          GameEvents.publish_diplomacy_action(@game.turn_count, faction.id, action)

          case action.type
          when :propose_pact
            target = @factions.find { |f| f.id == action.target.to_s }
            if target
              (@diplomacy_ledger[faction.id] ||= []) << {
                with_faction_id: target.id, status: :proposal,
                terms: :non_aggression, proposed_by: faction.id
              }
            end
          when :accept_pact
            target_id = action.target.to_s
            faction.active_pacts[target_id] = :non_aggression
            target = @factions.find { |f| f.id == target_id }
            target&.active_pacts&.[]=(faction.id, :non_aggression) if target
          when :break_pact
            target_id = action.target.to_s
            faction.active_pacts.delete(target_id)
            faction.at_war_with << target_id
            target = @factions.find { |f| f.id == target_id }
            target&.active_pacts&.delete(faction.id) if target
            target&.at_war_with&.<<(faction.id) if target
          end

          @action_history << {
            faction_id: faction.id, action: action.type,
            target: action.target, turn: @game.turn_count
          }
        end
      end

      def apply_production_actions!(faction, actions)
        actions.each do |action|
          next unless action.type == :build

          unit_count = action.amount.to_i
          cost = unit_count * 20

          if @supply.can_afford?(faction.id, cost)
            @supply.charge_build!(faction.id, unit_count, 20)
            if faction.territories.any?
              faction.territories.first.units += unit_count
            end
            GameEvents.publish_production(@game.turn_count, faction.id, unit_count, cost)
            @action_history << {
              faction_id: faction.id, action: :build,
              target: nil, turn: @game.turn_count
            }
          end
        end
      end

      def apply_movement_actions!(faction, actions)
        actions.each do |action|
          case action.type
          when :move
            from_id, to_id = action.target.to_s.split('->')
            from_t = @map.territories[from_id]
            to_t = @map.territories[to_id]
            count = action.amount.to_i

            if from_t && to_t && from_t.owner_id == faction.id && to_t.owner_id == faction.id
              from_t.units -= count
              to_t.units += count
            end
          when :withdraw
            from_id, to_id = action.target.to_s.split('->')
            from_t = @map.territories[from_id]
            to_t = @map.territories[to_id]
            count = action.amount.to_i

            if from_t && to_t && to_t.owner_id == faction.id
              from_t.units -= count
              to_t.units += count
            end
          end

          @action_history << {
            faction_id: faction.id, action: action.type,
            target: action.target, turn: @game.turn_count
          }
        end
      end

      def charge_upkeep_and_credit_income!
        @factions.reject(&:eliminated).each do |faction|
          total_units = faction.territories.sum(&:units)
          @supply.charge_upkeep!(faction.id, total_units)

          income = faction.territories.sum(&:base_yield)

          faction.territories.map(&:region).each do |region|
            if @map.region_fully_controlled?(region, faction.id)
              income += @map.region_bonus_for(region)
            end
          end

          @supply.credit_income!(faction.id, income)
          faction.treasury = @supply.treasury_of(faction.id)
        end
      end

      def eliminate_defeated_factions!
        @factions.each do |f|
          if !f.eliminated && f.territories.empty?
            f.eliminated = true
            GameEvents.publish_faction_eliminated(f.id, @game.turn_count)
          end
        end
      end

      def build_game_state(faction, phase)
        GameState.new(
          turn_number: @game.turn_count,
          phase: phase,
          era: @game.era,
          your_faction_id: faction.id,
          your_territories: faction.territories,
          your_units: faction.units,
          your_treasury: faction.treasury,
          visible_factions: visible_faction_summaries(faction),
          diplomacy_ledger: @diplomacy_ledger[faction.id] || [],
          map_snapshot: public_map_snapshot,
          action_history: @action_history
        )
      end

      def visible_faction_summaries(faction)
        @factions.reject { |f| f.id == faction.id || f.eliminated }.map do |other|
          {
            id: other.id,
            territory_count: other.territories.size,
            estimated_strength: other.territories.sum(&:units),
            at_war_with: other.at_war_with.to_a
          }
        end
      end

      def public_map_snapshot
        @map.territories.values.map do |t|
          { territory_id: t.id, owner_id: t.owner_id, units: t.units, region: t.region }
        end
      end

      def with_tool_context(faction)
        Blackbox::Crownfall::Tool.with_context(@game, @map, @supply, faction.id) do
          yield
        end
      end
    end
  end
end
