# frozen_string_literal: true

require "concurrent"

module Blackbox
  module HITL
    class Manager
      class TimeoutError < StandardError; end

      class << self
        def instance
          @instance ||= new
        end
      end

      def initialize
        @pending = {}
        @mutex = Mutex.new
      end

      def await_decision(interaction_id, prompt:, options:, timeout: 300)
        ivar = Concurrent::IVar.new

        @mutex.synchronize do
          @pending[interaction_id.to_s] = ivar
        end

        Blackbox::EventBus.publish("hitl.decision_requested", {
          interaction_id: interaction_id.to_s,
          prompt: prompt,
          options: options,
          timestamp: Time.now
        })

        result = ivar.value(timeout)
        raise TimeoutError, "HITL decision timed out for #{interaction_id}" if result.nil?

        result
      ensure
        @mutex.synchronize { @pending.delete(interaction_id.to_s) }
      end

      def resolve(interaction_id, decision:, payload: {})
        @mutex.synchronize do
          ivar = @pending[interaction_id.to_s]
          return false unless ivar

          ivar.set({ decision: decision, payload: payload })
        end

        Blackbox::EventBus.publish("hitl.decision_resolved", {
          interaction_id: interaction_id.to_s,
          decision: decision,
          timestamp: Time.now
        })

        true
      end

      def pending_requests
        @mutex.synchronize { @pending.keys.dup }
      end

      def pending?
        @mutex.synchronize { @pending.any? }
      end
    end
  end
end
