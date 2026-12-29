# frozen_string_literal: true

module Agents
  # Demo agent that exercises the Agent::Base lifecycle (idle → standby →
  # booting → active → paused → halted), tool registration, EventBus
  # event publishing, and LLM::Provider resolution (without making
  # actual API calls — just verifies the provider chain).
  class DemoAgent < Blackbox::Agent::Base
    def self.key
      "blackbox_demo"
    end

    def self.label
      "Blackbox Demo Agent"
    end

    def self.icon
      "fa-solid fa-robot"
    end

    def self.description
      "A demo agent that exercises the full agent lifecycle and LLM provider chain."
    end

    def initialize(name: "DemoAgent", workspace: nil, role: :demo, **options)
      super
      @demo_results = []
    end

    # Override execute_prompt to avoid real LLM calls — just record the prompt
    def execute_prompt(prompt, _context = {})
      @demo_results << { prompt: prompt, timestamp: Time.now }

      {
        status: :ok,
        content: "[DemoAgent] Received prompt (#{prompt.length} chars). LLM provider: #{llm_provider_name}",
        metadata: { demo: true, result_count: @demo_results.size }
      }
    end

    def demo_results
      @demo_results.dup
    end

    # Verify the LLM provider chain without making a real call
    def llm_provider_name
      provider = Blackbox::LLM::Provider.default
      provider.model
    rescue => e
      "provider_error: #{e.message}"
    end

    # Run a full lifecycle demonstration
    def run_lifecycle_demo!(workspace:)
      standby!
      boot!(workspace: workspace)

      result = process("Hello from demo agent!")

      pause!
      resume!
      halt!

      {
        lifecycle: [:standby, :booting, :active, :paused, :active, :halted],
        final_mode: @mode,
        processed: result,
        results_count: @demo_results.size
      }
    end
  end
end
