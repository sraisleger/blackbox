require 'spec_helper'

RSpec.describe Blackbox::Actor::Profile, '#wired dimensions' do
  after { Blackbox::Wired.deactivate! }

  describe 'without Wired active' do
    it 'add_wired_dimension is a no-op' do
      profile = described_class.new(name: 'TestAgent')
      profile.add_wired_dimension(:loc, double('DimensionClass'))
      expect(profile.wired_dimensions?).to be false
    end

    it 'wired_dimension returns nil' do
      profile = described_class.new(name: 'TestAgent')
      expect(profile.wired_dimension(:loc)).to be nil
    end

    it 'wired_state returns empty hash' do
      profile = described_class.new(name: 'TestAgent')
      expect(profile.wired_state).to eq({})
    end

    it 'system_prompt_fragments works normally' do
      profile = described_class.new(name: 'Coder', role: 'developer')
      expect(profile.system_prompt_fragments).to include('You are Coder')
      expect(profile.system_prompt_fragments).not_to include('loc')
    end
  end

  describe 'with Wired active' do
    before { Blackbox::Wired.activate!(boot: false) }

    it 'add_wired_dimension stores a dimension' do
      profile = described_class.new(name: 'Agent1')
      dim = double('Dimension', state: { x: 1, y: 2 })
      dim_class = double('DimensionClass', new: dim)

      profile.add_wired_dimension(:loc, dim_class, x: 1, y: 2)

      expect(profile.wired_dimensions?).to be true
      expect(profile.wired_dimension(:loc)).to eq(dim)
    end

    it 'wired_dimension_names returns all dimension names' do
      profile = described_class.new(name: 'Agent2')
      dim1 = double('Dim1')
      dim2 = double('Dim2')
      profile.add_wired_dimension(:loc, double('Class1', new: dim1))
      profile.add_wired_dimension(:pref, double('Class2', new: dim2))

      expect(profile.wired_dimension_names).to contain_exactly(:loc, :pref)
    end

    it 'wired_state aggregates state from all dimensions' do
      profile = described_class.new(name: 'Agent3')
      profile.add_wired_dimension(:loc, double('Class', new: double('Dim', state: { region: 'lab' })))
      profile.add_wired_dimension(:pref, double('Class', new: double('Dim', state: { style: 'concise' })))

      state = profile.wired_state
      expect(state[:loc]).to eq(region: 'lab')
      expect(state[:pref]).to eq(style: 'concise')
    end

    it 'system_prompt_fragments includes wired context when dimensions present' do
      profile = described_class.new(name: 'Agent4', role: 'analyst')
      profile.add_wired_dimension(:loc, double('Class', new: double('Dim', state: { region: 'lab' })))

      prompt = profile.system_prompt_fragments
      expect(prompt).to include('You are Agent4')
      expect(prompt).to include('loc')
    end

    it 'system_prompt_fragments uses to_prompt when available' do
      profile = described_class.new(name: 'Agent5')
      profile.add_wired_dimension(:identity, double('Class', new: double('Dim', state: {}, to_prompt: 'Identity: Researcher')))

      prompt = profile.system_prompt_fragments
      expect(prompt).to include('Identity: Researcher')
    end

    it 'system_prompt_fragments falls back to state inspection when no to_prompt' do
      profile = described_class.new(name: 'Agent6')
      profile.add_wired_dimension(:pref, double('Class', new: double('Dim', state: { verbosity: 'high' })))

      prompt = profile.system_prompt_fragments
      expect(prompt).to include('pref')
      expect(prompt).to include('verbosity')
    end

    it 'add_wired_dimension returns self for chaining' do
      profile = described_class.new(name: 'Agent7')
      dim_class = double('Class', new: double('Dim'))
      expect(profile.add_wired_dimension(:test, dim_class)).to be(profile)
    end
  end
end
