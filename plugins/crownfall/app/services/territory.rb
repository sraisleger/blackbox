module Blackbox
  module Crownfall
    class Territory
      attr_reader :id, :name, :region, :base_yield, :base_defensibility,
                  :is_capital, :population, :terrain_type
      attr_accessor :owner_id, :units, :fortification_level, :production_points,
                    :allegiance

      TERRAIN_TYPES = [:plains, :mountains, :coastal, :forest, :desert].freeze

      def initialize(id:, name:, region:, base_yield:, defensibility:,
                     owner_id: nil, units: nil, is_capital: false,
                     population: 100, terrain_type: :plains)
        @id = id
        @name = name
        @region = region
        @base_yield = is_capital ? (base_yield * 1.5).to_i : base_yield
        @base_defensibility = is_capital ? defensibility + 0.2 : defensibility
        @is_capital = is_capital
        @population = population
        @terrain_type = terrain_type
        @owner_id = owner_id
        @units = units || { ground: 0, air: 0, naval: 0, autonomous: 0 }
        @fortification_level = 0
        @production_points = 0
        @allegiance = {}
      end

      def defensibility
        @base_defensibility + (@fortification_level * 0.1)
      end

      def total_units
        return @units if @units.is_a?(Integer)
        @units.values.sum
      end

      def unit_count(type)
        return @units if @units.is_a?(Integer)
        @units[type] || 0
      end

      def add_units(type, count)
        @units ||= { ground: 0, air: 0, naval: 0, autonomous: 0 }
        @units[type] = (@units[type] || 0) + count
      end

      def remove_units(type, count)
        @units ||= { ground: 0, air: 0, naval: 0, autonomous: 0 }
        @units[type] = [(@units[type] || 0) - count, 0].max
      end

      def set_units(type, count)
        @units ||= { ground: 0, air: 0, naval: 0, autonomous: 0 }
        @units[type] = count
      end

      def contested? = @owner_id.nil?

      def fortification_label
        case @fortification_level
        when 0 then "None"
        when 1..2 then "Light"
        when 3..4 then "Moderate"
        when 5 then "Heavy"
        else "Heavy"
        end
      end

      def allegiance_to(faction_id)
        @allegiance[faction_id] || 0.0
      end

      def set_allegiance(faction_id, score)
        @allegiance[faction_id] = score.clamp(0.0, 1.0)
      end

      def adjust_allegiance(faction_id, delta)
        current = @allegiance[faction_id] || 0.0
        @allegiance[faction_id] = (current + delta).clamp(0.0, 1.0)
      end

      def allegiance_multiplier
        owner_score = @allegiance[@owner_id] || 1.0
        if owner_score >= 0.8
          1.0
        elsif owner_score >= 0.5
          0.8
        elsif owner_score >= 0.3
          0.5
        else
          0.25
        end
      end

      def defense_allegiance_multiplier
        owner_score = @allegiance[@owner_id] || 1.0
        if owner_score >= 0.8
          1.0
        elsif owner_score >= 0.5
          0.9
        elsif owner_score >= 0.3
          0.75
        else
          0.5
        end
      end

      def to_s
        cap = @is_capital ? " ★" : ""
        "#{@name} (#{@region})#{cap}"
      end
    end
  end
end
