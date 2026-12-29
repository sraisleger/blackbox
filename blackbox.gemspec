

Gem::Specification.new do |spec|
	spec.name          = "blackbox"
	spec.version = '0.9.9'
	spec.authors       = ["Scott"]
	spec.email         = ["dev@blackbox.dev"]

	spec.summary       = "Event-sourced AI coding agent framework"
	spec.description   = "A distributed cognitive workspace where AI agents orchestrate software development workflows through event sourcing, composable middleware, and location-based routing."
	spec.homepage      = "https://github.com/blackbox-ruby/blackbox"
	spec.license       = "MIT"
	spec.required_ruby_version = ">= 3.0.0"

	spec.files = Dir[
		"lib/**/*", "app/**/*", "config/**/*", "db/**/*",
		"bin/*", "README.md", "LICENSE", "CHANGELOG.md"
	]
	spec.bindir        = "bin"
	spec.executables   = ["blackbox"]
	spec.require_paths = ["lib"]

	# Engine dependencies
	spec.add_dependency "rails", ">= 7.0"
	spec.add_dependency "activejob", ">= 7.0"
	spec.add_dependency "activerecord", ">= 7.0"
	spec.add_dependency "activesupport", ">= 7.0"
	spec.add_dependency "actionpack", ">= 7.0"
	spec.add_dependency "actionview", ">= 7.0"
	spec.add_dependency "actioncable", ">= 7.0"
	spec.add_dependency "phlex-rails"
	spec.add_dependency "sqlite3", "~> 2.0"
	spec.add_dependency "async", "~> 2.0"
	spec.add_dependency "dotenv"
	spec.add_dependency "zeitwerk"

	# LLM providers
	spec.add_dependency "ollama-ruby"
	spec.add_dependency "ruby_llm"
	spec.add_dependency "savvy_openrouter"
	# spec.add_dependency "llm_kit"
	spec.add_dependency "local_bus"

	# Development dependencies
	spec.add_development_dependency "rspec", "~> 3.12"
	spec.add_development_dependency "rake", "~> 13.0"
	spec.add_development_dependency "pry"
end
