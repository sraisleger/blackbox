# RubyLLM Configuration for Blackbox
# Date: 2026-02-13
# Adapted from Rails initializer for standalone Ruby usage

require 'ruby_llm'

RubyLLM.configure do |config|
	# OpenRouter API key — primary provider for multi-model access
	config.openrouter_api_key = ENV["OPENROUTER_API_KEY"] || ENV["OR_API_KEY"]

	# Direct provider keys (optional, fall back to OpenRouter)
	config.openai_api_key = ENV["OPENAI_API_KEY"] if ENV["OPENAI_API_KEY"]
	config.gemini_api_key = ENV["GEMINI_API_KEY"] if ENV["GEMINI_API_KEY"]
	config.anthropic_api_key = ENV["ANTHROPIC_API_KEY"] if ENV["ANTHROPIC_API_KEY"]

	# Default models — used by RubyLLM.chat / RubyLLM.embed
	# Same primary/backup as SavvyProvider for consistency
	config.default_model = ENV["BLACKBOX_DEFAULT_MODEL"] || "z-ai/glm-5.2"
	config.default_embedding_model = "text-embedding-3-small"

	# Local Ollama support — uncomment and adjust if running Ollama locally
	config.ollama_api_base = ENV["OLLAMA_API_BASE"] || "http://localhost:11434"

	# Connection settings
	config.request_timeout = 120
	config.max_retries = 3
	config.retry_interval = 0.1
	config.retry_backoff_factor = 2

	# Logging — quiet by default, verbose in debug mode
	if ENV['BLACKBOX_DEBUG']
		config.logger = Logger.new($stderr)
		config.log_level = :debug
	else
		config.logger = Logger.new($stderr)
		config.log_level = :error
	end
end

# Verify configuration on load
if ENV['OPENROUTER_API_KEY'] || ENV['OR_API_KEY'] || ENV['OPENAI_API_KEY'] || ENV['GEMINI_API_KEY']
	# Silently configured — only print in debug mode
	puts "✓ RubyLLM configured with API keys" if ENV['BLACKBOX_DEBUG']
else
	warn "⚠️  WARNING: No API keys configured for RubyLLM!"
	warn "   Set OPENROUTER_API_KEY, OPENAI_API_KEY, or GEMINI_API_KEY in .env"
end

