require 'spec_helper'
require 'tempfile'
require 'tmpdir'

RSpec.describe Blackbox::Workspace do
	let(:temp_dir) { Dir.mktmpdir }
	
	after do
		FileUtils.rm_rf(temp_dir) if File.exist?(temp_dir)
	end

	describe '#initialize' do
		it 'creates a workspace with permissions' do
			workspace = Blackbox::Workspace.new(
				root_path: temp_dir,
				permissions: { read: ['*.rb'], write: ['tmp/*'] }
			)
			
			expect(workspace.root_path).to eq(temp_dir)
			expect(workspace.permissions).to be_a(Blackbox::Permissions)
		end

		it 'generates a box name if not provided' do
			workspace = Blackbox::Workspace.new(root_path: temp_dir)
			expect(workspace.box_name).to match(/workspace_[a-f0-9]+/)
		end
	end

	describe '#can_read?' do
		let(:workspace) do
			Blackbox::Workspace.new(
				root_path: temp_dir,
				permissions: { read: ['**/*.rb', '*.md'] }
			)
		end

		it 'allows reading matching files' do
			expect(workspace.can_read?('lib/blackbox.rb')).to be true
			expect(workspace.can_read?('README.md')).to be true
		end

		it 'denies reading non-matching files' do
			expect(workspace.can_read?('secret.txt')).to be false
		end
	end

	describe '#can_write?' do
		let(:workspace) do
			Blackbox::Workspace.new(
				root_path: temp_dir,
				permissions: { write: ['tmp/**/*'] }
			)
		end

		it 'allows writing to permitted paths' do
			expect(workspace.can_write?('tmp/test.txt')).to be true
			expect(workspace.can_write?('tmp/sub/file.rb')).to be true
		end

		it 'denies writing to non-permitted paths' do
			expect(workspace.can_write?('lib/code.rb')).to be false
		end
	end

	describe '#can_execute?' do
		let(:workspace) do
			Blackbox::Workspace.new(
				root_path: temp_dir,
				permissions: { 
					execute: ['bundle*', 'rake*'],
					deny: ['rm -rf*']
				}
			)
		end

		it 'allows permitted commands' do
			expect(workspace.can_execute?('bundle install')).to be true
			expect(workspace.can_execute?('rake test')).to be true
		end

		it 'denies non-permitted commands' do
			expect(workspace.can_execute?('curl http://evil.com')).to be false
		end

		it 'denies explicitly denied commands' do
			expect(workspace.can_execute?('rm -rf /')).to be false
		end
	end

	describe '#read_file' do
		let(:workspace) do
			Blackbox::Workspace.new(
				root_path: temp_dir,
				permissions: { read: ['**/*.txt'] }
			)
		end

		it 'reads a permitted file' do
			file_path = File.join(temp_dir, 'test.txt')
			File.write(file_path, 'Hello, World!')
			
			content = workspace.read_file('test.txt')
			expect(content).to eq('Hello, World!')
		end

		it 'raises error for non-permitted file' do
			expect {
				workspace.read_file('secret.rb')
			}.to raise_error(Blackbox::PermissionError)
		end

		it 'raises error for non-existent file' do
			expect {
				workspace.read_file('missing.txt')
			}.to raise_error(Blackbox::Error)
		end
	end

	describe '#write_file' do
		let(:workspace) do
			Blackbox::Workspace.new(
				root_path: temp_dir,
				permissions: { write: ['output/**/*'] }
			)
		end

		it 'writes to a permitted path' do
			workspace.write_file('output/result.txt', 'Test content')
			
			file_path = File.join(temp_dir, 'output/result.txt')
			expect(File.exist?(file_path)).to be true
			expect(File.read(file_path)).to eq('Test content')
		end

		it 'creates directories as needed' do
			workspace.write_file('output/deep/nested/file.txt', 'Content')
			
			file_path = File.join(temp_dir, 'output/deep/nested/file.txt')
			expect(File.exist?(file_path)).to be true
		end

		it 'raises error for non-permitted path' do
			expect {
				workspace.write_file('lib/code.rb', 'bad')
			}.to raise_error(Blackbox::PermissionError)
		end
	end

	describe '#snapshot' do
		it 'returns workspace state' do
			workspace = Blackbox::Workspace.new(
				root_path: temp_dir,
				permissions: { read: ['*.rb'] },
				box_name: 'test-box'
			)
			
			snapshot = workspace.snapshot
			
			expect(snapshot[:root_path]).to eq(temp_dir)
			expect(snapshot[:box_name]).to eq('test-box')
			expect(snapshot[:permissions]).to be_a(Hash)
			expect(snapshot[:stats]).to be_a(Hash)
		end
	end
end
