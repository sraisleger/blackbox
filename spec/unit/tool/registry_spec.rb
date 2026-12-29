require 'spec_helper'

RSpec.describe Blackbox::Tool::Registry do
	before(:each) do
		described_class.clear!
		Blackbox::EventBus.clear_events!
	end

	# Re-register tools that were cleared
	after(:each) do
		described_class.clear!
	end

	let(:test_tool_class) do
		Class.new(Blackbox::Tool::BaseTool) do
			name 'test_tool'
			description 'A test tool'
			parameter :input, type: 'string', description: 'Test input', required: true

			def self.execute(input:, workspace: nil)
				{ result: "processed: #{input}" }
			end
		end
	end

	let(:workspace) do
		Blackbox::Workspace.new(
			root_path: Dir.tmpdir,
			permissions: { read: ['**/*'] }
		)
	end

	describe '.register' do
		it 'registers a tool class' do
			described_class.register(test_tool_class)

			expect(described_class.list).to include('test_tool')
		end

		it 'rejects classes not inheriting from BaseTool' do
			expect {
				described_class.register(String)
			}.to raise_error(Blackbox::ToolError)
		end

		it 'publishes tool.registered event' do
			events = []
			Blackbox::EventBus.subscribe('tool.*') { |e| events << e }

			described_class.register(test_tool_class)

			expect(events.first.name).to eq('tool.registered')
		end
	end

	describe '.execute' do
		before { described_class.register(test_tool_class) }

		it 'executes a registered tool' do
			result = described_class.execute('test_tool', { input: 'hello' }, workspace: workspace)

			expect(result[:result]).to eq('processed: hello')
		end

		it 'raises error for unknown tool' do
			expect {
				described_class.execute('nonexistent', {}, workspace: workspace)
			}.to raise_error(Blackbox::ToolError, /not found/)
		end

		it 'publishes executing and executed events' do
			events = []
			Blackbox::EventBus.subscribe('tool.*') { |e| events << e }

			described_class.execute('test_tool', { input: 'test' }, workspace: workspace)

			event_names = events.map(&:name)
			expect(event_names).to include('tool.executing', 'tool.executed')
		end
	end

	describe '.get' do
		it 'returns a registered tool class' do
			described_class.register(test_tool_class)

			expect(described_class.get('test_tool')).to eq(test_tool_class)
		end

		it 'returns nil for unregistered tool' do
			expect(described_class.get('nonexistent')).to be_nil
		end
	end

	describe '.unregister' do
		it 'removes a registered tool' do
			described_class.register(test_tool_class)
			described_class.unregister('test_tool')

			expect(described_class.get('test_tool')).to be_nil
		end
	end

	describe '.resolve' do
		it 'returns tools allowed for the workspace' do
			described_class.register(test_tool_class)

			resolved = described_class.resolve(workspace)

			expect(resolved).to include(test_tool_class)
		end
	end

	describe '.schemas' do
		it 'returns schemas for all tools' do
			described_class.register(test_tool_class)

			schemas = described_class.schemas
			expect(schemas.first[:name]).to eq('test_tool')
			expect(schemas.first[:description]).to eq('A test tool')
			expect(schemas.first[:parameters][:properties]).to have_key(:input)
		end
	end

	describe '.list' do
		it 'returns registered tool names' do
			described_class.register(test_tool_class)

			expect(described_class.list).to eq(['test_tool'])
		end
	end

	describe '.clear!' do
		it 'removes all registered tools' do
			described_class.register(test_tool_class)
			described_class.clear!

			expect(described_class.list).to be_empty
		end
	end
end
