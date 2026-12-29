require "bundler/gem_tasks"
require "rspec/core/rake_task"

begin
  require_relative "config/application"
  Rails.application.load_tasks
rescue LoadError => e
  warn "[Rakefile] Rails tasks not available: #{e.message}" if ENV["DEBUG"]
end

RSpec::Core::RakeTask.new(:spec)

task default: :spec

desc "Run the Itsi server"
task :server do
	require_relative "lib/blackbox"
	load "Itsi.rb"
end

desc "Run Phase 0 demo"
task :demo_phase0 do
	ruby "demo/phase0_foundation.rb"
end

desc "Interactive console"
task :console do
	require "pry"
	require_relative "lib/blackbox"
	Pry.start
end
