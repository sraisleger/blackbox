require 'spec_helper'
require 'tmpdir'

RSpec.describe Blackbox::Actor do
  before(:each) do
    Blackbox::EventBus.clear_events!
    Blackbox::Actor::Profile.clear_registry!
  end

  let(:workspace) do
    Blackbox::Workspace.new(
      root_path: Dir.mktmpdir,
      box_name: 'actor_test_ws',
      permissions: { read: ['**/*'], write: ['output/**/*'], execute: ['bundle*'] }
    )
  end

  let(:session) do
    Blackbox::Session::Session.new(
      id: 'test-session-1',
      workspace: workspace,
      metadata: { actor_test: true }
    )
  end

  let(:profile) do
    Blackbox::Actor::Profile.new(
      name: 'TestActor',
      role: :developer,
      description: 'A test actor',
      allowed_tools: [:read_file, :search_files],
      denied_tools: [:delete_file],
      instructions: ['Write clean code', 'Test everything'],
      model: 'anthropic/claude-haiku-4.5',
      metadata: { team: 'platform' }
    )
  end

  let(:simple_agent) do
    agent = Object.new
    def agent.process(task)
      { status: :success, content: "Processed: #{task}" }
    end
    agent
  end

  let(:actor) do
    Blackbox::Actor::Base.new(
      agent: simple_agent,
      profile: profile,
      workspace: workspace,
      session: session
    )
  end

  describe Blackbox::Actor::Profile do
    describe 'initialization' do
      it 'creates a profile with name and role' do
        expect(profile.name).to eq('TestActor')
        expect(profile.role).to eq(:developer)
        expect(profile.description).to eq('A test actor')
      end

      it 'generates a unique id' do
        other = Blackbox::Actor::Profile.new(name: 'Other')
        expect(profile.id).not_to eq(other.id)
        expect(profile.id).to start_with('profile_')
      end

      it 'stores instructions as array' do
        expect(profile.instructions).to eq(['Write clean code', 'Test everything'])
      end

      it 'stores metadata' do
        expect(profile.metadata[:team]).to eq('platform')
      end

      it 'defaults allowed_tools to :all' do
        p = Blackbox::Actor::Profile.new(name: 'Default')
        expect(p.allowed_tools).to eq(:all)
      end

      it 'defaults denied_tools to empty array' do
        p = Blackbox::Actor::Profile.new(name: 'Default')
        expect(p.denied_tools).to eq([])
      end
    end

    describe '#allow_tool?' do
      it 'allows tools in the allowed list' do
        expect(profile.allow_tool?(:read_file)).to be true
        expect(profile.allow_tool?(:search_files)).to be true
      end

      it 'denies tools not in the allowed list' do
        expect(profile.allow_tool?(:write_file)).to be false
      end

      it 'denies tools in the denied list even if :all' do
        p = Blackbox::Actor::Profile.new(name: 'Wide', allowed_tools: :all, denied_tools: [:delete_file])
        expect(p.allow_tool?(:read_file)).to be true
        expect(p.allow_tool?(:delete_file)).to be false
      end

      it 'allows all tools when :all and no deny list' do
        p = Blackbox::Actor::Profile.new(name: 'Wide', allowed_tools: :all)
        expect(p.allow_tool?(:anything)).to be true
      end
    end

    describe 'DSL methods' do
      it 'add_instruction appends' do
        profile.add_instruction('Be careful')
        expect(profile.instructions).to include('Be careful')
        expect(profile.instructions.size).to eq(3)
      end

      it 'add_trait appends' do
        profile.add_trait(:cautious)
        expect(profile.traits).to include(:cautious)
      end

      it 'add_trait does not duplicate' do
        profile.add_trait(:cautious)
        profile.add_trait(:cautious)
        expect(profile.traits.count(:cautious)).to eq(1)
      end

      it 'allow_tool adds to list' do
        profile.allow_tool(:write_file)
        expect(profile.allow_tool?(:write_file)).to be true
      end

      it 'deny_tool adds to deny list' do
        profile.deny_tool(:exec_cmd)
        expect(profile.denied_tool?(:exec_cmd)).to be true
        expect(profile.allow_tool?(:exec_cmd)).to be false
      end
    end

    describe '#system_prompt_fragments' do
      it 'builds a prompt from name, role, and instructions' do
        prompt = profile.system_prompt_fragments
        expect(prompt).to include('TestActor')
        expect(prompt).to include('developer')
        expect(prompt).to include('Write clean code')
        expect(prompt).to include('Test everything')
      end

      it 'works without role' do
        p = Blackbox::Actor::Profile.new(name: 'Solo', instructions: ['Do things'])
        prompt = p.system_prompt_fragments
        expect(prompt).to include('Solo')
        expect(prompt).to include('Do things')
        expect(prompt).not_to include('role of')
      end
    end

    describe '#to_h' do
      it 'serializes profile to hash' do
        hash = profile.to_h
        expect(hash[:name]).to eq('TestActor')
        expect(hash[:role]).to eq(:developer)
        expect(hash[:allowed_tools]).to include(:read_file, :search_files)
        expect(hash[:denied_tools]).to include(:delete_file)
        expect(hash[:model]).to eq('anthropic/claude-haiku-4.5')
      end
    end

    describe '#matches?' do
      it 'returns true when traits empty' do
        expect(profile.matches?(simple_agent)).to be true
      end

      it 'returns true when agent has matching traits' do
        p = Blackbox::Actor::Profile.new(name: 'P', traits: [:cautious])
        agent_with_traits = double(traits: [:cautious, :fast])
        expect(p.matches?(agent_with_traits)).to be true
      end

      it 'returns false when agent lacks required traits' do
        p = Blackbox::Actor::Profile.new(name: 'P', traits: [:cautious])
        agent_without = double(traits: [:fast])
        expect(p.matches?(agent_without)).to be false
      end
    end

    describe 'registry' do
      it 'registers and looks up profiles by name' do
        Blackbox::Actor::Profile.register(:researcher, profile)
        expect(Blackbox::Actor::Profile.lookup(:researcher)).to eq(profile)
      end

      it 'returns nil for unregistered names' do
        expect(Blackbox::Actor::Profile.lookup(:nonexistent)).to be_nil
      end

      it 'define creates and registers in one call' do
        Blackbox::Actor::Profile.define(:writer, role: :docs, instructions: ['Write docs']) do |p|
          p.add_trait(:verbose)
        end
        looked_up = Blackbox::Actor::Profile.lookup(:writer)
        expect(looked_up).not_to be_nil
        expect(looked_up.role).to eq(:docs)
        expect(looked_up.traits).to include(:verbose)
      end

      it 'all returns all registered profiles' do
        Blackbox::Actor::Profile.register(:a, profile)
        Blackbox::Actor::Profile.register(:b, Blackbox::Actor::Profile.new(name: 'B'))
        expect(Blackbox::Actor::Profile.all.size).to eq(2)
      end
    end
  end

  describe Blackbox::Actor::Base do
    describe 'initialization' do
      it 'creates an actor with agent, profile, workspace, session' do
        expect(actor.agent).to eq(simple_agent)
        expect(actor.profile).to eq(profile)
        expect(actor.workspace).to eq(workspace)
        expect(actor.session).to eq(session)
      end

      it 'generates a unique id' do
        other = Blackbox::Actor::Base.new(
          agent: simple_agent, profile: profile, workspace: workspace, session: session
        )
        expect(actor.id).not_to eq(other.id)
        expect(actor.id).to start_with('actor_')
      end

      it 'derives name from profile' do
        expect(actor.name).to eq('TestActor')
      end

      it 'derives name from agent if profile has no name' do
        named_agent = double(name: 'AgentX', process: {})
        p = Blackbox::Actor::Profile.new(name: nil)
        a = Blackbox::Actor::Base.new(agent: named_agent, profile: p, workspace: workspace, session: session)
        expect(a.name).to eq('AgentX')
      end

      it 'publishes actor.created event' do
        events = []
        Blackbox::EventBus.subscribe('actor.*') { |e| events << e }
        Blackbox::Actor::Base.new(
          agent: simple_agent, profile: profile, workspace: workspace, session: session
        )
        created = events.find { |e| e.name == 'actor.created' }
        expect(created).not_to be_nil
        expect(created.data[:name]).to eq('TestActor')
      end
    end

    describe '#execute' do
      it 'executes a task through the agent' do
        result = actor.execute('do something')
        expect(result[:status]).to eq(:success)
        expect(result[:content]).to include('Processed')
      end

      it 'publishes actor.executing and actor.executed events' do
        events = []
        Blackbox::EventBus.subscribe('actor.*') { |e| events << e }

        actor.execute('test task')

        names = events.map(&:name)
        expect(names).to include('actor.executing')
        expect(names).to include('actor.executed')
      end

      it 'publishes actor.error on failure' do
        failing_agent = Object.new
        def failing_agent.process(task)
          raise 'boom'
        end
        failing_actor = Blackbox::Actor::Base.new(
          agent: failing_agent, profile: profile, workspace: workspace, session: session
        )

        events = []
        Blackbox::EventBus.subscribe('actor.error') { |e| events << e }

        expect { failing_actor.execute('task') }.to raise_error(RuntimeError, 'boom')
        expect(events.size).to eq(1)
        expect(events.first.data[:error]).to eq('boom')
      end

      it 'raises error without workspace' do
        bare_actor = Blackbox::Actor::Base.new(
          agent: simple_agent, profile: profile, session: session
        )
        expect { bare_actor.execute('task') }.to raise_error(Blackbox::Actor::Error, /workspace/)
      end

      it 'raises error without session' do
        bare_actor = Blackbox::Actor::Base.new(
          agent: simple_agent, profile: profile, workspace: workspace
        )
        expect { bare_actor.execute('task') }.to raise_error(Blackbox::Actor::Error, /session/)
      end
    end

    describe '#translate_in' do
      it 'passes task through by default' do
        expect(actor.translate_in('raw task')).to eq('raw task')
      end

      it 'can be overridden in subclasses' do
        subclass = Class.new(Blackbox::Actor::Base) do
          def translate_in(task)
            { prompt: task.to_s.upcase, context: {} }
          end
        end
        custom_actor = subclass.new(
          agent: simple_agent, profile: profile, workspace: workspace, session: session
        )
        result = custom_actor.execute('hello')
        expect(result[:content]).to include('HELLO')
      end
    end

    describe '#translate_out' do
      it 'passes Hash results through' do
        expect(actor.translate_out({ status: :ok, content: 'hi' })).to eq({ status: :ok, content: 'hi' })
      end

      it 'wraps String results' do
        result = actor.translate_out('plain string')
        expect(result[:status]).to eq(:success)
        expect(result[:content]).to eq('plain string')
      end

      it 'wraps other results with to_s' do
        result = actor.translate_out(42)
        expect(result[:status]).to eq(:success)
        expect(result[:content]).to eq('42')
        expect(result[:raw]).to eq(42)
      end
    end

    describe '#system_prompt' do
      it 'delegates to profile' do
        expect(actor.system_prompt).to eq(profile.system_prompt_fragments)
      end
    end

    describe '#allowed_tools' do
      it 'returns tools filtered by profile' do
        # Tool::Registry may be empty, just verify it doesn't crash
        expect(actor.allowed_tools).to be_an(Array)
      end
    end

    describe 'permission checks' do
      it 'denies execution of denied tools' do
        task = { tool: :delete_file }
        expect { actor.execute(task) }.to raise_error(Blackbox::Actor::PermissionDenied, /delete_file/)
      end

      it 'allows execution of permitted tools' do
        task = { tool: :read_file }
        result = actor.execute(task)
        expect(result[:status]).to eq(:success)
      end
    end

    describe '#to_h' do
      it 'serializes actor to hash' do
        hash = actor.to_h
        expect(hash[:id]).to eq(actor.id)
        expect(hash[:name]).to eq('TestActor')
        expect(hash[:agent_class]).to eq(simple_agent.class.name)
        expect(hash[:workspace]).to eq('actor_test_ws')
        expect(hash[:profile]).to include(:name, :role)
      end
    end

    describe '#inspect' do
      it 'produces a readable inspect string' do
        expect(actor.inspect).to include('Actor')
        expect(actor.inspect).to include(actor.id)
        expect(actor.inspect).to include('TestActor')
      end
    end

    describe 'with a callable agent (no process method)' do
      let(:callable_agent) do
        ->(task) { { status: :success, content: "Called with: #{task}" } }
      end

      it 'calls the agent via .call' do
        callable_actor = Blackbox::Actor::Base.new(
          agent: callable_agent, profile: profile, workspace: workspace, session: session
        )
        result = callable_actor.execute('test')
        expect(result[:content]).to include('Called with')
      end
    end
  end

  describe Blackbox::Actor::Registry do
    let(:registry) { Blackbox::Actor::Registry.new }
    let(:profile2) do
      Blackbox::Actor::Profile.new(name: 'Other', role: :reviewer)
    end
    let(:actor2) do
      Blackbox::Actor::Base.new(
        agent: simple_agent, profile: profile2, workspace: workspace, session: session
      )
    end

    describe '#register / #find' do
      it 'registers and finds actors by id' do
        registry.register(actor)
        expect(registry.find(actor.id)).to eq(actor)
      end

      it 'prevents duplicate registration' do
        registry.register(actor)
        expect { registry.register(actor) }.to raise_error(Blackbox::Actor::Error)
      end

      it 'finds by name' do
        registry.register(actor)
        expect(registry.find_by_name('TestActor')).to eq(actor)
      end

      it 'finds by role' do
        registry.register(actor)
        registry.register(actor2)
        devs = registry.find_by_role(:developer)
        reviewers = registry.find_by_role(:reviewer)
        expect(devs.size).to eq(1)
        expect(devs.first).to eq(actor)
        expect(reviewers.size).to eq(1)
        expect(reviewers.first).to eq(actor2)
      end
    end

    describe '#unregister' do
      it 'removes an actor' do
        registry.register(actor)
        registry.unregister(actor.id)
        expect(registry.find(actor.id)).to be_nil
        expect(registry.count).to eq(0)
      end

      it 'returns nil for unknown id' do
        expect(registry.unregister('nonexistent')).to be_nil
      end
    end

    describe '#all / #count' do
      it 'returns all actors' do
        registry.register(actor)
        registry.register(actor2)
        expect(registry.all.size).to eq(2)
        expect(registry.count).to eq(2)
      end
    end

    describe '#registered?' do
      it 'returns true for registered actors' do
        registry.register(actor)
        expect(registry.registered?(actor.id)).to be true
      end

      it 'returns false for unregistered' do
        expect(registry.registered?('nope')).to be false
      end
    end

    describe '#clear!' do
      it 'removes all actors' do
        registry.register(actor)
        registry.register(actor2)
        registry.clear!
        expect(registry.count).to eq(0)
      end
    end

    describe '#to_h' do
      it 'serializes registry state' do
        registry.register(actor)
        registry.register(actor2)
        hash = registry.to_h
        expect(hash[:count]).to eq(2)
        expect(hash[:roles]).to include(developer: 1, reviewer: 1)
        expect(hash[:actors]).to be_an(Array)
      end
    end

    it 'publishes actor.registered event on register' do
      events = []
      Blackbox::EventBus.subscribe('actor.registered') { |e| events << e }
      registry.register(actor)
      expect(events.size).to eq(1)
      expect(events.first.data[:actor_id]).to eq(actor.id)
    end
  end

  describe 'integration: workspace + session + actor + events' do
    it 'creates a full actor pipeline and verifies events' do
      events = []
      Blackbox::EventBus.subscribe('actor.*') { |e| events << e }

      # Create workspace and boot it
      workspace.boot!

      # Create session
      sess = Blackbox::Session::Session.create(workspace: workspace, metadata: { test: true })

      # Create profile
      prof = Blackbox::Actor::Profile.new(
        name: 'Worker',
        role: :developer,
        allowed_tools: :all,
        instructions: ['Do the work']
      )

      # Create agent and actor
      test_agent = Object.new
      def test_agent.process(task)
        { status: :success, content: "Done: #{task}" }
      end

      the_actor = Blackbox::Actor::Base.new(
        agent: test_agent,
        profile: prof,
        workspace: workspace,
        session: sess
      )

      # Execute a task
      result = the_actor.execute('build feature X')
      expect(result[:status]).to eq(:success)
      expect(result[:content]).to include('build feature X')

      # Verify events
      event_names = events.map(&:name)
      expect(event_names).to include('actor.created')
      expect(event_names).to include('actor.executing')
      expect(event_names).to include('actor.executed')
    end
  end
end
