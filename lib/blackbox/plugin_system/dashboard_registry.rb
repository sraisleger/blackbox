# frozen_string_literal: true

module Blackbox
  module PluginSystem
    class DashboardRegistry
      def initialize
        @dashboards = {}
      end

      def register(definition)
        return unless definition.dashboard?

        config = definition.dashboard_config
        @dashboards[definition.identifier] = {
          identifier: definition.identifier,
          name: definition.name,
          route_segment: config[:route_segment],
          layout: config[:layout] || :standard,
          events: config[:events] || "*",
          hitl: config[:hitl] || false,
          definition: definition
        }
      end

      def all
        @dashboards.values
      end

      def find(identifier)
        @dashboards[identifier.to_s]
      end

      def clear!
        @dashboards = {}
      end
    end
  end
end
