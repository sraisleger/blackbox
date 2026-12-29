module Blackbox
  module Crownfall
    class SupplyManager
      attr_reader :treasuries, :upkeep_rates, :unit_caps, :tech_tiers,
                  :tech_investments, :production_points, :diplomatic_slots

      TECH_COSTS = { 2 => 300, 3 => 600, 4 => 1000, 5 => 1500 }.freeze
      UNIT_COSTS = { ground: { gold: 20, pp: 1 }, air: { gold: 50, pp: 3 },
                     naval: { gold: 40, pp: 2 }, autonomous: { gold: 80, pp: 5 } }.freeze

      def initialize(starting_treasury:, unit_cap_per_faction:, upkeep_per_unit: 1)
        @treasuries = {}
        @upkeep_rates = {}
        @unit_caps = {}
        @tech_tiers = {}
        @tech_investments = {}
        @production_points = {}
        @diplomatic_slots = {}
        @default_upkeep = upkeep_per_unit
        @default_cap = unit_cap_per_faction
        @default_slots = 5
      end

      def register_faction!(faction_id, starting_amount:)
        @treasuries[faction_id] = starting_amount
        @upkeep_rates[faction_id] = @default_upkeep
        @unit_caps[faction_id] = @default_cap
        @tech_tiers[faction_id] = 1
        @tech_investments[faction_id] = 0
        @production_points[faction_id] = 20
        @diplomatic_slots[faction_id] = @default_slots
      end

      def credit_income!(faction_id, amount)
        @treasuries[faction_id] = (@treasuries[faction_id] || 0) + amount
      end

      def charge_upkeep!(faction_id, unit_count)
        cost = unit_count * (@upkeep_rates[faction_id] || @default_upkeep)
        @treasuries[faction_id] -= cost
      end

      def charge_build!(faction_id, unit_type, unit_count)
        costs = UNIT_COSTS[unit_type] || UNIT_COSTS[:ground]
        gold_cost = unit_count * costs[:gold]
        pp_cost = unit_count * costs[:pp]
        @treasuries[faction_id] -= gold_cost
        @production_points[faction_id] = (@production_points[faction_id] || 0) - pp_cost
      end

      def charge_gold!(faction_id, amount)
        @treasuries[faction_id] -= amount
      end

      def credit_pp!(faction_id, amount)
        @production_points[faction_id] = (@production_points[faction_id] || 0) + amount
      end

      def invest_tech!(faction_id, gold_amount)
        @treasuries[faction_id] -= gold_amount
        @tech_investments[faction_id] = (@tech_investments[faction_id] || 0) + gold_amount
        check_tech_upgrade!(faction_id)
      end

      def check_tech_upgrade!(faction_id)
        current_tier = @tech_tiers[faction_id] || 1
        next_tier = current_tier + 1
        return unless TECH_COSTS.key?(next_tier)
        if (@tech_investments[faction_id] || 0) >= TECH_COSTS[next_tier]
          @tech_tiers[faction_id] = next_tier
          @tech_investments[faction_id] -= TECH_COSTS[next_tier]
          Blackbox::EventBus.publish('crownfall.tech_upgraded', {
            faction_id: faction_id, new_tier: next_tier
          })
        end
      end

      def tech_tier_for(faction_id)
        @tech_tiers[faction_id] || 1
      end

      def tech_multiplier_for(faction_id)
        tier = tech_tier_for(faction_id)
        case tier
        when 1 then 1.0
        when 2 then 1.2
        when 3 then 1.5
        when 4 then 1.8
        when 5 then 2.2
        else 1.0
        end
      end

      def command_capacity_for(faction_id, map, sub_commander_count: 0)
        base = 4
        commander_bonus = sub_commander_count * 3
        regions = map.regions_controlled_by(faction_id)
        region_bonus = regions * 2
        clusters = map.clusters_for(faction_id)
        cluster_penalty = clusters.empty? ? 0 : (clusters.size - 1)
        capital = map.capital_of(faction_id)
        capital_bonus = capital && capital.owner_id == faction_id ? 1 : 0

        cc = base + commander_bonus + region_bonus - cluster_penalty + capital_bonus
        [cc, 2].max
      end

      def can_afford?(faction_id, cost)
        (@treasuries[faction_id] || 0) >= cost
      end

      def can_afford_units?(faction_id, unit_type, count)
        costs = UNIT_COSTS[unit_type] || UNIT_COSTS[:ground]
        gold_ok = can_afford?(faction_id, count * costs[:gold])
        pp_ok = (@production_points[faction_id] || 0) >= count * costs[:pp]
        gold_ok && pp_ok
      end

      def treasury_of(faction_id)
        @treasuries[faction_id] || 0
      end

      def pp_of(faction_id)
        @production_points[faction_id] || 0
      end

      def unit_cap_for(faction_id)
        @unit_caps[faction_id] || @default_cap
      end

      def slots_for(faction_id)
        @diplomatic_slots[faction_id] || @default_slots
      end

      def add_slot!(faction_id, count = 1)
        @diplomatic_slots[faction_id] = (@diplomatic_slots[faction_id] || @default_slots) + count
      end
    end
  end
end
