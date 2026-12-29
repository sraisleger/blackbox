# Blackbox Agent Layer — Integration Spec
# Date: 2026-02-12
#
# Tests the Agent::Base, Agent::Registry, Agent::Orchestrator,
# and Workspace lifecycle integration.

require_relative '../../spec/spec_helper' rescue nil
require 'tmpdir'
require_relative '../../lib/blackbox'

RSpec.describe 'Blackbox Agent Layer' do
	before(:each) do
		Blackbox::EventBus.clear_events!
	end

	describe Blackbox::Agent::Base do
		let(:workspace) do
			Blackbox::Workspace.new(
				root_path: Dir.mktmpdir,
				box_name: 'test_workspace'
			)
		end

		let(:agent) do
			Blackbox::Agent::Base.new(
				name: 'TestAgent',
				role: :developer,
				instructions: ['You are a helpful coding assistant.']
			)
		end

		describe 'initialization' do
			it 'creates an agent with name, role, and instructions' do
				expect(agent.name).to eq('TestAgent')
				expect(agent.role).to eq(:developer)
				expect(agent.instructions.size).to eq(1)
				expect(agent.mode).to eq(:idle)
			end

			it 'generates a unique id' do
				other = Blackbox::Agent::Base.new(name: 'OtherAgent')
				expect(agent.id).not_to eq(other.id)
			end

			it 'publishes agent.created event' do
				Blackbox::EventBus.clear_events!
				_fresh = Blackbox::Agent::Base.new(name: 'EventTest', role: :tester)
				events = Blackbox::EventBus.recent_events(10)
				created = events.find { |e| e.name == 'agent.created' }
				expect(created).not_to be_nil
				expect(created.data[:name]).to eq('EventTest')
			end
		end

		describe 'lifecycle' do
			it 'transitions through standby → boot → active' do
				agent.standby!
				expect(agent.mode).to eq(:standby)

				agent.boot!(workspace: workspace)
				expect(agent.active?).to be true
				expect(agent.session).not_to be_nil
				expect(agent.workspace).to eq(workspace)
			end

			it 'supports pause and resume' do
				agent.boot!(workspace: workspace)

				agent.pause!
				expect(agent.paused?).to be true

				agent.resume!
				expect(agent.active?).to be true
			end

			it 'supports hold and resume' do
				agent.boot!(workspace: workspace)

				agent.hold!
				expect(agent.held?).to be true

				agent.resume!
				expect(agent.active?).to be true
			end

			it 'supports halt!' do
				agent.boot!(workspace: workspace)
				agent.halt!
				expect(agent.halted?).to be true
			end

			it 'supports stop → idle' do
				agent.boot!(workspace: workspace)
				agent.stop!
				expect(agent.idle?).to be true
			end

			it 'supports restart' do
				agent.boot!(workspace: workspace)
				agent.restart!
				expect(agent.active?).to be true
			end

			it 'supports reset' do
				agent.boot!(workspace: workspace)
				agent.reset!
				expect(agent.idle?).to be true
				expect(agent.session).to be_nil
			end

			it 'raises on invalid transitions' do
				expect { agent.pause! }.to raise_error(Blackbox::Agent::StateError)
				expect { agent.resume! }.to raise_error(Blackbox::Agent::StateError)
			end

			it 'refuses boot without workspace' do
				agent.standby!
				expect { agent.boot! }.to raise_error(Blackbox::Agent::StateError, /workspace/)
			end
		end

		describe '#process' do
			before { agent.boot!(workspace: workspace) }

			it 'adds messages to the session' do
				agent.process('Hello')
				expect(agent.session.messages.map { |m| m.role.to_sym }).to include(:user)
			end

			it 'raises when not active' do
				agent.pause!
				expect { agent.process('Hello') }.to raise_error(Blackbox::Agent::StateError)
			end

			it 'runs before/after hooks' do
				hook_calls = []
				agent.on(:before_action) { |p| hook_calls << [:before, p[:type]] }
				agent.on(:after_action) { |p| hook_calls << [:after, p[:type]] }

				agent.process('test')
				expect(hook_calls).to eq([[:before, :process], [:after, :process]])
			end
		end

		describe '#use_tool' do
			let(:tool) do
				->(message:) { "Echoed: #{message}" }
			end

			before do
				agent.register_tool(:echo)
				agent.tools[:echo] = tool
				agent.boot!(workspace: workspace)
			end

			it 'executes a registered tool' do
				result = agent.use_tool(:echo, message: 'hello')
				expect(result).to eq('Echoed: hello')
			end

			it 'raises for unregistered tool' do
				expect { agent.use_tool(:missing) }.to raise_error(Blackbox::Agent::NotFoundError)
			end
		end

		describe 'Chi integration' do
			before { agent.boot!(workspace: workspace) }

			it 'satisfies Chi::Agent interface' do
				expect(agent).to respond_to(:process_flow)
				expect(agent).to respond_to(:on_transition)
				expect(agent).to respond_to(:on_flow_complete)
				expect(agent).to respond_to(:on_flow_error)
				expect(agent).to respond_to(:enhance_context)
			end

			it 'enhances context with agent info' do
				ctx = {}
				agent.enhance_context(ctx)
				expect(ctx[:agent_id]).to eq(agent.id)
				expect(ctx[:agent_name]).to eq('TestAgent')
				expect(ctx[:agent_role]).to eq(:developer)
				expect(ctx[:workspace_name]).to eq('test_workspace')
			end
		end

		describe '#system_prompt' do
			it 'builds from role and instructions' do
				prompt = agent.system_prompt
				expect(prompt).to include('TestAgent')
				expect(prompt).to include('developer')
				expect(prompt).to include('helpful coding assistant')
			end
		end
	end

	describe Blackbox::Agent::Registry do
		let(:registry) { Blackbox::Agent::Registry.new }
		let(:workspace) do
			Blackbox::Workspace.new(root_path: Dir.mktmpdir, box_name: 'test_ws')
		end

		let(:agent1) { Blackbox::Agent::Base.new(name: 'Agent1', role: :developer) }
		let(:agent2) { Blackbox::Agent::Base.new(name: 'Agent2', role: :reviewer) }
		let(:agent3) { Blackbox::Agent::Base.new(name: 'Agent3', role: :developer) }

		describe '#register / #find' do
			it 'registers and finds agents by id' do
				registry.register(agent1)
				expect(registry.find(agent1.id)).to eq(agent1)
			end

			it 'prevents duplicate registration' do
				registry.register(agent1)
				expect { registry.register(agent1) }.to raise_error(Blackbox::Agent::Error)
			end

			it 'finds by name' do
				registry.register(agent1)
				expect(registry.find_by_name('Agent1')).to eq(agent1)
			end

			it 'finds by role' do
				registry.register(agent1)
				registry.register(agent3)
				devs = registry.find_by_role(:developer)
				expect(devs.size).to eq(2)
			end
		end

		describe '#unregister' do
			it 'removes an agent' do
				registry.register(agent1)
				registry.unregister(agent1.id)
				expect(registry.find(agent1.id)).to be_nil
				expect(registry.count).to eq(0)
			end
		end

		describe '#active' do
			it 'returns only active agents' do
				registry.register(agent1)
				registry.register(agent2)
				agent1.boot!(workspace: workspace)

				expect(registry.active.size).to eq(1)
				expect(registry.active.first).to eq(agent1)
			end
		end

		describe '#halt_all! / #stop_all!' do
			it 'halts all active agents' do
				registry.register(agent1)
				agent1.boot!(workspace: workspace)

				registry.halt_all!
				expect(agent1.halted?).to be true
			end

			it 'stops all agents' do
				registry.register(agent1)
				agent1.boot!(workspace: workspace)

				registry.stop_all!
				expect(agent1.idle?).to be true
			end
		end
	end

	describe Blackbox::Agent::Orchestrator do
		let(:workspace) do
			Blackbox::Workspace.new(root_path: Dir.mktmpdir, box_name: 'orch_ws')
		end

		let(:orchestrator) { Blackbox::Agent::Orchestrator.new(name: :test_orch) }

		let(:analyzer) do
			agent = Blackbox::Agent::Base.new(name: 'Analyzer', role: :analyst)
			# Add a custom action
			def agent.analyze(inputs, context)
				context[:analysis] = "#{inputs[:data]} analyzed"
				{ status: :success, analysis: context[:analysis] }
			end
			agent
		end

		let(:reporter) do
			agent = Blackbox::Agent::Base.new(name: 'Reporter', role: :reporter)
			def agent.report(inputs, context)
				context[:report] = "Report: #{inputs[:analysis_result]}"
				{ status: :success, report: context[:report] }
			end
			agent
		end

		before do
			[analyzer, reporter].each { |a| a.boot!(workspace: workspace) }
			orchestrator.register_agent(:analyzer, analyzer)
			orchestrator.register_agent(:reporter, reporter)
		end

		describe '#define_workflow / #execute_workflow' do
			it 'defines and executes a multi-step workflow' do
				orchestrator.define_workflow(:analyze_and_report) do
					step :analyze,
						agent: :analyzer,
						action: :analyze,
						inputs: { data: :input_data },
						outputs: { analysis: :analysis_result }

					step :report,
						agent: :reporter,
						action: :report,
						inputs: { analysis_result: :analysis_result },
						outputs: { report: :final_report }
				end

				result = orchestrator.execute_workflow(:analyze_and_report, {
					input_data: 'test data'
				})

				expect(result[:status]).to eq(:complete)
				expect(result[:steps].size).to eq(2)
				expect(result[:steps].all? { |s| s[:status] == :success }).to be true
				expect(result[:context][:analysis_result]).to eq('test data analyzed')
				expect(result[:context][:final_report]).to eq('Report: test data analyzed')
			end
		end

		describe 'error handling' do
			it 'handles step errors' do
				failing_agent = Blackbox::Agent::Base.new(name: 'Failer', role: :worker)
				def failing_agent.fail_action(inputs, context)
					raise "intentional failure"
				end
				failing_agent.boot!(workspace: workspace)
				orchestrator.register_agent(:failer, failing_agent)

				orchestrator.define_workflow(:failing_flow) do
					step :fail_step, agent: :failer, action: :fail_action, inputs: {}, outputs: {}
				end

				result = orchestrator.execute_workflow(:failing_flow)
				expect(result[:status]).to eq(:error)
				expect(result[:error].message).to eq('intentional failure')
			end

			it 'raises on unknown workflow' do
				expect { orchestrator.execute_workflow(:nonexistent) }.to raise_error(Blackbox::Agent::NotFoundError)
			end
		end

		describe '#boot_all!' do
			it 'boots all registered agents' do
				new_agent = Blackbox::Agent::Base.new(name: 'NewOne', role: :helper)
				new_orch = Blackbox::Agent::Orchestrator.new
				new_orch.register_agent(:helper, new_agent)

				new_orch.boot_all!(workspace: workspace)
				expect(new_agent.active?).to be true
			end
		end
	end

	describe 'Workspace Lifecycle' do
		let(:workspace) do
			Blackbox::Workspace.new(root_path: Dir.mktmpdir, box_name: 'lifecycle_ws')
		end

		it 'supports lock → boot → active → pause → resume → stop' do
			workspace.lock!(owner: 'test_user')
			expect(workspace.locked?).to be true

			workspace.boot!
			expect(workspace.workspace_active?).to be true
			expect(workspace.agent_registry).to be_a(Blackbox::Agent::Registry)

			workspace.pause!
			expect(workspace.workspace_paused?).to be true

			workspace.resume!
			expect(workspace.workspace_active?).to be true

			workspace.stop!
			expect(workspace.workspace_stopped?).to be true
		end

		it 'supports halt!' do
			workspace.boot!
			workspace.halt!
			expect(workspace.workspace_halted?).to be true
		end

		it 'supports restart' do
			workspace.boot!
			workspace.restart!
			expect(workspace.workspace_active?).to be true
		end

		it 'supports reset' do
			workspace.boot!
			workspace.reset!
			expect(workspace.agent_registry).to be_nil
		end

		it 'supports RSVP' do
			now = Time.now
			rsvp = workspace.rsvp(
				register: now,
				open: now + 300,
				start: now + 600,
				until_time: now + 3600
			)

			expect(rsvp[:register]).to eq(now)
			expect(rsvp[:start]).to eq(now + 600)
		end

		it 'includes lifecycle in snapshot' do
			workspace.boot!
			snap = workspace.snapshot
			expect(snap[:lifecycle_state]).to eq(:active)
			expect(snap[:agent_count]).to eq(0)
		end
	end

	describe 'Full Integration' do
		it 'creates a workspace, boots agents, runs a workflow' do
			# Create workspace
			workspace = Blackbox::Workspace.new(
				root_path: Dir.mktmpdir,
				box_name: 'integration_ws'
			)
			workspace.boot!

			# Create orchestrator
			orch = Blackbox::Agent::Orchestrator.new(
				name: :integration,
				registry: workspace.agent_registry
			)

			# Create agents
			planner = Blackbox::Agent::Base.new(name: 'Planner', role: :planner)
			def planner.plan(inputs, context)
				context[:plan] = "Plan for: #{inputs[:goal]}"
				{ status: :success, plan: context[:plan] }
			end

			executor = Blackbox::Agent::Base.new(name: 'Executor', role: :executor)
			def executor.execute_plan(inputs, context)
				context[:result] = "Executed: #{inputs[:the_plan]}"
				{ status: :success, result: context[:result] }
			end

			# Register and boot
			orch.register_agent(:planner, planner)
			orch.register_agent(:executor, executor)
			orch.boot_all!(workspace: workspace)

			# Verify agents are in the workspace registry
			expect(workspace.agent_registry.count).to eq(2)
			expect(workspace.agent_registry.active.size).to eq(2)

			# Define and run workflow
			orch.define_workflow(:plan_and_execute) do
				step :make_plan,
					agent: :planner,
					action: :plan,
					inputs: { goal: :objective },
					outputs: { plan: :the_plan }

				step :run_plan,
					agent: :executor,
					action: :execute_plan,
					inputs: { the_plan: :the_plan },
					outputs: { result: :final_result }
			end

			result = orch.execute_workflow(:plan_and_execute, { objective: 'build something' })

			expect(result[:status]).to eq(:complete)
			expect(result[:context][:the_plan]).to eq('Plan for: build something')
			expect(result[:context][:final_result]).to eq('Executed: Plan for: build something')

			# Verify events were emitted
			events = Blackbox::EventBus.recent_events(50)
			event_names = events.map(&:name)

			expect(event_names).to include('agent.created')
			expect(event_names).to include('agent.mode_changed')
			expect(event_names).to include('workspace.active')
			expect(event_names).to include('orchestrator.workflow_started')
			expect(event_names).to include('orchestrator.workflow_completed')

			# Graceful shutdown
			workspace.stop!
			expect(workspace.workspace_stopped?).to be true
			expect(planner.idle?).to be true
			expect(executor.idle?).to be true
		end
	end
end
