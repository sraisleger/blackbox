require 'spec_helper'

RSpec.describe Blackbox::Tool::BaseTool do
	let(:test_tool) do
		Class.new(described_class) do
			name 'example_tool'
			description 'An example tool for testing'
			parameter :input, type: 'string', description: 'Input data', required: true
			parameter :format, type: 'string', description: 'Output format', required: false

			def self.execute(input:, format: 'text', workspace: nil)
				{ input: input, format: format }
			end
		end
	end

	describe 'DSL' do
		it 'sets tool name' do
			expect(test_tool.tool_name).to eq('example_tool')
		end

		it 'sets tool description' do
			expect(test_tool.tool_description).to eq('An example tool for testing')
		end

		it 'defines parameters' do
			expect(test_tool.tool_parameters.size).to eq(2)
			expect(test_tool.tool_parameters.first[:name]).to eq(:input)
		end
	end

	describe '.schema' do
		it 'generates JSON schema' do
			schema = test_tool.schema

			expect(schema[:name]).to eq('example_tool')
			expect(schema[:description]).to eq('An example tool for testing')
			expect(schema[:parameters][:type]).to eq('object')
			expect(schema[:parameters][:properties]).to have_key(:input)
			expect(schema[:parameters][:properties]).to have_key(:format)
		end

		it 'identifies required parameters' do
			schema = test_tool.schema

			expect(schema[:parameters][:required]).to include(:input)
			expect(schema[:parameters][:required]).not_to include(:format)
		end
	end

	describe '.execute' do
		it 'executes with keyword arguments' do
			result = test_tool.execute(input: 'test')

			expect(result[:input]).to eq('test')
			expect(result[:format]).to eq('text')
		end
	end

	describe '.allowed?' do
		it 'defaults to allowing all workspaces' do
			workspace = Blackbox::Workspace.new(root_path: Dir.tmpdir)
			expect(test_tool.allowed?(workspace)).to be true
		end
	end

	describe 'instance delegation' do
		it 'delegates execute to class' do
			instance = test_tool.new
			result = instance.execute(input: 'test')

			expect(result[:input]).to eq('test')
		end

		it 'delegates schema to class' do
			instance = test_tool.new
			schema = instance.schema

			expect(schema[:name]).to eq('example_tool')
		end
	end
end
