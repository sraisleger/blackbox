require 'spec_helper'

# Minimal Chi-compatible mock agent
class MockChiAgent
  include Chi::Agent if defined?(Chi::Agent)

  attr_reader :last_flow, :last_context, :transitions, :completions, :errors

  def initialize
    @last_flow = nil
    @last_context = nil
    @transitions = []
    @completions = []
    @errors = []
  end

  def process_flow(flow_name, context)
    @last_flow = flow_name
    @last_context = context
    { status: :success, flow: flow_name, result: "processed" }
  end

  def analyze_flow(flow_name, context)
    { status: :success, analysis: { complexity: :low } }
  end

  def validate_flow(flow_name, context)
    { status: :success, valid: true, errors: [] }
  end

  def dynamic_flow(*steps, context:)
    { status: :success, steps_completed: steps.length }
  end

  def on_transition(flow_name, from_state, to_state, context)
    @transitions << { flow: flow_name, from: from_state, to: to_state }
  end

  def on_flow_complete(flow_name, context, result)
    @completions << { flow: flow_name, result: result }
  end

  def on_flow_error(flow_name, state, error, context)
    @errors << { flow: flow_name, error: error }
  end

  def enhance_context(context)
    context[:enhanced] = true
    context
  end

  def name
    "MockChiAgent"
  end
end

# Minimal Guise-compatible mock agent
class MockGuiseAgent
  attr_reader :role, :instructions, :mode, :goals, :knowledge_base,
              :capabilities, :last_prompt, :last_context,
              :reflection_count, :tasks_since_reflection

  def initialize
    @role = nil
    @instructions = []
    @mode = :standby
    @goals = []
    @knowledge_base = {}
    @capabilities = {
      analyze: { implementation: ->(p, c) { "analyzed" }, metadata: {} },
      plan: { implementation: ->(p, c) { "planned" }, metadata: {} }
    }
    @last_prompt = nil
    @last_context = nil
    @reflection_count = 0
    @tasks_since_reflection = 0
    @reflection_interval = 3
  end

  def process(prompt, context = {})
    @last_prompt = prompt
    @last_context = context
    @tasks_since_reflection += 1
    { status: :success, content: "Processed: #{prompt}" }
  end

  def activate!
    @mode = :active
    self
  end

  def active?
    @mode == :active
  end

  def standby!
    @mode = :standby
    self
  end

  def assign_role(role)
    @role = role
    self
  end

  def add_instruction(instruction, type: :general)
    @instructions << { content: instruction, type: type }
    self
  end

  def system_prompt
    "You are a Guise agent with role #{@role}."
  end

  def reflect(context = {})
    @reflection_count += 1
    @tasks_since_reflection = 0
    { tasks_analyzed: [], goals_status: [] }
  end

  def add_goal(goal, priority = :medium)
    @goals << { id: "goal_#{@goals.size}", description: goal, priority: priority, status: :active }
    { status: :success }
  end

  def list_capabilities
    @capabilities.keys
  end

  def name
    "MockGuiseAgent"
  end
end

RSpec.describe Blackbox::Actor::ChiActor do
  let(:agent) { MockChiAgent.new }
  let(:profile) { Blackbox::Actor::Profile.new(name: "ChiTest", role: :developer) }
  let(:workspace) { double("Workspace", box_name: "test_ws") }
  let(:session) { double("Session", id: "sess_123") }

  subject(:actor) do
    described_class.new(
      agent: agent,
      profile: profile,
      workspace: workspace,
      session: session,
      name: "ChiActor1"
    )
  end

  describe '#initialize' do
    it 'creates a ChiActor with the given name' do
      expect(actor.name).to eq("ChiActor1")
    end

    it 'generates an actor id' do
      expect(actor.id).to match(/^actor_/)
    end
  end

  describe '#chi_compatible?' do
    it 'returns true when agent responds to process_flow' do
      expect(actor.chi_compatible?).to be true
    end

    it 'returns false for non-Chi agents' do
      non_chi = described_class.new(
        agent: Object.new,
        profile: profile,
        workspace: workspace,
        session: session
      )
      expect(non_chi.chi_compatible?).to be false
    end
  end

  describe '#execute with flow task' do
    it 'routes through process_flow' do
      result = actor.execute(flow_name: "test_flow", context: { data: 1 })
      expect(result[:status]).to eq(:success)
      expect(agent.last_flow).to eq("test_flow")
    end

    it 'publishes actor.executing event' do
      events = []
      Blackbox::EventBus.subscribe('actor.executing') { |e| events << e }
      actor.execute(flow_name: "test_flow")
      expect(events).not_to be_empty
      expect(events.first.data[:flow_name]).to eq("test_flow")
    end

    it 'enhances context via agent' do
      actor.execute(flow_name: "test_flow")
      expect(agent.last_context[:enhanced]).to be true
    end

    it 'injects actor_id and workspace into context' do
      actor.execute(flow_name: "test_flow")
      expect(agent.last_context[:actor_id]).to eq(actor.id)
      expect(agent.last_context[:workspace]).to eq("test_ws")
    end
  end

  describe '#execute with non-flow task' do
    let(:simple_agent) { double("Agent", process: { status: :ok }, call: { status: :ok }) }
    let(:actor_simple) do
      described_class.new(
        agent: simple_agent,
        profile: profile,
        workspace: workspace,
        session: session
      )
    end

    it 'delegates to Base#execute for non-flow tasks' do
      result = actor_simple.execute({ type: :simple, content: "hello" })
      expect(result[:status]).to eq(:ok)
    end
  end

  describe '#analyze_flow' do
    it 'delegates to the agent' do
      result = actor.analyze_flow("my_flow")
      expect(result[:status]).to eq(:success)
      expect(result[:analysis][:complexity]).to eq(:low)
    end
  end

  describe '#validate_flow' do
    it 'delegates to the agent' do
      result = actor.validate_flow("my_flow")
      expect(result[:valid]).to be true
    end
  end

  describe '#dynamic_flow' do
    it 'executes dynamic flow steps' do
      result = actor.dynamic_flow([:step1, :step2], { custom: true })
      expect(result[:steps_completed]).to eq(2)
    end
  end

  describe '#register_with_orchestrator' do
    let(:orchestrator) { double("Orchestrator", register_agent: true) }

    it 'registers the agent with the orchestrator' do
      actor.register_with_orchestrator(orchestrator)
      expect(orchestrator).to have_received(:register_agent).with("ChiActor1", agent)
    end

    it 'stores the orchestrator' do
      actor.register_with_orchestrator(orchestrator)
      expect(actor.orchestrator).to eq(orchestrator)
    end
  end

  describe '#execute_workflow' do
    it 'returns error when no orchestrator configured' do
      result = actor.execute_workflow("my_workflow")
      expect(result[:status]).to eq(:error)
    end

    it 'delegates to orchestrator when configured' do
      orchestrator = double("Orchestrator", register_agent: true, execute_workflow: { status: :complete })
      actor.register_with_orchestrator(orchestrator)
      result = actor.execute_workflow("my_workflow", key: "val")
      expect(result[:status]).to eq(:complete)
    end
  end
end

RSpec.describe Blackbox::Actor::GuiseActor do
  let(:agent) { MockGuiseAgent.new }
  let(:profile) { Blackbox::Actor::Profile.new(name: "GuiseTest", role: :developer) }
  let(:workspace) { double("Workspace", box_name: "test_ws") }
  let(:session) { double("Session", id: "sess_456") }

  subject(:actor) do
    described_class.new(
      agent: agent,
      profile: profile,
      workspace: workspace,
      session: session,
      name: "GuiseActor1",
      role: :developer,
      instructions: ["Write clean code", "Test everything"]
    )
  end

  describe '#initialize' do
    it 'creates a GuiseActor with the given name' do
      expect(actor.name).to eq("GuiseActor1")
    end

    it 'assigns role to the underlying agent' do
      expect(actor.role).to eq(:developer)
      expect(agent.role).to eq(:developer)
    end

    it 'adds instructions to the underlying agent' do
      actor # force lazy subject evaluation
      expect(agent.instructions.map { |i| i[:content] }).to include("Write clean code", "Test everything")
    end
  end

  describe '#guise_compatible?' do
    it 'returns true when agent responds to process' do
      expect(actor.guise_compatible?).to be true
    end

    it 'returns false for non-Guise agents' do
      non_guise = described_class.new(
        agent: Object.new,
        profile: profile,
        workspace: workspace,
        session: session
      )
      expect(non_guise.guise_compatible?).to be false
    end
  end

  describe '#execute' do
    it 'processes a string task through the Guise agent' do
      result = actor.execute("Write a function")
      expect(result[:status]).to eq(:success)
      expect(result[:content]).to include("Write a function")
    end

    it 'extracts prompt from hash task' do
      result = actor.execute({ prompt: "Refactor code", type: :refactor })
      expect(agent.last_prompt).to eq("Refactor code")
    end

    it 'activates the agent before execution' do
      expect(agent).not_to be_active
      actor.execute("Do something")
      expect(agent).to be_active
    end

    it 'builds context with actor metadata' do
      actor.execute("Test task")
      expect(agent.last_context[:actor_id]).to eq(actor.id)
      expect(agent.last_context[:workspace]).to eq("test_ws")
      expect(agent.last_context[:role]).to eq(:developer)
    end

    it 'publishes actor.executing event with role' do
      events = []
      Blackbox::EventBus.subscribe('actor.executing') { |e| events << e }
      actor.execute("Test")
      expect(events).not_to be_empty
      expect(events.first.data[:role]).to eq(:developer)
    end
  end

  describe '#activate! and #standby!' do
    it 'activates the agent' do
      actor.activate!
      expect(actor).to be_active
      expect(agent).to be_active
    end

    it 'puts the agent in standby' do
      actor.activate!
      actor.standby!
      expect(actor).not_to be_active
      expect(agent).not_to be_active
    end
  end

  describe '#assign_role' do
    it 'assigns a new role to the agent' do
      actor.assign_role(:researcher)
      expect(actor.role).to eq(:researcher)
      expect(agent.role).to eq(:researcher)
    end
  end

  describe '#add_instructions' do
    it 'adds instructions to the agent' do
      actor.add_instructions(["New instruction"])
      expect(agent.instructions.map { |i| i[:content] }).to include("New instruction")
    end
  end

  describe '#reflect' do
    it 'triggers reflection on the agent' do
      result = actor.reflect
      expect(result[:tasks_analyzed]).to eq([])
      expect(agent.reflection_count).to eq(1)
    end

    it 'returns skipped for non-reflective agents' do
      non_reflective = described_class.new(
        agent: double("Agent", process: { status: :ok }),
        profile: profile,
        workspace: workspace,
        session: session
      )
      result = non_reflective.reflect
      expect(result[:status]).to eq(:skipped)
    end
  end

  describe '#goals' do
    it 'returns the agent goals' do
      expect(actor.goals).to eq([])
    end

    it 'returns goals after adding' do
      actor.add_goal("Build feature X")
      expect(actor.goals.size).to eq(1)
    end
  end

  describe '#add_goal' do
    it 'delegates to the agent' do
      result = actor.add_goal("Learn Ruby", :high)
      expect(result[:status]).to eq(:success)
      expect(actor.goals.first[:description]).to eq("Learn Ruby")
    end
  end

  describe '#capabilities' do
    it 'lists agent capabilities' do
      expect(actor.capabilities).to include(:analyze, :plan)
    end
  end

  describe '#knowledge_base' do
    it 'returns the agent knowledge base' do
      expect(actor.knowledge_base).to eq({})
    end
  end

  describe '#system_prompt' do
    it 'delegates to the Guise agent' do
      expect(actor.system_prompt).to include("Guise agent")
    end
  end

  describe '#actor_snapshot' do
    it 'includes Guise-specific fields' do
      snapshot = actor.actor_snapshot
      expect(snapshot[:role]).to eq(:developer)
      expect(snapshot[:mode]).to eq(:standby)
      expect(snapshot[:active]).to be false
      expect(snapshot[:goals]).to eq(0)
      expect(snapshot[:capabilities]).to eq(2)
    end
  end

  describe 'automatic reflection' do
    it 'triggers reflection after enough tasks' do
      actor.execute("task 1")
      actor.execute("task 2")
      expect(agent.reflection_count).to eq(0)
      actor.execute("task 3")
      expect(agent.reflection_count).to eq(1)
    end
  end
end
