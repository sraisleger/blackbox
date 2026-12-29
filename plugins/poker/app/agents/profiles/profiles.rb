require_relative 'tight_aggressive'
require_relative 'loose_aggressive'
require_relative 'tight_passive'
require_relative 'loose_passive'
require_relative 'gto_balanced'
require_relative 'maniac'

module Blackbox
  module Poker
    module Profiles
      ALL_PROFILES = [
        TightAggressive,
        LooseAggressive,
        TightPassive,
        LoosePassive,
        GTOBalanced,
        Maniac
      ].freeze

      PROFILE_MAP = {
        tight_aggressive: TightAggressive,
        loose_aggressive: LooseAggressive,
        tight_passive: TightPassive,
        loose_passive: LoosePassive,
        gto_balanced: GTOBalanced,
        maniac: Maniac
      }.freeze

      def self.[](name)
        PROFILE_MAP[name.to_sym]
      end

      def self.all
        ALL_PROFILES
      end
    end
  end
end
