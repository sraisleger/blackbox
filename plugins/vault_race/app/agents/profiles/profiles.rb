require_relative 'solver'
require_relative 'scout'
require_relative 'communicator'

module Blackbox
  module VaultRace
    module Profiles
      ALL_ROLES = [Solver, Scout, Communicator].freeze

      ROLE_MAP = {
        solver: Solver,
        scout: Scout,
        communicator: Communicator
      }.freeze

      def self.[](name) = ROLE_MAP[name.to_sym]
      def self.all = ALL_ROLES
    end
  end
end
