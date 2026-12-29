require 'spec_helper'
require 'tmpdir'

RSpec.describe Blackbox::Tool::ReadFile do
	let(:temp_dir) { Dir.mktmpdir }
	let(:workspace) do
		Blackbox::Workspace.new(
			root_path: temp_dir,
			permissions: { read: ['**/*.txt', '**/*.rb'] }
		)
	end

	before(:each) do
		Blackbox::EventBus.clear_events!
		File.write(File.join(temp_dir, 'test.txt'), 'Hello World')
		File.write(File.join(temp_dir, 'code.rb'), 'puts "hi"')
	end

	after { FileUtils.rm_rf(temp_dir) }

	describe '.execute' do
		it 'reads a permitted file' do
			result = described_class.execute(path: 'test.txt', workspace: workspace)

			expect(result[:success]).to be true
			expect(result[:content]).to eq('Hello World')
			expect(result[:size]).to eq(11)
			expect(result[:lines]).to eq(1)
		end

		it 'reads a Ruby file' do
			result = described_class.execute(path: 'code.rb', workspace: workspace)

			expect(result[:content]).to eq('puts "hi"')
		end

		it 'raises PermissionError for denied file' do
			expect {
				described_class.execute(path: 'secret.json', workspace: workspace)
			}.to raise_error(Blackbox::PermissionError)
		end

		it 'raises PermissionError without workspace' do
			expect {
				described_class.execute(path: 'test.txt')
			}.to raise_error(Blackbox::PermissionError, /No workspace/)
		end

		it 'raises ToolError for nonexistent file' do
			expect {
				described_class.execute(path: 'missing.txt', workspace: workspace)
			}.to raise_error(Blackbox::Error)
		end

		it 'publishes file.read event' do
			events = []
			Blackbox::EventBus.subscribe('file.*') { |e| events << e }

			described_class.execute(path: 'test.txt', workspace: workspace)

			expect(events.first.name).to eq('file.read')
		end
	end

	describe '.allowed?' do
		it 'returns true when workspace has read permissions' do
			expect(described_class.allowed?(workspace)).to be true
		end

		it 'returns false when workspace has no read permissions' do
			empty_ws = Blackbox::Workspace.new(root_path: temp_dir, permissions: {})
			expect(described_class.allowed?(empty_ws)).to be false
		end
	end

	describe '.schema' do
		it 'has correct schema' do
			schema = described_class.schema

			expect(schema[:name]).to eq('read_file')
			expect(schema[:parameters][:properties]).to have_key(:path)
			expect(schema[:parameters][:required]).to include(:path)
		end
	end
end
