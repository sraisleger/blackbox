require_relative 'warmonger'
require_relative 'turtle'
require_relative 'economist'
require_relative 'opportunist'
require_relative 'raider'
require_relative 'berserker'

module Blackbox
  module Crownfall
    module Profiles
      ALL_PROFILES = [
        Warmonger,
        Turtle,
        Economist,
        Opportunist,
        Raider,
        Berserker
      ].freeze

      PROFILE_MAP = {
        warmonger: Warmonger,
        turtle: Turtle,
        economist: Economist,
        opportunist: Opportunist,
        raider: Raider,
        berserker: Berserker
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
