module Blackbox
  module Crownfall
    class CombatResolver
      Result = Struct.new(:attacker_losses, :defender_losses, :territory_captured, :rolls,
                          :attacker_remaining, :defender_remaining)

      TERRAIN_MODIFIERS = {
        plains:    { ground_attack: 1.0, ground_defend: 1.0, air: 1.0, naval: 1.0, autonomous: 1.0 },
        mountains: { ground_attack: 0.8, ground_defend: 1.3, air: 1.0, naval: 0.0, autonomous: 1.0 },
        forest:    { ground_attack: 1.0, ground_defend: 1.2, air: 1.0, naval: 0.0, autonomous: 1.0 },
        coastal:   { ground_attack: 1.0, ground_defend: 1.0, air: 1.0, naval: 1.2, autonomous: 1.0 },
        desert:    { ground_attack: 0.9, ground_defend: 0.9, air: 1.0, naval: 0.0, autonomous: 1.1 }
      }.freeze

      UNIT_BASE_STRENGTH = {
        ground: 1.0, air: 1.5, naval: 1.2, autonomous: 1.0
      }.freeze

      def self.resolve(attacker_units:, defender_units:, defensibility:,
                       era_modifier: 1.0, terrain_type: :plains,
                       attacker_tech: 1, defender_tech: 1,
                       allegiance_defense_mult: 1.0, attacker_unit_types: nil)

        a_units = normalize_units(attacker_units)
        d_units = normalize_units(defender_units)

        a_power = compute_power(a_units, :attack, terrain_type, attacker_tech, era_modifier)
        d_power = compute_power(d_units, :defend, terrain_type, defender_tech, era_modifier,
                                defensibility, allegiance_defense_mult)

        a_remaining = a_power.to_f
        d_remaining = d_power.to_f
        rolls = []

        while a_remaining > 0 && d_remaining > 0
          a_roll = a_remaining * rand(0.5..1.5)
          d_roll = d_remaining * rand(0.5..1.5)

          if a_roll > d_roll
            loss = [d_remaining, (a_roll - d_roll) / era_modifier].min
            d_remaining -= loss
            a_remaining -= loss * 0.5
          else
            loss = [a_remaining, (d_roll - a_roll) / era_modifier].min
            a_remaining -= loss
            d_remaining -= loss * 0.3
          end

          rolls << { attacker_remaining: a_remaining.round, defender_remaining: d_remaining.round }
        end

        a_total = a_units.values.sum.to_f
        d_total = d_units.values.sum.to_f
        a_initial = a_power.to_f
        d_initial = d_power.to_f

        a_ratio = a_initial > 0 ? [a_remaining, 0].max / a_initial : 0.0
        d_ratio = d_initial > 0 ? [d_remaining, 0].max / d_initial : 0.0

        attacker_losses = (a_total * (1.0 - a_ratio)).round
        defender_losses = (d_total * (1.0 - d_ratio)).round
        captured = d_remaining <= 0 && a_remaining > 0

        a_remaining_units = distribute_remaining([a_remaining, 0].max.round, a_units, a_total)
        d_remaining_units = distribute_remaining([d_remaining, 0].max.round, d_units, d_total)

        Result.new(attacker_losses, defender_losses, captured, rolls,
                   a_remaining_units, d_remaining_units)
      end

      def self.win_probability(attacker_units:, defender_units:, defensibility:,
                               era_modifier: 1.0, terrain_type: :plains,
                               attacker_tech: 1, defender_tech: 1,
                               allegiance_defense_mult: 1.0)
        a_units = normalize_units(attacker_units)
        d_units = normalize_units(defender_units)

        return 0.0 if a_units.values.sum <= 0
        return 1.0 if d_units.values.sum <= 0

        a_power = compute_power(a_units, :attack, terrain_type, attacker_tech, era_modifier)
        d_power = compute_power(d_units, :defend, terrain_type, defender_tech, era_modifier,
                                defensibility, allegiance_defense_mult)

        ratio = a_power / (a_power + d_power)
        ratio.clamp(0.01, 0.99)
      end

      def self.compute_power(units, role, terrain, tech_tier, era_modifier,
                             defensibility = 0.0, allegiance_mult = 1.0)
        mods = TERRAIN_MODIFIERS[terrain] || TERRAIN_MODIFIERS[:plains]
        tech_mult = tech_multiplier(tech_tier)

        total = 0.0
        units.each do |type, count|
          next if count.nil? || count <= 0
          base = UNIT_BASE_STRENGTH[type] || 1.0

          if type == :autonomous
            base = 0.8 + 0.4 * tech_tier
          end

          terrain_key = type == :ground ? "ground_#{role}".to_sym : type
          terrain_mod = mods[terrain_key] || 1.0

          if type == :air
            terrain_mod = 1.0
          end

          total += count * base * terrain_mod * tech_mult
        end

        if role == :defend
          total *= (1.0 + (defensibility || 0.0))
          total *= allegiance_mult
        end

        total * era_modifier
      end

      def self.tech_multiplier(tier)
        case tier
        when 1 then 1.0
        when 2 then 1.2
        when 3 then 1.5
        when 4 then 1.8
        when 5 then 2.2
        else 1.0
        end
      end

      def self.normalize_units(units)
        return { ground: units.to_i } unless units.is_a?(Hash)
        { ground: 0, air: 0, naval: 0, autonomous: 0 }.merge(units)
      end

      def self.distribute_remaining(remaining, original_units, original_total)
        return { ground: 0, air: 0, naval: 0, autonomous: 0 } if original_total <= 0 || remaining <= 0
        result = {}
        original_units.each do |type, count|
          result[type] = (remaining * count / original_total).round
        end
        result
      end
    end
  end
end
