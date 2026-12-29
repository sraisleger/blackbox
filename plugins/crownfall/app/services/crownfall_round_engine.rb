module Blackbox
  module Crownfall
    class RoundEngine
      attr_reader :game, :factions, :map, :supply, :wired_engine,
                  :diplomatic_channels, :population_manager

      def initialize(game, factions, map, supply_manager, wired_engine = nil)
        @game = game
        @factions = factions
        @map = map
        @supply = supply_manager
        @wired_engine = wired_engine
        @diplomacy_ledger = game.diplomacy_ledger || {}
        @action_history = game.action_history || []
        @queued_combats = []
        @follow_up_combats = []
        @diplomatic_channels = game.diplomatic_channels || DiplomaticChannelManager.new
        @population_manager = PopulationManager.new(@map, @factions, @action_history)
        @capital_hold_counters = game.capital_hold_counters || {}
      end

      def execute!
        @wired_engine&.start_turn!(@game.round_count, @factions.reject(&:eliminated))

        review_step!
        diplomacy_step!
        command_step!
        resolution_step!

        @wired_engine&.end_turn!(@game.round_count)
      end

      private

      def review_step!
        GameEvents.publish_phase_started(@game.round_count, :review)
        @wired_engine&.advance_phase!(@game.round_count, :review)
      end

      def diplomacy_step!
        GameEvents.publish_phase_started(@game.round_count, :diplomacy)
        @wired_engine&.advance_phase!(@game.round_count, :diplomacy)

        @factions.reject(&:eliminated).each do |faction|
          game_state = build_game_state(faction, :diplomacy)
          actions = with_tool_context(faction) { faction.decide(game_state) }
          apply_diplomacy_actions!(faction, actions)
        end

        @diplomatic_channels.cleanup!
      end

      def command_step!
        GameEvents.publish_phase_started(@game.round_count, :command)
        @wired_engine&.advance_phase!(@game.round_count, :command)

        @all_commands = {}

        @factions.reject(&:eliminated).each do |faction|
          game_state = build_game_state(faction, :command)
          actions = with_tool_context(faction) { faction.decide(game_state) }
          validated = validate_commands(actions, faction)
          @all_commands[faction.id] = validated
        end
      end

      def resolution_step!
        GameEvents.publish_phase_started(@game.round_count, :resolution)
        @wired_engine&.advance_phase!(@game.round_count, :resolution)

        apply_production_and_tech!
        apply_movement_actions!
        queue_combats!
        resolve_all_combats!
        resolve_follow_ups!
        charge_upkeep_and_credit_income!
        process_population!
        check_capital_holds!
        eliminate_defeated_factions!

        @wired_engine&.run_reflection!(@factions.reject(&:eliminated)) if @wired_engine
      end

      def validate_commands(actions, faction)
        results = []
        cc_used = 0
        cc_limit = @supply.command_capacity_for(faction.id, @map,
          sub_commander_count: faction.sub_commanders&.size || 0)

        actions.each do |action|
          action.faction_id = faction.id if action.faction_id.nil?

          if action.cc_cost > 0
            if cc_used + action.cc_cost > cc_limit
              GameEvents.publish_action_invalid(
                @game.round_count, :command, faction.id, action,
                ["Exceeds command capacity (#{cc_used}/#{cc_limit})"]
              )
              next
            end
            cc_used += action.cc_cost
          end

          errors = TurnValidator.validate(action, faction, @map, @supply)
          if errors.any?
            GameEvents.publish_action_invalid(
              @game.round_count, :command, faction.id, action, errors
            )
            next
          end

          results << action

          if action.has_follow_up?
            fu = action.follow_up
            fu.faction_id = faction.id
            if fu.cc_cost > 0 && cc_used + fu.cc_cost > cc_limit
              action.follow_up = nil
            elsif cc_used + fu.cc_cost <= cc_limit
              cc_used += fu.cc_cost
            end
          end
        end

        results
      end

      def apply_production_and_tech!
        @all_commands.each do |faction_id, actions|
          faction = @factions.find { |f| f.id == faction_id }
          next unless faction

          actions.each do |action|
            case action.type
            when :build
              unit_count = action.amount.to_i
              if @supply.can_afford_units?(faction_id, :ground, unit_count)
                @supply.charge_build!(faction_id, :ground, unit_count)
                place_built_units(faction, :ground, unit_count)
                GameEvents.publish_production(@game.round_count, faction_id, unit_count, unit_count * 20)
              end
            when :build_unit
              unit_type = action.target.to_sym
              unit_count = action.amount.to_i
              if @supply.can_afford_units?(faction_id, unit_type, unit_count)
                costs = SupplyManager::UNIT_COSTS[unit_type] || SupplyManager::UNIT_COSTS[:ground]
                @supply.charge_build!(faction_id, unit_type, unit_count)
                place_built_units(faction, unit_type, unit_count)
                GameEvents.publish_production(@game.round_count, faction_id, unit_count, unit_count * costs[:gold])
              end
            when :invest_tech
              amount = action.amount.to_i
              if @supply.can_afford?(faction_id, amount)
                @supply.invest_tech!(faction_id, amount)
                @action_history << { faction_id: faction_id, action: :invest_tech,
                                     target: nil, turn: @game.round_count }
              end
            when :fortify
              territory = @map.territories[action.target.to_s] || @map.territories[action.target]
              next unless territory && territory.owner_id == faction_id
              levels = action.amount.to_i
              cost = levels * 30
              next unless @supply.can_afford?(faction_id, cost)
              new_level = [territory.fortification_level + levels, 5].min
              actual_levels = new_level - territory.fortification_level
              if actual_levels > 0
                @supply.charge_gold!(faction_id, actual_levels * 30)
                territory.fortification_level = new_level
                Blackbox::EventBus.publish('crownfall.fortified', {
                  territory_id: territory.id, faction_id: faction_id,
                  level: new_level, round: @game.round_count
                })
              end
            when :relocate_capital
              territory = @map.territories[action.target.to_s] || @map.territories[action.target]
              next unless territory && territory.owner_id == faction_id
              next unless @supply.can_afford?(faction_id, 200)
              @supply.charge_gold!(faction_id, 200)
              relocate_capital!(faction, territory)
            end
          end
        end
      end

      def place_built_units(faction, unit_type, count)
        centers = production_centers(faction)
        return unless centers.any?

        per_center = count / centers.size
        remainder = count % centers.size

        centers.each_with_index do |territory, i|
          n = per_center + (i < remainder ? 1 : 0)
          territory.add_units(unit_type, n) if n > 0
        end
      end

      def production_centers(faction)
        owned = @map.owned_by(faction.id)
        return [owned.first].compact if owned.size <= 2
        owned.sort_by { |t| t.production_points || 0 }.reverse.first(2)
      end

      def relocate_capital!(faction, new_capital)
        old_cap = @map.capital_of(faction.id)
        if old_cap && old_cap.id != new_capital.id
          old_cap.instance_variable_set(:@is_capital, false)
        end
        new_capital.instance_variable_set(:@is_capital, true)
        @capital_hold_counters.delete(old_cap.id) if old_cap

        faction.territories.each do |t|
          t.adjust_allegiance(faction.id, -0.1)
        end

        Blackbox::EventBus.publish('crownfall.capital_relocated', {
          faction_id: faction.id, new_capital: new_capital.id,
          round: @game.round_count
        })
      end

      def apply_movement_actions!
        @all_commands.each do |faction_id, actions|
          faction = @factions.find { |f| f.id == faction_id }
          next unless faction

          actions.each do |action|
            case action.type
            when :move
              from_id, to_id = action.target.to_s.split('->')
              from_t = @map.territories[from_id]
              to_t = @map.territories[to_id]
              count = action.amount.to_i

              if from_t && to_t && from_t.owner_id == faction_id && to_t.owner_id == faction_id
                move_units!(from_t, to_t, count)
              end
            when :withdraw
              from_id, to_id = action.target.to_s.split('->')
              from_t = @map.territories[from_id]
              to_t = @map.territories[to_id]
              count = action.amount.to_i

              if from_t && to_t && to_t.owner_id == faction_id
                move_units!(from_t, to_t, count)
              end
            end

            @action_history << { faction_id: faction_id, action: action.type,
                                 target: action.target, turn: @game.round_count }
          end
        end
      end

      def move_units!(from_t, to_t, count)
        return if count <= 0
        if from_t.units.is_a?(Hash)
          moved = 0
          from_t.units.each do |type, available|
            next if available <= 0
            to_move = [available, count - moved].min
            from_t.remove_units(type, to_move)
            to_t.add_units(type, to_move)
            moved += to_move
            break if moved >= count
          end
        else
          actual = [from_t.units, count].min
          from_t.units -= actual
          to_t.units += actual
        end
      end

      def queue_combats!
        @all_commands.each do |faction_id, actions|
          faction = @factions.find { |f| f.id == faction_id }
          next unless faction

          actions.select { |a| a.type == :attack }.each do |action|
            territory = @map.territories[action.target.to_s] || @map.territories[action.target]
            next unless territory
            next if territory.owner_id == faction_id

            if has_non_aggression_pact?(faction_id, territory.owner_id)
              GameEvents.publish_action_invalid(@game.round_count, :command, faction_id, action,
                ["Non-aggression pact active with #{territory.owner_id}"])
              next
            end

            from_territory = find_attack_source(faction, territory)
            next unless from_territory

            attacker_units = extract_attack_units(from_territory, action.amount.to_i)
            next if attacker_units.values.sum <= 0

            @queued_combats << {
              attacker: faction,
              attacker_id: faction_id,
              defender_id: territory.owner_id,
              territory_id: territory.id,
              attacker_units: attacker_units,
              defender_units: territory.units.is_a?(Hash) ? territory.units : { ground: territory.units },
              defensibility: territory.defensibility,
              terrain_type: territory.terrain_type,
              attacker_tech: @supply.tech_tier_for(faction_id),
              defender_tech: @supply.tech_tier_for(territory.owner_id),
              allegiance_defense_mult: territory.defense_allegiance_multiplier,
              follow_up: action.follow_up,
              from_territory: from_territory
            }
          end
        end
      end

      def extract_attack_units(from_territory, requested_count)
        result = { ground: 0, air: 0, naval: 0, autonomous: 0 }
        return result unless from_territory

        if from_territory.units.is_a?(Hash)
          remaining = requested_count
          from_territory.units.each do |type, available|
            next if available <= 0 || remaining <= 0
            take = [available, remaining].min
            result[type] = take
            from_territory.remove_units(type, take)
            remaining -= take
          end
        else
          take = [from_territory.units, requested_count].min
          result[:ground] = take
          from_territory.units -= take
        end
        result
      end

      def resolve_all_combats!
        @queued_combats.each do |combat|
          @wired_engine&.start_combat!(combat) if @wired_engine

          result = CombatResolver.resolve(
            attacker_units: combat[:attacker_units],
            defender_units: combat[:defender_units],
            defensibility: combat[:defensibility],
            era_modifier: @game.era_modifier,
            terrain_type: combat[:terrain_type] || :plains,
            attacker_tech: combat[:attacker_tech] || 1,
            defender_tech: combat[:defender_tech] || 1,
            allegiance_defense_mult: combat[:allegiance_defense_mult] || 1.0
          )

          apply_combat_result!(combat, result)

          if result.territory_captured && combat[:follow_up]
            fu = build_follow_up(combat, result)
            @follow_up_combats << fu if fu
          end

          @wired_engine&.end_combat!(combat) if @wired_engine
        end
        @queued_combats.clear
      end

      def resolve_follow_ups!
        @follow_up_combats.each do |combat|
          next unless combat
          result = CombatResolver.resolve(
            attacker_units: combat[:attacker_units],
            defender_units: combat[:defender_units],
            defensibility: combat[:defensibility],
            era_modifier: @game.era_modifier,
            terrain_type: combat[:terrain_type] || :plains,
            attacker_tech: combat[:attacker_tech] || 1,
            defender_tech: combat[:defender_tech] || 1,
            allegiance_defense_mult: combat[:allegiance_defense_mult] || 1.0
          )
          apply_combat_result!(combat, result)
        end
        @follow_up_combats.clear
      end

      def build_follow_up(combat, result)
        fu = combat[:follow_up]
        captured_territory = @map.territories[combat[:territory_id].to_s] || @map.territories[combat[:territory_id]]

        remaining_attackers = result.attacker_remaining || { ground: 0 }
        remaining_total = remaining_attackers.values.sum

        if fu.type == :attack
          target_t = @map.territories[fu.target.to_s] || @map.territories[fu.target]
          {
            attacker: combat[:attacker],
            attacker_id: combat[:attacker_id],
            defender_id: target_t&.owner_id,
            territory_id: fu.target.to_s,
            attacker_units: remaining_attackers,
            defender_units: target_t&.units&.is_a?(Hash) ? target_t.units : { ground: target_t&.units || 0 },
            defensibility: target_t&.defensibility || 0,
            terrain_type: target_t&.terrain_type || :plains,
            attacker_tech: combat[:attacker_tech],
            defender_tech: @supply.tech_tier_for(target_t&.owner_id) || 1,
            allegiance_defense_mult: target_t&.defense_allegiance_multiplier || 1.0,
            follow_up: nil,
            from_territory: captured_territory
          }
        elsif fu.type == :move
          from_id, to_id = fu.target.to_s.split('->')
          to_t = @map.territories[to_id]
          if to_t && to_t.owner_id == combat[:attacker_id]
            remaining_attackers.each do |type, count|
              next if count <= 0
              captured_territory.remove_units(type, count) if captured_territory
              to_t.add_units(type, count)
            end
          end
          nil
        end
      end

      def apply_combat_result!(combat, result)
        attacker = combat[:attacker]
        territory = @map.territories[combat[:territory_id].to_s] || @map.territories[combat[:territory_id]]

        GameEvents.publish_combat(
          @game.round_count, combat[:attacker_id], combat[:defender_id],
          combat[:territory_id], combat[:attacker_units].values.sum,
          combat[:defender_units].values.sum, result
        )

        if result.territory_captured && territory
          old_owner = territory.owner_id
          territory.owner_id = attacker.id

          remaining = result.attacker_remaining || { ground: 1 }
          remaining_total = remaining.values.sum
          territory.units = remaining_total > 0 ? remaining : { ground: 1 }

          attacker.territories << territory
          defender = @factions.find { |f| f.id == combat[:defender_id] }
          defender&.territories&.delete(territory)

          territory.fortification_level = 0

          if territory.is_capital
            @population_manager.record_capital_capture!(territory, attacker.id)
          end

          GameEvents.publish_territory_changed(@game.round_count, territory.id, old_owner, attacker.id)
        elsif territory
          remaining = result.defender_remaining || { ground: 0 }
          territory.units = remaining
        end

        @action_history << { faction_id: combat[:attacker_id], action: :attack,
                             target: combat[:territory_id], turn: @game.round_count }
      end

      def apply_diplomacy_actions!(faction, actions)
        actions.each do |action|
          GameEvents.publish_diplomacy_action(@game.round_count, faction.id, action)

          case action.type
          when :propose_pact
            target = @factions.find { |f| f.id == action.target.to_s }
            if target
              (@diplomacy_ledger[faction.id] ||= []) << {
                with_faction_id: target.id, status: :proposal,
                terms: action.amount || :non_aggression, proposed_by: faction.id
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
            @population_manager.record_betrayal!(faction.id, target_id)
          when :send_delegate
            target_id = action.target.to_s
            if @supply.slots_for(faction.id) > @diplomatic_channels.delegate_count(faction.id)
              @diplomatic_channels.send_channel(faction.id, target_id, :delegate,
                                                round: @game.round_count)
            end
          when :accept_delegate
            target_id = action.target.to_s
            @diplomatic_channels.accept_channel(target_id, faction.id, :delegate)
          when :reject_delegate
            target_id = action.target.to_s
            @diplomatic_channels.reject_channel(target_id, faction.id, :delegate)
          when :withdraw_delegate
            target_id = action.target.to_s
            @diplomatic_channels.close_all_between(faction.id, target_id)
          when :send_ambassador
            target_id = action.target.to_s
            if @diplomatic_channels.has_delegate?(faction.id, target_id)
              @diplomatic_channels.send_channel(faction.id, target_id, :ambassador,
                                                round: @game.round_count)
            end
          when :expel_ambassador
            target_id = action.target.to_s
            @diplomatic_channels.close_all_between(faction.id, target_id)
          when :send_spy
            target_id = action.target.to_s
            mission = action.amount&.to_sym || :intel
            @diplomatic_channels.send_channel(faction.id, target_id, :spy,
                                              round: @game.round_count, spy_mission: mission)
          when :propose_trade
            target_id = action.target.to_s
            (@diplomacy_ledger[faction.id] ||= []) << {
              with_faction_id: target_id, status: :trade_proposal,
              terms: action.amount || :standard, proposed_by: faction.id
            }
          when :accept_trade
            target_id = action.target.to_s
            faction.active_pacts[target_id] = :trade
            target = @factions.find { |f| f.id == target_id }
            target&.active_pacts&.[]=(faction.id, :trade) if target
          when :break_trade
            target_id = action.target.to_s
            faction.active_pacts.delete(target_id)
            target = @factions.find { |f| f.id == target_id }
            target&.active_pacts&.delete(faction.id) if target
            @population_manager.record_betrayal!(faction.id, target_id)
          end

          @action_history << { faction_id: faction.id, action: action.type,
                               target: action.target, turn: @game.round_count }
        end
      end

      def has_non_aggression_pact?(faction_a, faction_b)
        faction = @factions.find { |f| f.id == faction_a }
        faction&.active_pacts&.[](faction_b.to_s) == :non_aggression
      end

      def find_attack_source(faction, target_territory)
        @map.neighbors_of(target_territory.id).each do |neighbor_id|
          neighbor = @map.territories[neighbor_id.to_s] || @map.territories[neighbor_id]
          next unless neighbor && neighbor.owner_id == faction.id && neighbor.total_units > 0
          return neighbor
        end
        faction.territories.find { |t| t.total_units > 0 }
      end

      def charge_upkeep_and_credit_income!
        @factions.reject(&:eliminated).each do |faction|
          total_units = faction.territories.sum(&:total_units)
          @supply.charge_upkeep!(faction.id, total_units)

          income = 0
          pp_generated = 0

          faction.territories.each do |t|
            alleg_mult = t.allegiance_multiplier
            income += (t.base_yield * alleg_mult).to_i

            pp_base = 2
            pop_bonus = t.population / 100
            tech_bonus = @supply.tech_tier_for(faction.id) - 1
            pp_generated += ((pp_base + pop_bonus + tech_bonus) * alleg_mult).to_i
          end

          faction.territories.map(&:region).uniq.each do |region|
            if @map.region_fully_controlled?(region, faction.id)
              income += @map.region_bonus_for(region)
              pp_generated += 3
            end
          end

          faction.active_pacts.each do |other_id, pact_type|
            next unless pact_type == :trade
            @map.neighbors_of(faction.territories.first&.id.to_s).each do |nid|
              nt = @map.territories[nid.to_s] || @map.territories[nid]
              if nt && nt.owner_id == other_id
                income += 3
              end
            end
          end

          @supply.credit_income!(faction.id, income)
          @supply.credit_pp!(faction.id, pp_generated)
          faction.treasury = @supply.treasury_of(faction.id)
        end
      end

      def process_population!
        @population_manager.process_round!(@game.round_count)
      end

      def check_capital_holds!
        @map.all_capitals.each do |capital|
          next unless capital.owner_id

          original_faction = @factions.find { |f| f.capital_territory_id == capital.id }
          next unless original_faction
          next if original_faction.id == capital.owner_id
          next if original_faction.eliminated

          holder = @factions.find { |f| f.id == capital.owner_id }
          next unless holder
          next if holder.eliminated

          counter = @capital_hold_counters[capital.id] || 0
          counter += 1
          @capital_hold_counters[capital.id] = counter

          Blackbox::EventBus.publish('crownfall.capital_held', {
            territory_id: capital.id, holder: holder.id,
            rounds_held: counter, round: @game.round_count
          })

          if counter >= 3
            trigger_absorption!(holder, original_faction)
            @capital_hold_counters.delete(capital.id)
          end
        end
      end

      def trigger_absorption!(victor, absorbed)
        return if absorbed.eliminated

        absorbed.eliminated = true
        @supply.add_slot!(victor.id, 1)

        absorbed.territories.each do |t|
          t.owner_id = victor.id
          t.adjust_allegiance(victor.id, 0.07)
          victor.territories << t
        end
        absorbed.territories.clear

        @diplomatic_channels.close_all_between(victor.id, absorbed.id)

        @population_manager.record_absorption!(absorbed.id, victor.id)

        victor.sub_commanders ||= []
        victor.sub_commanders << absorbed unless victor.sub_commanders.include?(absorbed)

        @factions.each do |f|
          next if f.id == victor.id || f.eliminated
          f.adjust_allegiance_toward(victor.id, -0.1) if f.respond_to?(:adjust_allegiance_toward)
        end

        Blackbox::EventBus.publish('crownfall.faction_absorbed', {
          victor: victor.id, absorbed: absorbed.id,
          round: @game.round_count
        })

        GameEvents.publish_faction_eliminated(absorbed.id, @game.round_count)
      end

      def eliminate_defeated_factions!
        @factions.each do |f|
          if !f.eliminated && f.territories.empty?
            f.eliminated = true
            GameEvents.publish_faction_eliminated(f.id, @game.round_count)
          end
        end
      end

      def build_game_state(faction, step)
        fog_level = compute_fog_for(faction)

        GameState.new(
          turn_number: @game.round_count,
          phase: step,
          era: @game.era,
          your_faction_id: faction.id,
          your_territories: faction.territories,
          your_units: faction.units,
          your_treasury: faction.treasury,
          your_tech_tier: @supply.tech_tier_for(faction.id),
          your_pp: @supply.pp_of(faction.id),
          your_cc: @supply.command_capacity_for(faction.id, @map,
            sub_commander_count: faction.sub_commanders&.size || 0),
          your_capital_id: faction.capital_territory_id,
          visible_factions: visible_faction_summaries(faction, fog_level),
          diplomacy_ledger: @diplomacy_ledger[faction.id] || [],
          map_snapshot: fog_filtered_snapshot(faction, fog_level),
          action_history: @action_history,
          diplomatic_channels: channel_summary(faction),
          sub_commander_reports: sub_commander_reports(faction),
          map: @map
        )
      end

      def compute_fog_for(faction)
        fog = {}
        @factions.reject { |f| f.id == faction.id || f.eliminated }.each do |other|
          fog[other.id] = @diplomatic_channels.fog_reduction_for(faction.id, other.id)
        end
        fog
      end

      def fog_filtered_snapshot(faction, fog_level)
        @map.territories.values.map do |t|
          entry = { territory_id: t.id, owner_id: t.owner_id, region: t.region,
                    terrain_type: t.terrain_type }

          if t.owner_id == faction.id
            entry[:units] = t.units
            entry[:fortification] = t.fortification_level
            entry[:allegiance] = t.allegiance_to(faction.id)
            entry[:is_capital] = t.is_capital
          elsif t.is_capital
            entry[:units] = t.total_units
            entry[:fortification] = t.fortification_label
            entry[:is_capital] = true
          else
            is_border = @map.neighbors_of(t.id).any? do |nid|
              nt = @map.territories[nid.to_s] || @map.territories[nid]
              nt && nt.owner_id == faction.id
            end

            fog_reduction = fog_level[t.owner_id] || 0

            if is_border || fog_reduction >= 2
              if fog_reduction >= 2
                entry[:units] = t.total_units
                entry[:fortification] = t.fortification_level
              else
                approx = (t.total_units * (1 + (rand(-0.2..0.2)))).round
                entry[:units] = [approx, 0].max
                entry[:fortification] = t.fortification_label
              end
            else
              entry[:units] = "Unknown"
              entry[:fortification] = "Unknown"
            end
          end

          entry
        end
      end

      def channel_summary(faction)
        {
          delegates: @diplomatic_channels.active_delegates(faction.id).map(&:to_h),
          ambassadors: @diplomatic_channels.active_ambassadors(faction.id).map(&:to_h),
          spies: @diplomatic_channels.active_spies(faction.id).map(&:to_h),
          pending: @diplomatic_channels.pending_for(faction.id).map(&:to_h),
          slots_used: @diplomatic_channels.delegate_count(faction.id),
          slots_total: @supply.slots_for(faction.id)
        }
      end

      def sub_commander_reports(faction)
        return [] unless faction.sub_commanders&.any?
        faction.sub_commanders.map do |sub|
          {
            faction_id: sub.id,
            profile: sub.profile_name,
            territories: sub.territories.map { |t| { id: t.id, units: t.total_units } }
          }
        end
      end

      def visible_faction_summaries(faction, fog_level)
        @factions.reject { |f| f.id == faction.id || f.eliminated }.map do |other|
          fog = fog_level[other.id] || 0
          {
            id: other.id,
            territory_count: other.territories.size,
            estimated_strength: fog >= 1 ? other.territories.sum(&:total_units) : "Unknown",
            at_war_with: other.at_war_with.to_a,
            tech_tier: fog >= 2 ? @supply.tech_tier_for(other.id) : "Unknown",
            treasury_estimate: fog >= 2 ? @supply.treasury_of(other.id) : "Unknown"
          }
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
