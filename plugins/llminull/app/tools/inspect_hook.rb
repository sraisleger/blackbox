# frozen_string_literal: true

module Llminull
  module Tool
    class InspectHook
      def self.name = "inspect_hook"
      def self.description = "Inspect an interactive hook in the current environment"

      def self.execute(hook_id:, **)
        { action: :inspect, hook_id: hook_id }
      end
    end
  end
end
