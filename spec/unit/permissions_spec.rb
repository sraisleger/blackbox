require 'spec_helper'

RSpec.describe Blackbox::Permissions do
	describe '#can_read?' do
		let(:permissions) do
			Blackbox::Permissions.new(
				read: ['**/*.rb', '*.md', 'config/**/*']
			)
		end

		it 'allows reading files matching patterns' do
			expect(permissions.can_read?('lib/blackbox.rb')).to be true
			expect(permissions.can_read?('lib/deep/nested/file.rb')).to be true
			expect(permissions.can_read?('README.md')).to be true
			expect(permissions.can_read?('config/settings.yml')).to be true
		end

		it 'denies reading files not matching patterns' do
			expect(permissions.can_read?('secret.txt')).to be false
			expect(permissions.can_read?('data.json')).to be false
		end
	end

	describe '#can_write?' do
		let(:permissions) do
			Blackbox::Permissions.new(
				write: ['tmp/**/*', 'output/*.txt']
			)
		end

		it 'allows writing files matching patterns' do
			expect(permissions.can_write?('tmp/test.rb')).to be true
			expect(permissions.can_write?('tmp/deep/file.txt')).to be true
			expect(permissions.can_write?('output/result.txt')).to be true
		end

		it 'denies writing files not matching patterns' do
			expect(permissions.can_write?('lib/code.rb')).to be false
			expect(permissions.can_write?('output/result.rb')).to be false
		end
	end

	describe '#can_execute?' do
		let(:permissions) do
			Blackbox::Permissions.new(
				execute: ['bundle*', 'rake*', 'ruby*']
			)
		end

		it 'allows executing matching commands' do
			expect(permissions.can_execute?('bundle install')).to be true
			expect(permissions.can_execute?('rake test')).to be true
			expect(permissions.can_execute?('ruby script.rb')).to be true
		end

		it 'denies executing non-matching commands' do
			expect(permissions.can_execute?('curl http://example.com')).to be false
			expect(permissions.can_execute?('npm install')).to be false
		end
	end

	describe 'deny patterns' do
		let(:permissions) do
			Blackbox::Permissions.new(
				read: ['**/*'],
				deny: ['secret/*', 'rm -rf*']
			)
		end

		it 'denies access to denied patterns even if allowed' do
			expect(permissions.can_read?('lib/code.rb')).to be true
			expect(permissions.can_read?('secret/data.txt')).to be false
		end

		it 'denies execution of dangerous commands' do
			expect(permissions.can_execute?('rm -rf /')).to be false
		end
	end

	describe '#to_h' do
		it 'serializes permissions to hash' do
			permissions = Blackbox::Permissions.new(
				read: ['*.rb'],
				write: ['tmp/*']
			)
			
			hash = permissions.to_h
			
			expect(hash).to have_key(:read)
			expect(hash).to have_key(:write)
			expect(hash).to have_key(:execute)
			expect(hash).to have_key(:deny)
		end
	end

	describe 'glob pattern conversion' do
		it 'converts ** to match any depth' do
			permissions = Blackbox::Permissions.new(read: ['**/*.rb'])
			
			expect(permissions.can_read?('file.rb')).to be true
			expect(permissions.can_read?('lib/file.rb')).to be true
			expect(permissions.can_read?('lib/deep/nested/file.rb')).to be true
		end

		it 'converts * to match single path segment' do
			permissions = Blackbox::Permissions.new(read: ['lib/*.rb'])
			
			expect(permissions.can_read?('lib/file.rb')).to be true
			expect(permissions.can_read?('lib/deep/file.rb')).to be false
		end

		it 'escapes dots in extensions' do
			permissions = Blackbox::Permissions.new(read: ['*.rb'])
			
			expect(permissions.can_read?('file.rb')).to be true
			expect(permissions.can_read?('file_rb')).to be false
		end
	end
end
