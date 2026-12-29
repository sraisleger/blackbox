require 'async'
require 'fiber'
require 'active_support'

require_relative 'blackbox/version'
require_relative 'blackbox/engine'

# Load environment variables from .env if present
if File.exist?(File.join(__dir__, '..', '.env'))
	require 'dotenv'
	Dotenv.load(File.join(__dir__, '..', '.env'))
end

module Blackbox
	class Error < StandardError; end
	class PermissionError < Error; end
	class ConfigurationError < Error; end
	class ToolError < Error; end
	class LLMError < Error; end
end

# Phase 0: Foundation

require_relative 'blackbox/event_bus'
require_relative 'blackbox/permissions'
require_relative 'blackbox/workspace'

# Phase 1: Event-Sourced Sessions
require_relative 'blackbox/session/part'
require_relative 'blackbox/session/message'
require_relative 'blackbox/session/part_streamer'
require_relative 'blackbox/session/session'
require_relative 'blackbox/session/session_loop'
require_relative 'blackbox/session/session_manager'

# Phase 2: Tools & LLM
require_relative 'blackbox/tool/base_tool'
require_relative 'blackbox/tool/registry'
require_relative 'blackbox/tool/read_file'
require_relative 'blackbox/tool/list_files'
require_relative 'blackbox/tool/search_files'
require_relative 'blackbox/session/llm_processor'

# LLM provider abstraction layer
require_relative 'blackbox/llm/ruby_llm_config'
require_relative 'blackbox/llm/provider'
require_relative 'blackbox/llm/ollama_provider'
require_relative 'blackbox/llm/ollama_config'
require_relative 'blackbox/llm/snazzy_provider'
require_relative 'blackbox/llm/snazzy_config'

# Phase 3: Middleware DSL
require_relative 'blackbox/middleware'

# Phase 4: Agent Layer (Chi + Guise integration)
require_relative 'blackbox/agent'
require_relative 'blackbox/agent/registry'
require_relative 'blackbox/agent/orchestrator'
require_relative 'blackbox/agent/workspace_lifecycle'
require_relative 'blackbox/agent/vent_bridge'

# Phase 5: Actor Model (adapter pattern for external agents)
require_relative 'blackbox/actor/profile'
require_relative 'blackbox/actor/registry'
require_relative 'blackbox/actor'
require_relative 'blackbox/actor/chi_actor'
require_relative 'blackbox/actor/guise_actor'
require_relative 'blackbox/actor/bigrig_actor'

# Phase 6: Wired integration (opt-in behavioral runtime)
# Not loaded by default — call Blackbox::Wired.activate! to enable
require_relative 'blackbox/wired'
require_relative 'blackbox/wired/events/wired_event'
require_relative 'blackbox/wired/events/event_store'
require_relative 'blackbox/wired/event_bridge'
require_relative 'blackbox/wired/work_bridge'
require_relative 'blackbox/wired/workspace_integration'
require_relative 'blackbox/wired/profile_integration'
require_relative 'blackbox/wired/interaction_integration'
require_relative 'blackbox/wired/behavior_stack_integration'
require_relative 'blackbox/wired/clock_integration'
require_relative 'blackbox/wired/representation_integration'

# Wired subsystem requires (not loaded by default — loaded by Wired.activate!)
# These are here for documentation; Wired.activate! loads them as needed

# Phase 7: Persistence (SQLite-backed workspace state)
require_relative 'blackbox/persistence'

# Phase 8: Plugin System
require_relative 'blackbox/plugin_system'
require_relative 'blackbox/concerns/interaction_plugin'
require_relative 'blackbox/concerns/tool_plugin'
require_relative 'blackbox/concerns/agent_plugin'
require_relative 'blackbox/concerns/behavior_plugin'
require_relative 'blackbox/concerns/llm_provider_plugin'

# Plugin Runner — bridges plugin interactions into workspace sessions
require_relative 'blackbox/plugin_runner'

# Leashed governance bridge
require_relative 'blackbox/leashed_bridge'

# Server interface (Itsi-compatible shim)
require_relative 'blackbox/itsi'

# Work namespace — workspace orchestration, interactions, routers, pipelines
# AR models (Session, Transcript, WorkflowExecution, WorkflowStep, Flow::Workflow)
# are in app/models/blackbox/work/ and autoloaded by Rails
require_relative 'blackbox/work'
require_relative 'blackbox/work/routers/hydra_base_router'
require_relative 'blackbox/work/routers/hydra_compatible_router'
require_relative 'blackbox/work/routers/policy_registry'
require_relative 'blackbox/work/events/work_events'
require_relative 'blackbox/work/routers/base_router'
require_relative 'blackbox/work/routers/events_router'
require_relative 'blackbox/work/routers/async_router'
require_relative 'blackbox/work/routers/broadcast_router'
require_relative 'blackbox/work/routers/continuous_loop_router'
require_relative 'blackbox/work/routers/hub_spoke_router'
require_relative 'blackbox/work/routers/mesh_router'
require_relative 'blackbox/work/routers/resource_router'
require_relative 'blackbox/work/routers/round_robin_router'
require_relative 'blackbox/work/routers/workspace_router'
require_relative 'blackbox/work/adapters/llm_router_adapter'
require_relative 'blackbox/work/adapters/local_embedding_adapter'
require_relative 'blackbox/work/adapters/mercury_provider_adapter'
require_relative 'blackbox/work/resources/budget'
require_relative 'blackbox/work/resources/ledger'
require_relative 'blackbox/work/resources/storage_resource'
require_relative 'blackbox/work/events/interface_event'
require_relative 'blackbox/work/workflow_validator'
require_relative 'blackbox/work/workflow_executor'

# HITL — Human-in-the-loop decision manager
require_relative 'blackbox/prompts/manager'

# Phase 10: Component Registry (lazy-loaded, not loaded at boot)
require_relative 'blackbox/components'

# Phase 9: Phlex Views (loaded at boot for Rails engine)
require "phlex"
require "phlex/rails"
require_relative '../app/views/components/sidebar'
require_relative '../app/views/components/event_feed'
require_relative '../app/views/components/hitl_approval_card'
require_relative '../app/views/components/run_controls'
require_relative '../app/views/application_layout'
require_relative '../app/views/dashboard_view'
require_relative '../app/views/plugin_placeholder_view'
require_relative '../app/views/not_found_view'
require_relative '../app/views/poker_dashboard_view'
require_relative '../app/views/crownfall_dashboard_view'
require_relative '../app/views/vault_race_dashboard_view'
require_relative '../app/views/llminull_dashboard_view'
require_relative '../app/views/vybz_dashboard_view'
require_relative '../app/views/sessions_view'
require_relative '../app/views/session_chat_view'
require_relative '../app/views/agents_view'
require_relative '../app/views/workspace_view'
require_relative '../app/views/analytics_view'
require_relative '../app/views/run_transcript_view'
