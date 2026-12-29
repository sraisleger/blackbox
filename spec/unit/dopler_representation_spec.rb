require 'spec_helper'

RSpec.describe Blackbox::Wired::RepresentationIntegration do
  before { Blackbox::Wired.activate!(boot: false) }
  after  { Blackbox::Wired.deactivate! }

  let(:agent) { Wired::Agent.new(id: 'rep_agent', name: 'RepAgent') }

  describe '.representation_types' do
    it 'returns a hash mapping type symbols to classes' do
      types = described_class.representation_types
      expect(types[:narrative]).to eq(Wired::Representations::Narrative)
      expect(types[:research]).to eq(Wired::Representations::Research)
      expect(types[:system_resource]).to eq(Wired::Representations::SystemResource)
    end

    it 'is memoized' do
      expect(described_class.representation_types.object_id).to eq(described_class.representation_types.object_id)
    end
  end

  describe '.represent' do
    it 'creates a Narrative representation' do
      rep = described_class.represent(agent, :narrative)
      expect(rep).to be_a(Wired::Representations::Narrative)
    end

    it 'creates a Research representation' do
      rep = described_class.represent(agent, :research)
      expect(rep).to be_a(Wired::Representations::Research)
    end

    it 'creates a SystemResource representation' do
      rep = described_class.represent(agent, :system_resource)
      expect(rep).to be_a(Wired::Representations::SystemResource)
    end

    it 'returns nil for unknown types' do
      expect(described_class.represent(agent, :nonexistent)).to be nil
    end

    it 'passes context to the representation' do
      rep = described_class.represent(agent, :narrative, character_name: 'Hero')
      expect(rep.context[:character_name]).to eq('Hero')
    end
  end

  describe '.create_context_stack' do
    it 'creates an empty ContextStack' do
      stack = described_class.create_context_stack
      expect(stack).to be_a(Wired::Representations::ContextStack)
      expect(stack).to be_empty
    end

    it 'supports push and pop' do
      stack = described_class.create_context_stack
      stack.push({ focus: 0.8 })
      expect(stack.depth).to eq(1)
      stack.pop
      expect(stack).to be_empty
    end

    it 'merges layers' do
      stack = described_class.create_context_stack
      stack.push({ focus: 0.5 })
      stack.push({ energy: 0.9 })
      merged = stack.merged
      expect(merged[:focus]).to eq(0.5)
      expect(merged[:energy]).to eq(0.9)
    end
  end
end

RSpec.describe Blackbox::Wired::DimensionIntegration do
  before { Blackbox::Wired.activate!(boot: false) }
  after  { Blackbox::Wired.deactivate! }

  let(:agent) { Wired::Agent.new(id: 'dim_agent', name: 'DimAgent') }

  describe '.dimension_types' do
    it 'returns a hash mapping type symbols to classes' do
      types = described_class.dimension_types
      expect(types[:loc]).to eq(Wired::Dimensions::LocDimension)
      expect(types[:pref]).to eq(Wired::Dimensions::PrefDimension)
      expect(types[:identity]).to eq(Wired::Dimensions::IdentityDimension)
    end

    it 'is memoized' do
      expect(described_class.dimension_types.object_id).to eq(described_class.dimension_types.object_id)
    end
  end

  describe '.create_dimension' do
    it 'creates a LocDimension' do
      dim = described_class.create_dimension(:loc, region: 'lab')
      expect(dim).to be_a(Wired::Dimensions::LocDimension)
    end

    it 'creates a PrefDimension' do
      dim = described_class.create_dimension(:pref)
      expect(dim).to be_a(Wired::Dimensions::PrefDimension)
    end

    it 'returns nil for unknown types' do
      expect(described_class.create_dimension(:nonexistent)).to be nil
    end
  end

  describe '.agent_profile' do
    it 'returns the agent profile' do
      profile = described_class.agent_profile(agent)
      expect(profile).to be_a(Wired::Profile)
    end

    it 'returns nil for non-agent objects' do
      expect(described_class.agent_profile(Object.new)).to be nil
    end
  end

  describe '.agent_dimension' do
    it 'returns a specific dimension from the agent profile' do
      agent.profile.add_dimension(:loc, Wired::Dimensions::LocDimension)
      dim = described_class.agent_dimension(agent, :loc)
      expect(dim).to respond_to(:current_state)
    end

    it 'returns nil for missing dimensions' do
      expect(described_class.agent_dimension(agent, :nonexistent)).to be nil
    end
  end

  describe '.agent_dimension_names' do
    it 'returns dimension names from the agent profile' do
      agent.profile.add_dimension(:loc, Wired::Dimensions::LocDimension)
      agent.profile.add_dimension(:pref, Wired::Dimensions::PrefDimension)
      names = described_class.agent_dimension_names(agent)
      expect(names).to include(:loc, :pref)
    end

    it 'returns empty array for non-agent objects' do
      expect(described_class.agent_dimension_names(Object.new)).to eq([])
    end
  end
end

RSpec.describe Blackbox::Wired::I18nIntegration do
  before { Blackbox::Wired.activate!(boot: false) }
  after  { Blackbox::Wired.deactivate! }

  describe '.create_prompt_builder' do
    it 'creates an AgentPromptBuilder' do
      builder = described_class.create_prompt_builder
      expect(builder).to be_a(Wired::I18n::AgentPromptBuilder)
    end
  end

  describe '.create_file_mapper' do
    it 'creates a FileSystemMapper with root path' do
      mapper = described_class.create_file_mapper('/tmp')
      expect(mapper).to be_a(Wired::I18n::FileSystemMapper)
    end

    it 'maps file paths to namespaces' do
      mapper = described_class.create_file_mapper('/tmp')
      ns = mapper.path_to_namespace('/tmp/app/models/user.rb')
      expect(ns).to include('project')
      expect(ns).to include('user')
    end
  end

  describe '.build_prompt_for_file' do
    it 'builds a prompt string for an agent at a file location' do
      agent = Wired::Agent.new(id: 'i18n_agent', name: 'I18nAgent')
      prompt = described_class.build_prompt_for_file(agent: agent, file_path: '/tmp/app/models/user.rb')
      expect(prompt).to be_a(String)
      expect(prompt).not_to be_empty
    end
  end
end
