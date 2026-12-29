# frozen_string_literal: true

require "securerandom"

module Interactions
  # Demo interaction that exercises the Work::Interactions::Base lifecycle,
  # agent roster management, EventBus publishing, and Wired bridge events.
  class DemoInteraction < Blackbox::Work::Interactions::Base
    def self.desc
      "A demo interaction that exercises the full Blackbox interaction lifecycle " \
        "with EventBus publishing, agent roster management, and Wired bridge events."
    end

    def self.key
      "blackbox_demo"
    end

    def self.label
      "Blackbox Demo Interaction"
    end

    def self.icon
      "fa-solid fa-vial"
    end

    def initialize(workspace:, supervisor: nil, context: {})
      super
      @context[:interaction_type] = :demo
      @tick_count = 0
      setup_demo_listeners
    end

    def run_interaction(_pipeline_context = nil)
      publish_event(:demo_started, { agent_count: agent_count })

      results = []
      @agents.each_key do |agent_id|
        results << { agent_id: agent_id, status: :processed }
      end

      publish_event(:demo_completed, { results: results })
      { results: results, interaction_id: @id }
    end

    def tick!
      @tick_count += 1
      publish_event(:demo_tick, { tick: @tick_count })
      @tick_count
    end

    def tick_count
      @tick_count
    end

    private

    def setup_demo_listeners
      on(:agent_joined) do |event_data|
        Blackbox::EventBus.publish("demo.agent_joined", event_data[:data])
      end

      on(:demo_tick) do |event_data|
        Blackbox::EventBus.publish("demo.tick_received", event_data[:data])
      end
    end
  end
end
