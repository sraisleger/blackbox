begin
	require 'simplecov'
	SimpleCov.start do
		add_filter '/spec/'
	end
rescue LoadError
	# SimpleCov not available, skip coverage
end

require_relative '../lib/blackbox'

RSpec.configure do |config|
	config.expect_with :rspec do |expectations|
		expectations.include_chain_clauses_in_custom_matcher_descriptions = true
	end

	config.mock_with :rspec do |mocks|
		mocks.verify_partial_doubles = true
	end

	config.shared_context_metadata_behavior = :apply_to_host_groups
	config.filter_run_when_matching :focus
	config.example_status_persistence_file_path = "spec/examples.txt"
	config.disable_monkey_patching!
	config.warnings = true

	if config.files_to_run.one?
		config.default_formatter = "doc"
	end

	config.profile_examples = 10
	config.order = :random
	Kernel.srand config.seed
end

# Standalone AR connection — Wired activation ensures its event tables, and the
# spec suite has no Rails app to supply a database.
require 'active_record'
require 'sqlite3'
ActiveRecord::Base.establish_connection(adapter: 'sqlite3', database: ':memory:')
