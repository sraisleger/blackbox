require 'spec_helper'

RSpec.describe Blackbox::Wired::BehaviorStackIntegration do
  before { Blackbox::Wired.activate!(boot: false) }
  after  { Blackbox::Wired.deactivate! }

  describe '.layer_types' do
    it 'returns a hash mapping layer type symbols to Wired classes' do
      types = described_class.layer_types
      expect(types[:interaction_context]).to eq(Wired::Layers::InteractionContextLayer)
      expect(types[:role_overlay]).to eq(Wired::Layers::RoleOverlayLayer)
      expect(types[:environmental]).to eq(Wired::Layers::EnvironmentalPressureLayer)
    end

    it 'is memoized' do
      first = described_class.layer_types
      second = described_class.layer_types
      expect(first.object_id).to eq(second.object_id)
    end
  end

  describe '.create_stack' do
    it 'creates a BehaviorStack with the given name' do
      stack = described_class.create_stack('test_stack')
      expect(stack).to be_a(Wired::Layers::BehaviorStack)
      expect(stack.name).to eq('test_stack')
      expect(stack).to be_empty
    end

    it 'defaults to "blackbox" name' do
      stack = described_class.create_stack
      expect(stack.name).to eq('blackbox')
    end
  end

  describe '.build_layer' do
    it 'builds a layer instance from a type symbol' do
      layer = described_class.build_layer(:interaction_context, agent: nil)
      expect(layer).to be_a(Wired::Layers::InteractionContextLayer)
    end

    it 'returns nil for unknown layer types' do
      expect(described_class.build_layer(:nonexistent)).to be nil
    end

    it 'passes options to the layer constructor' do
      layer = described_class.build_layer(:environmental, priority: 5)
      expect(layer.priority).to eq(5)
    end
  end

  describe '.build_stack' do
    it 'creates a stack with pre-loaded layers' do
      stack = described_class.build_stack('custom', [:environmental, :focus])
      expect(stack.size).to eq(2)
      expect(stack.layers[0]).to be_a(Wired::Layers::EnvironmentalPressureLayer)
      expect(stack.layers[1]).to be_a(Wired::Layers::FocusAmplifierLayer)
    end

    it 'accepts hash entries with options' do
      stack = described_class.build_stack('opts', [
        { type: :environmental, priority: 10 },
        { type: :creativity, enabled: false }
      ])
      expect(stack.size).to eq(2)
      expect(stack.layers[0].priority).to eq(10)
      expect(stack.layers[1]).not_to be_enabled
    end

    it 'skips unknown layer types' do
      stack = described_class.build_stack('skip', [:environmental, :nonexistent, :focus])
      expect(stack.size).to eq(2)
    end

    it 'creates an empty stack for no layers' do
      stack = described_class.build_stack('empty')
      expect(stack).to be_empty
    end
  end

  describe '.apply' do
    it 'applies the stack pipeline to a state hash' do
      stack = described_class.build_stack('apply_test', [:environmental])
      result = described_class.apply(stack, { foo: 1 })
      expect(result).to be_a(Hash)
    end

    it 'returns state unchanged for an empty stack' do
      stack = described_class.create_stack('empty')
      result = described_class.apply(stack, { key: 'value' })
      expect(result).to eq(key: 'value')
    end
  end

  describe '.route_agent!' do
    it 'routes an agent through their matched BehaviorStack' do
      agent = Wired::Agent.new(id: 'route_test', name: 'RouteTest')
      # Agent has no workspace or profile dimensions, so route should
      # set effective_state to profile_state without error
      described_class.route_agent!(agent)
      expect(agent.effective_state).not_to be nil
    end
  end

  describe 'layer enable/disable' do
    it 'layers can be disabled without removal' do
      layer = described_class.build_layer(:environmental, priority: 0)
      expect(layer).to be_enabled
      layer.disable!
      expect(layer).not_to be_enabled
      layer.enable!
      expect(layer).to be_enabled
    end
  end

  describe 'stack manipulation' do
    it 'supports adding and removing layers' do
      stack = described_class.create_stack('manip')
      layer = described_class.build_layer(:focus)
      stack.add_layer(layer)
      expect(stack.size).to eq(1)

      stack.remove_layer(Wired::Layers::FocusAmplifierLayer)
      expect(stack.size).to eq(0)
    end

    it 'supports use as alias for add_layer' do
      stack = described_class.create_stack('alias')
      stack.use(:environmental, priority: 3)
      expect(stack.size).to eq(1)
    end
  end
end
