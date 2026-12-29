module Blackbox
  module Crownfall
    class Unit
      attr_reader :type, :count, :tech_tier
      attr_accessor :count

      def initialize(type: :infantry, count: 0, tech_tier: 1)
        @type = type
        @count = count
        @tech_tier = tech_tier
      end

      def power
        @count * tech_multiplier
      end

      def tech_multiplier
        case @tech_tier
        when 1 then 1.0
        when 2 then 1.3
        when 3 then 1.7
        when 4 then 2.2
        else 1.0
        end
      end

      def to_s
        "#{@count} #{@type} (T#{@tech_tier})"
      end
    end
  end
end
