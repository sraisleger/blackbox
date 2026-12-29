# frozen_string_literal: true

require 'leashed'

module Blackbox
  module LeashedBridge
    GOVERNANCE_PATTERNS = [
      /agent\./,
      /tool\.executed/,
      /tool\.error/,
      /session\.completed/,
      /workspace\./,
      /hitl\./,
      /wired\.events\./
    ].freeze

    class << self
      def install!
        return unless defined?(::Leashed) && Leashed.booted?

        EventBus.subscribe('*') do |event|
          name = event.respond_to?(:name) ? event.name : event[:name]
          data = event.respond_to?(:data) ? event.data : event[:data]
          Leashed.audit.emit("blackbox.#{name}", data || {}) if governance_relevant?(name)
        end

        Leashed.audit.subscribe('gate.*') { |p| EventBus.publish("leashed.#{p[:event_name]}", p) }
        Leashed.audit.subscribe('rule.*') { |p| EventBus.publish("leashed.#{p[:event_name]}", p) }
      end

      def governance_relevant?(name)
        GOVERNANCE_PATTERNS.any? { |p| p.match?(name.to_s) }
      end
    end
  end
end
