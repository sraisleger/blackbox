# frozen_string_literal: true

# Blackbox Demo Plugin — Comprehensive Integration Test Runner
# Exercises every Blackbox + Wired subsystem to verify wiring.
#
# Usage:
#   bundle exec rails runner plugins/blackbox_demo/examples/run_all.rb
#   bundle exec rails runner plugins/blackbox_demo/examples/run_all.rb VERBOSE=1

# Explicit requires — plugin autoload paths are not yet wired into Zeitwerk
# at boot time. The Loader will be updated to use push_dir for all paths.
plugin_root = File.expand_path("..", __dir__)
require_relative "#{plugin_root}/app/interactions/demo_interaction"
require_relative "#{plugin_root}/app/tools/demo_tool"
require_relative "#{plugin_root}/app/agents/demo_agent"
require_relative "#{plugin_root}/app/services/demo_behavior_stack"

module BlackboxDemo
  module IntegrationTest
    class << self
      attr_reader :results, :failures, :passes

      def run!(verbose: false)
        @verbose = verbose
        @results = []
        @failures = []
        @passes = 0

        puts "=" * 60
        puts "  Blackbox Integration Test Suite"
        puts "  Date: #{Time.now.utc}"
        puts "=" * 60
        puts

        # Subscribe to EventBus for event verification
        event_log = []
        Blackbox::EventBus.subscribe("*") do |event|
          event_log << event
        end

        test("PluginSystem registry") do
          registry = Blackbox::PluginSystem.registry
          assert registry.count >= 2, "Expected >= 2 plugins, got #{registry.count}"
          ids = registry.all.map(&:identifier)
          assert ids.include?("blackbox_demo"), "blackbox_demo not in registry: #{ids}"
          assert ids.include?("poker"), "poker not in registry: #{ids}"
        end

        test("Plugin DB sync") do
          assert defined?(Blackbox::Plugin), "Blackbox::Plugin AR model not defined"
          count = Blackbox::Plugin.count
          assert count >= 2, "Expected >= 2 DB records, got #{count}"
          demo = Blackbox::Plugin.find_by(identifier: "blackbox_demo")
          assert demo, "blackbox_demo not in DB"
          assert demo.enabled?, "blackbox_demo not enabled"
          assert demo.metadata["name"] == "Blackbox Demo", "Wrong name: #{demo.metadata['name']}"
        end

        test("Type registries") do
          assert defined?(InteractionPlugin), "InteractionPlugin not defined"
          assert defined?(ToolPlugin), "ToolPlugin not defined"
          assert defined?(AgentPlugin), "AgentPlugin not defined"
          assert defined?(BehaviorPlugin), "BehaviorPlugin not defined"

          assert InteractionPlugin.all_types.include?("blackbox_demo"), "InteractionPlugin missing demo"
          assert ToolPlugin.all_types.include?("blackbox_demo"), "ToolPlugin missing demo"
          assert AgentPlugin.all_types.include?("blackbox_demo"), "AgentPlugin missing demo"
          assert BehaviorPlugin.all_types.include?("blackbox_demo"), "BehaviorPlugin missing demo"
        end

        test("Workspace creation") do
          @workspace = Blackbox::Workspace.create(
            root_path: Dir.mktmpdir("bb_demo"),
            permissions: { read: ["**"], write: ["**"], execute: ["**"] }
          )
          assert @workspace, "Workspace not created"
          assert @workspace.box_name, "Workspace has no box_name"
          assert @workspace.permissions.can_read?("test.txt"), "Workspace read permission failed"
        end

        test("EventBus publish/subscribe") do
          received = []
          Blackbox::EventBus.subscribe("test.ping") do |event|
            received << event
          end
          Blackbox::EventBus.publish("test.ping", { data: "hello" })
          assert received.size == 1, "EventBus subscriber not called"
          assert received.first.data[:data] == "hello", "EventBus data mismatch"
        end

        test("Tool::Registry") do
          Blackbox::Tool::Registry.register(::Tools::DemoTool)
          assert Blackbox::Tool::Registry.list.include?("demo_status_check"),
                 "DemoTool not in registry: #{Blackbox::Tool::Registry.list}"

          result = Blackbox::Tool::Registry.execute("demo_status_check", { scope: "plugins" })
          assert result[:plugins], "Tool execution returned no plugins key"
          assert result[:plugins][:count] >= 2, "Tool reports < 2 plugins"
        end

        test("Agent lifecycle") do
          @agent = ::Agents::DemoAgent.new(name: "TestDemoAgent", workspace: @workspace, role: :tester)
          @agent_registry = Blackbox::Agent::Registry.new
          @agent_registry.register(@agent)

          assert @agent.idle?, "Agent should start idle"
          @agent.standby!
          assert @agent.mode == :standby, "Agent should be standby"

          result = @agent.run_lifecycle_demo!(workspace: @workspace)
          assert result[:final_mode] == :halted, "Agent should end halted, got #{result[:final_mode]}"
          assert result[:processed][:status] == :ok, "Agent process failed"
          assert result[:results_count] == 1, "Should have 1 result, got #{result[:results_count]}"
        end

        test("LLM::Provider resolution") do
          provider = @agent.llm_provider_name
          assert provider, "LLM provider returned nil"
          log "  LLM provider model: #{provider}"
        end

        test("Work::Interactions::Base lifecycle") do
          @interaction = ::Interactions::DemoInteraction.new(
            workspace: @workspace,
            context: { test: true }
          )
          assert @interaction.initialized?, "Interaction should start initialized"
          assert @interaction.agent_count == 0, "Interaction should have 0 agents"

          @interaction.add_agent(@agent, :demo_agent)
          assert @interaction.agent_count == 1, "Interaction should have 1 agent"

          @interaction.start
          assert @interaction.active?, "Interaction should be active"

          @interaction.tick!
          assert @interaction.tick_count == 1, "Tick count should be 1"

          @interaction.pause
          assert @interaction.paused?, "Interaction should be paused"

          @interaction.resume
          assert @interaction.active?, "Interaction should be active again"

          @interaction.stop
          assert @interaction.completed?, "Interaction should be completed"
          assert @interaction.duration, "Interaction should have duration"
        end

        test("Work::Interactions::Collaborative") do
          agent2 = ::Agents::DemoAgent.new(name: "CollabAgent2", workspace: @workspace, role: :collaborator)

          collab = Blackbox::Work::Interactions::Collaborative.new(
            workspace: @workspace,
            context: { test: true }
          )
          collab.add_collaborator(@agent)
          collab.add_collaborator(agent2)

          assert collab.agent_count == 2, "Collaborative should have 2 agents"
          collab.start
          assert collab.active?, "Collaborative should be active"
          collab.stop
          assert collab.completed?, "Collaborative should be completed"
        end

        test("Work::Interactions::Autonomous") do
          auto = Blackbox::Work::Interactions::Autonomous.new(
            workspace: @workspace,
            coordinator: @agent,
            context: { test: true }
          )
          agent3 = ::Agents::DemoAgent.new(name: "AutoAgent3", workspace: @workspace, role: :worker)
          auto.add_autonomous_agent(agent3, :worker)

          assert auto.agent_count == 2, "Autonomous should have 2 agents (coordinator + worker)"
          auto.start
          assert auto.active?, "Autonomous should be active"

          auto.register_activity(agent3, :completed, { summary: "test task done" })
          log = auto.get_activity_log
          assert log.any?, "Activity log should not be empty"

          auto.stop
          assert auto.completed?, "Autonomous should be completed"
        end

        test("Wired integration") do
          unless defined?(Blackbox::Wired) && Blackbox::Wired.active?
            log "  Wired not active — skipping Wired tests"
            next
          end

          log "  Wired is active — running full Wired integration"

          # Behavior stack
          behavior = ::Behaviors::DemoBehaviorStack.new
          bresult = behavior.run_integration_test!
          assert bresult[:wired_active] == true, "Wired should be active"
          assert bresult[:tick_count] >= 1, "Should have at least 1 tick"
          log "  Wired has layers: #{bresult[:wired_has_layers]}"
          log "  Wired has clocks: #{bresult[:wired_has_clocks]}"
          log "  Wired has events: #{bresult[:wired_has_events]}"
          log "  Stack built: #{bresult[:stack_built]}"

          if bresult[:wired_has_layers]
            assert bresult[:stack_built] == true, "Behavior stack should be built when layers available"
            log "  Behavior state after apply: #{bresult[:state_after_apply]}"
          end

          # Clock integration (only if clocks module is loaded)
          if bresult[:wired_has_clocks]
            clock = behavior.setup_clock!(interval: 0.5)
            assert clock, "Clock should be created when clocks module available"
            log "  Clock created: #{clock.class.name}"
          end

          # Workspace Wired integration (only if Wired::Workspace is loaded)
          if defined?(::Wired::Workspace)
            dworkspace = Blackbox::Workspace.create(
              root_path: Dir.mktmpdir("bb_wired"),
              wired: true
            )
            assert dworkspace.wired?, "Workspace should have Wired enabled"
            snap = dworkspace.snapshot
            assert snap[:wired], "Snapshot should include Wired state"
            log "  Wired workspace snapshot: #{snap[:wired]}"
          else
            log "  Wired::Workspace not loaded — skipping workspace Wired test"
          end
        end

        test("EventBus event verification") do
          demo_events = event_log.select do |e|
            e.name.start_with?("demo.") ||
            e.name.start_with?("work.interaction.") ||
            e.name.start_with?("agent.") ||
            e.name.start_with?("tool.")
          end
          assert demo_events.size > 0, "No demo/work events captured"
          log "  Captured #{demo_events.size} demo/work events"
          log "  Event names: #{demo_events.map(&:name).uniq.first(10)}"
        end

        test("Plugin route loading") do
          routes_file = Blackbox::PluginSystem.registry.find("blackbox_demo")&.root_path&.join("config", "routes.rb")
          assert !routes_file&.exist?, "Demo plugin should not have routes file (expected)"
          log "  No routes file for demo plugin (expected)"
        end

        # Summary
        puts
        puts "=" * 60
        puts "  RESULTS: #{@passes} passed, #{@failures.size} failed"
        puts "=" * 60

        if @failures.any?
          puts
          puts "  FAILURES:"
          @failures.each do |f|
            puts "    - #{f[:test]}: #{f[:error]}"
          end
          puts
          puts "  STATUS: FAIL"
        else
          puts
          puts "  STATUS: ALL CHECKS PASSED"
        end
        puts

        @failures.empty?
      end

      private

      def test(name, &block)
        print "  #{name}... "
        begin
          block.call
          @passes += 1
          @results << { test: name, status: :pass }
          puts "PASS"
        rescue => e
          @failures << { test: name, error: e.message }
          @results << { test: name, status: :fail, error: e.message }
          puts "FAIL: #{e.message}"
          puts e.backtrace.first(3).map { |l| "    #{l}" } if @verbose
        end
      end

      def assert(condition, message = "assertion failed")
        raise message unless condition
      end

      def log(message)
        puts message if @verbose
      end
    end
  end
end

# Run if executed directly
if __FILE__ == $0
  verbose = ENV["VERBOSE"] == "1" || ARGV.include?("--verbose")
  exit(BlackboxDemo::IntegrationTest.run!(verbose:) ? 0 : 1)
end
