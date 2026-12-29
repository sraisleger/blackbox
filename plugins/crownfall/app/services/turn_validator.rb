module Blackbox
  module Crownfall
    module TurnValidator
      class << self
        def validate_all(actions, faction, map, supply)
          results = []
          actions.each do |action|
            errors = validate(action, faction, map, supply)
            if errors.any?
              GameEvents.publish_action_invalid(
                nil, :command, faction.id, action, errors
              )
              next
            end
            results << action
          end
          results
        end

        def validate(action, faction, map, supply)
          errors = []
          case action.type
          when :build
            errors << "Insufficient treasury or PP" unless supply.can_afford_units?(faction.id, :ground, action.amount.to_i)
            errors << "Exceeds unit cap" if faction_total_units(faction) + action.amount.to_i > supply.unit_cap_for(faction.id)
          when :build_unit
            unit_type = action.target.to_sym
            costs = SupplyManager::UNIT_COSTS[unit_type] || SupplyManager::UNIT_COSTS[:ground]
            errors << "Insufficient gold" if supply.treasury_of(faction.id) < action.amount.to_i * costs[:gold]
            errors << "Insufficient PP" if supply.pp_of(faction.id) < action.amount.to_i * costs[:pp]
            errors << "Exceeds unit cap" if faction_total_units(faction) + action.amount.to_i > supply.unit_cap_for(faction.id)
            if unit_type == :air && supply.tech_tier_for(faction.id) < 2
              errors << "Air units require tech tier 2+"
            end
            if unit_type == :autonomous && supply.tech_tier_for(faction.id) < 3
              errors << "Autonomous units require tech tier 3+"
            end
          when :attack
            territory = map.territories[action.target.to_s] || map.territories[action.target]
            errors << "Territory not found" unless territory
            if territory
              errors << "Cannot attack own territory" if territory.owner_id == faction.id
              errors << "No adjacent territory to attack from" unless has_adjacent_owned?(faction, territory, map)
              errors << "Not enough units" if available_attack_units(faction) < action.amount.to_i
            end
          when :move
            from_id, to_id = action.target.to_s.split('->')
            from_t = map.territories[from_id]
            to_t = map.territories[to_id]
            errors << "Source territory not found" unless from_t
            errors << "Target territory not found" unless to_t
            if from_t && to_t
              errors << "Source not owned" unless from_t.owner_id == faction.id
              errors << "Target not owned" unless to_t.owner_id == faction.id
              errors << "Not adjacent" unless map.neighbors_of(from_id).include?(to_id)
              errors << "Not enough units" if from_t.total_units < action.amount.to_i
            end
          when :withdraw
            from_id, to_id = action.target.to_s.split('->')
            from_t = map.territories[from_id]
            to_t = map.territories[to_id]
            errors << "Source territory not found" unless from_t
            errors << "Target territory not found" unless to_t
            if from_t && to_t
              errors << "Target not owned" unless to_t.owner_id == faction.id
              errors << "Not enough units" if from_t.total_units < action.amount.to_i
            end
          when :fortify
            territory = map.territories[action.target.to_s] || map.territories[action.target]
            errors << "Territory not found" unless territory
            if territory
              errors << "Not your territory" unless territory.owner_id == faction.id
              errors << "Already at max fortification" if territory.fortification_level >= 5
              levels = action.amount.to_i
              cost = levels * 30
              errors << "Insufficient gold" if supply.treasury_of(faction.id) < cost
            end
          when :invest_tech
            errors << "Insufficient gold" if supply.treasury_of(faction.id) < action.amount.to_i
          when :relocate_capital
            territory = map.territories[action.target.to_s] || map.territories[action.target]
            errors << "Territory not found" unless territory
            if territory
              errors << "Not your territory" unless territory.owner_id == faction.id
              errors << "Insufficient gold (need 200)" if supply.treasury_of(faction.id) < 200
            end
          when :hold, :propose_pact, :accept_pact, :reject_pact, :break_pact,
               :send_delegate, :withdraw_delegate, :accept_delegate, :reject_delegate,
               :send_ambassador, :expel_ambassador, :send_spy,
               :propose_trade, :accept_trade, :break_trade
          end
          errors
        end

        private

        def faction_total_units(faction)
          faction.territories.sum(&:total_units)
        end

        def available_attack_units(faction)
          faction.territories.sum(&:total_units)
        end

        def has_adjacent_owned?(faction, target_territory, map)
          map.neighbors_of(target_territory.id).any? do |neighbor_id|
            neighbor = map.territories[neighbor_id.to_s] || map.territories[neighbor_id]
            neighbor && neighbor.owner_id == faction.id && neighbor.total_units > 0
          end
        end
      end
    end
  end
end
