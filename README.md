---
type: readme
name: blackbox-readme
title: Blackbox Engine — Multi-Agent LLM Runtime & Plugin System
description: Comprehensive README for the Blackbox Rails engine, covering architecture, subsystems, plugin system, governance integration, dashboard, CLI, and configuration
date: 2026-08-28
version: 0.9.9
status: in_progress
tags: [readme, blackbox, engine, rails, llm, agents, plugins, leashed, bigrig, wired]
---

# Blackbox Engine

**Version:** 0.9.9  
**Ruby:** >= 3.0.0  
**Rails:** >= 7.0  
**License:** Proprietary  

Blackbox is a Rails engine that provides a multi-agent LLM runtime with sandboxed workspaces, event-sourced sessions, a composable middleware DSL, a plugin system for game/simulation demos, a real-time web dashboard, and governance integration via Leashed.

---

## Table of Contents

- [Architecture Overview](#architecture-overview)
- [Core Subsystems](#core-subsystems)
  - [EventBus](#eventbus)
  - [Workspace](#workspace)
  - [Permissions](#permissions)
  - [Session](#session)
  - [LLM Provider Layer](#llm-provider-layer)
  - [Tools](#tools)
  - [Middleware DSL](#middleware-dsl)
  - [Agent Layer](#agent-layer)
  - [Actor Model](#actor-model)
  - [Wired Integration](#wired-integration)
  - [Work Module](#work-module)
  - [HITL Manager](#hitl-manager)
  - [Persistence](#persistence)
- [Plugin System](#plugin-system)
  - [Plugin Manifest DSL](#plugin-manifest-dsl)
  - [Plugin Categories](#plugin-categories)
  - [Plugin Runner](#plugin-runner)
  - [Bundled Plugins](#bundled-plugins)
- [Governance: Leashed Integration](#governance-leashed-integration)
  - [Gate Checks](#gate-checks)
  - [Policy Enforcement](#policy-enforcement)
  - [LeashedBridge](#leashedbridge)
  - [Audit & Cost Tracking](#audit--cost-tracking)
- [BigRig Integration](#bigrig-integration)
- [Web Dashboard](#web-dashboard)
  - [Views & Layout](#views--layout)
  - [Stimulus Controllers](#stimulus-controllers)
  - [ActionCable](#actioncable)
  - [API Endpoints](#api-endpoints)
- [CLI](#cli)
- [Itsi Server Shim](#itsi-server-shim)
- [Installation](#installation)
- [Configuration](#configuration)
- [Environment Variables](#environment-variables)
- [Development](#development)
- [Testing](#testing)
- [Project Structure](#project-structure)
- [Dependencies](#dependencies)
- [Documentation Index](#documentation-index)

---

## Architecture Overview

Blackbox is organized into phases, each building on the previous:

```
Phase 0: Foundation       — EventBus, Workspace, Permissions
Phase 1: Sessions         — Event-sourced conversation tracking
Phase 2: Tools & LLM      — Tool registry, LLM provider abstraction
Phase 3: Middleware       — Composable signal processing DSL
Phase 4: Agent Layer      — Agent::Base, Registry, Orchestrator (Chi + Guise)
Phase 5: Actor Model      — Adapter pattern for external agents (Chi, Guise, BigRig)
Phase 6: Wired           — Opt-in behavioral runtime (event sourcing, clocks, routing)
Phase 7: Persistence      — SQLite-backed state (ActiveRecord models)
Phase 8: Plugin System    — Discovery, loading, manifests, dashboards
Phase 9: Phlex Views      — Web dashboard, plugin dashboards, run transcripts
Phase 10: Governance      — Leashed integration (gates, policy, audit, cost)
Phase 11: Plugin Runner   — Execute plugin interactions from the dashboard
```

All subsystems are loaded via `lib/blackbox.rb`, which requires files in phase order. The engine is mounted as a Rails::Engine with an isolated namespace.

---

## Core Subsystems

### EventBus

`Blackbox::EventBus` is the central in-memory pub/sub system. All subsystems publish events through it, and subscribers can filter by glob-style patterns.

```ruby
# Publish
Blackbox::EventBus.publish('agent.processed', { agent_id: 'abc', status: :success })

# Subscribe (glob pattern)
sub = Blackbox::EventBus.subscribe('agent.*') do |event|
  puts "#{event.name}: #{event.data}"
end

# Unsubscribe
Blackbox::EventBus.unsubscribe(sub)

# Replay events
Blackbox::EventBus.replay(aggregate_id: 'session_123') { |e| ... }

# Recent events
Blackbox::EventBus.recent_events(50)
```

**Pattern matching** supports `*` (single segment) and `**` (multi-segment):
- `agent.*` matches `agent.created` but not `agent.tool.error`
- `agent.**` matches both
- `*` matches everything

Events are also forwarded to `LocalBus` if defined, and bridged to `Leashed::Audit` via `LeashedBridge` when Leashed is active.

### Workspace

`Blackbox::Workspace` provides a sandboxed execution environment with permission-based file access. Workspaces are the containers agents operate within.

```ruby
workspace = Blackbox::Workspace.create(
  root_path: '/path/to/project',
  permissions: { read: ['**/*'], write: ['src/**/*'], deny: ['.env'] },
  box_name: 'my_workspace'
)

workspace.read_file('src/main.rb')    # permission-checked
workspace.write_file('src/out.rb', content)  # permission-checked
workspace.list_files('src/')
workspace.snapshot  # => { root_path, box_name, permissions, ... }
```

Workspaces include `Vent::Aggregate` when Vent is available, enabling event sourcing capabilities. Workspace lifecycle (boot, pause, hold, resume, halt) is managed via `WorkspaceLifecycle` which includes Leashed gate checks.

### Permissions

`Blackbox::Permissions` handles filesystem sandbox access control using glob patterns.

```ruby
perms = Blackbox::Permissions.new(
  read: ['src/**/*', 'config/**/*'],
  write: ['src/**/*'],
  execute: ['bin/*'],
  deny: ['.env', '**/.git/**']
)

perms.can_read?('src/main.rb')   # => true
perms.can_write?('.env')         # => false (denied)
```

Glob patterns support `**` (recursive), `*` (within a path segment), and `?` (single char). Deny patterns take precedence.

### Session

`Blackbox::Session::Session` provides event-sourced conversation tracking. Sessions record all messages and can be rebuilt from events.

```ruby
session = Blackbox::Session::Session.create(
  workspace: workspace,
  metadata: { agent_id: 'agent_123', role: :analyst }
)

session.add_message(role: :user, content: "Analyze this code")
session.add_message(role: :assistant, content: "Looking at it now...")
session.stream_message(role: :assistant) { |streamer| ... }
session.messages_for_llm  # => [{ role: :user, content: "..." }, ...]
session.complete!  # marks session as completed, publishes event
```

Sessions publish events (`session.created`, `session.message_added`, `session.completed`) through EventBus and can be rebuilt via `Session.from_events(events)`.

`Session::SessionManager` manages multiple sessions per workspace. `Session::LLMProcessor` processes conversation turns through the LLM with tool execution support.

### LLM Provider Layer

`Blackbox::LLM::Provider` abstracts multiple LLM backends behind a unified interface using RubyLLM.

```ruby
provider = Blackbox::LLM::Provider.new(model: 'anthropic/claude-3-5-sonnet-20241022')

# Chat
response = provider.chat(messages: [
  { role: 'system', content: 'You are a helpful assistant.' },
  { role: 'user', content: 'Hello!' }
])

# Streaming
provider.stream(messages: [...]) do |chunk|
  print chunk
end

# Factory methods
Blackbox::LLM::Provider.haiku       # Claude 3.5 Haiku
Blackbox::LLM::Provider.sonnet      # Claude 3.5 Sonnet
Blackbox::LLM::Provider.opus        # Claude 4.1 Opus
Blackbox::LLM::Provider.gpt4        # GPT-4o
Blackbox::LLM::Provider.gemini_flash # Gemini 2.0 Flash
Blackbox::LLM::Provider.minimax     # MiniMax-01
Blackbox::LLM::Provider.default     # Auto-selects: Ollama → Snazzy → RubyLLM
```

**Provider selection priority** for `.default`:
1. `OllamaProvider` — if Ollama is running locally (free, no API key needed)
2. `SnazzyProvider` — if `OPENROUTER_API_KEY` or `OR_API_KEY` is set
3. `RubyLLM` — falls back to configured default model

Additional providers:
- `Blackbox::LLM::OllamaProvider` — local Ollama integration
- `Blackbox::LLM::SnazzyProvider` — Snazzy OpenRouter client (chat + decisions API; `SavvyProvider`/`SavvyConfig` remain as deprecated aliases)

Configuration is handled by `Blackbox::LLM::RubyLLMConfig` (RubyLLM keys) and `Blackbox::LLM::SnazzyConfig` (OpenRouter via snazzy; auto-configures a shared `Snazzy::Client` when `OPENROUTER_API_KEY`/`OR_API_KEY` is set). Both load keys from `.env` via Dotenv.

### Tools

`Blackbox::Tool::BaseTool` is the base class for agent tools. Tools are capabilities agents can use to interact with the system.

```ruby
class MyTool < Blackbox::Tool::BaseTool
  name 'search_files'
  description 'Search for files matching a pattern'
  parameter :pattern, type: 'string', description: 'Glob pattern', required: true
  parameter :path, type: 'string', description: 'Base path', required: false

  def self.execute(**args)
    # Implementation
    { results: Dir.glob(args[:pattern]) }
  end
end
```

Built-in tools:
- `Blackbox::Tool::ReadFile` — read file contents
- `Blackbox::Tool::ListFiles` — list directory contents
- `Blackbox::Tool::SearchFiles` — search file contents

`Blackbox::Tool::Registry` manages tool registration and resolution per workspace. Tools can be converted to RubyLLM tool format via `to_ruby_llm_tool`.

### Middleware DSL

`Blackbox::Middleware` provides composable middleware layers with operator-based composition, inspired by Elixir pipes and Rack middleware.

```ruby
include Blackbox::Middleware::DSL

# Sequential composition (>>)
pipeline = layer(:parse) { |env| env.merge(parsed: true) } >>
           layer(:validate) { |env| env.merge(valid: true) } >>
           layer(:execute) { |env| env.merge(result: "done") }

# Fallback (|)
safe = layer(:primary) { |env| risky_operation(env) } |
       layer(:fallback) { |env| { error: "fallback" } }

# Conditional (&)
conditional = layer(:process) { |env| ... } & ->(env) { env[:valid] }

# Parallel
parallel = ParallelLayer.new(:both, [layer(:a) { ... }, layer(:b) { ... }])

# Stack with pattern matching
stack = Blackbox::Middleware::Stack.new(:api) do
  layer :auth do |env|
    env.merge(authenticated: true)
  end

  on '/admin' do
    use layer(:admin_check) { |env| ... }
  end
end

stack.call(path: '/admin', method: 'GET')
```

**Operators:**
- `a >> b` — Sequential (feed output of a into b)
- `a | b` — Fallback (try a, use b if a raises)
- `a & condition` — Conditional (only run if condition returns truthy)
- `[a, b]` — Parallel via `ParallelLayer.new(...)`

### Agent Layer

`Blackbox::Agent::Base` is the core agent class. Agents are the active participants in workspace sessions — they execute flows, use tools, and emit events.

```ruby
agent = Blackbox::Agent::Base.new(
  name: 'CodeReviewer',
  workspace: workspace,
  role: :reviewer,
  model: 'anthropic/claude-3-5-sonnet-20241022',
  instructions: ['Review code for bugs', 'Suggest improvements'],
  tools: [MyTool]
)

# Lifecycle
agent.standby!
agent.boot!(workspace: workspace)  # creates a session
agent.pause!
agent.resume!
agent.halt!
agent.stop!
agent.restart!
agent.reset!

# Processing
result = agent.process("Review this code", { file: 'src/main.rb' })
# => { status: :success, content: "...", metadata: { model: "..." } }

# Tool usage
agent.use_tool(:search_files, pattern: '**/*.rb')

# Hooks
agent.on(:before_action) { |payload| puts "Before: #{payload}" }
agent.on(:after_action) { |payload| puts "After: #{payload}" }
agent.on(:on_error) { |payload| puts "Error: #{payload}" }
```

**Agent modes:** `idle → standby → booting → active → paused/held → halted → stopping → idle`

**Chi integration:** Agents satisfy the `Chi::Agent` interface for flow-based orchestration:
- `process_flow(flow_name, context)` — execute a named flow
- `on_transition`, `on_flow_complete`, `on_flow_error` — lifecycle hooks
- `enhance_context(context)` — inject agent capabilities

**Agent::Registry** — Thread-safe registry for managing agent instances within a workspace. Supports lookup by id, name, and role. Includes `halt_all!` and `stop_all!` for graceful shutdown.

**Agent::Orchestrator** — Multi-agent workflow execution engine. Defines workflows as ordered steps with agent assignments:

```ruby
orchestrator = Blackbox::Agent::Orchestrator.new(name: :code_review)
orchestrator.register_agent(:reviewer, agent1)
orchestrator.register_agent(:fixer, agent2)

orchestrator.define_workflow(:review_and_fix) do
  step :review, agent: :reviewer, action: :process,
       inputs: { prompt: "Review this code" }, outputs: { content: :review_result }
  step :fix, agent: :fixer, action: :process,
       inputs: { prompt: :review_result }, outputs: { content: :fix_result }
end

result = orchestrator.execute_workflow(:review_and_fix, {})
```

### Actor Model

`Blackbox::Actor::Base` is an adapter pattern for wrapping external agent frameworks into Blackbox's execution runtime. Actors translate tasks, check permissions, and manage the agent lifecycle.

**Actor::Base** provides:
- `execute(task)` — translate, permission-check, delegate to agent, translate output
- `check_permissions!(task)` — Blackbox filesystem permissions + Leashed policy check
- `check_tools!(task)` — verify tool is allowed by profile
- `translate_in(task)` / `translate_out(result)` — override in subclasses

**Actor::Profile** — Defines role-based capabilities:
- `allow_tool?(name)` — tool whitelist
- `permissions_override` — merge with workspace permissions
- `system_prompt_fragments` — role-aware prompt building
- `role` — symbolic role identifier

**Built-in actors:**

| Actor | Wraps | Key Feature |
|:------|:------|:------------|
| `ChiActor` | Chi-compatible agents | Flow-based orchestration, `process_flow` routing |
| `GuiseActor` | Guise::Agent | Role assignment, reflection, goals, knowledge base |
| `BigRigActor` | BigRig agents | Tool adaptation via `BigRigToolAdapter`, Leashed::ToolContract, registered as `:bigrig` type |

### Wired Integration

`Blackbox::Wired` is an opt-in behavioral runtime providing event sourcing, clock-based scheduling, routing, and interaction hierarchies for plugin simulations.

```ruby
# Activate Wired (normally done automatically by the engine)
Blackbox::Wired.activate!(boot: true)

# Check status
Blackbox::Wired.active?  # => true

# Deactivate
Blackbox::Wired.deactivate!
```

Wired creates a `wired_events` database table for event sourcing. On boot, it registers handlers with Rez, initializes clocks, subscribes tick handlers, and installs GuiseVent adapter.

Wired integration modules:
- `EventBridge` — bridges Wired events to EventBus
- `WorkBridge` — connects Wired to the Work module
- `WorkspaceIntegration` — workspace-level Wired support
- `ProfileIntegration` — agent profile integration
- `InteractionIntegration` — interaction hierarchy support
- `BehaviorStackIntegration` — behavior stack management
- `ClockIntegration` — clock-based scheduling
- `RepresentationIntegration` — narrative/contract/dynamic factory representations

Set `BLACKBOX_WIRED=0` to disable Wired activation.

### Work Module

`Blackbox::Work` provides workspace pipeline infrastructure with interaction patterns and interface abstractions.

**Interaction patterns:**
- `Base`, `Supervised`, `Collaborative`, `AdHoc`
- `Autonomous`, `Conversational`, `Managed`
- `Conflict`, `Economic`, `EventDriven`, `Narrative`

**Workspace types:**
- `Base`, `Standard`, `Lite`, `Container`

**Interfaces:**
- `Chat`, `Memory`, `Messaging`, `Primer`, `Report`, `TaskPool`
- `MCP` — `Prompts`, `Resources`, `Tools`

**Pipeline:**
- `PipelineContext`, `Pipeline` — composable processing pipelines

### HITL Manager

`Blackbox::HITL::Manager` provides human-in-the-loop decision points. When an agent or interaction needs human input, it calls `await_decision` which blocks until a human resolves it via the web UI.

```ruby
# In a background thread (e.g., plugin interaction)
result = Blackbox::HITL::Manager.instance.await_decision(
  'interaction_123',
  prompt: "Should I deploy this change?",
  options: [:approve, :reject],
  timeout: 300  # 5 minutes
)
# => { decision: :approve, payload: {} }

# From the web UI (handled by HITLController)
Blackbox::HITL::Manager.instance.resolve(
  'interaction_123',
  decision: :approve,
  payload: { note: "Looks good" }
)
```

Events published: `hitl.decision_requested`, `hitl.decision_resolved`.

The web dashboard renders approval cards via `hitl_queue_controller.js` (ActionCable) and handles button clicks via `hitl_controller.js`.

A roadmap for full interactive human play exists in the local `.docs/.archive/` stash (not in the repo).

### Persistence

Blackbox uses ActiveRecord with SQLite for development. The following models are persisted:

| Model | Table | Purpose |
|:------|:------|:--------|
| `Blackbox::Conx` | `conxs` | Conversation/session records |
| `Blackbox::Msg` | `msgs` | Messages within conversations |
| `Blackbox::Event` | `events` | Event log entries |
| `Blackbox::Inference` | `inferences` | LLM inference records (tokens, cost, latency) |
| `Blackbox::Obj` | `objs` | Generic object storage |
| `Blackbox::Plugin` | `plugins` | Plugin registry (enabled/disabled state) |
| `Blackbox::Work::Session` | `blackbox_sessions` | Work module sessions |
| `Blackbox::Work::Transcript` | `blackbox_transcripts` | Work module transcripts |
| `Blackbox::Wired::WiredEvent` | `wired_events` | Wired event store |

`objs` also backs the Work object-store models (`Work::WorkflowExecution`, `Work::WorkflowStep`, `Work::Flow::Workflow`/`Step`/`Execution` via `collective_id`/`group_id`), and `events` backs the `Work::Interactions::Event::*` STI hierarchy (Started/Completed/Failed/Paused/Resumed/MessageSent).

When mounted in a host app, the host app's database configuration takes precedence. The engine uses `connects_to` to share the host connection.

---

## Plugin System

`Blackbox::PluginSystem` discovers, loads, and manages plugins from the `plugins/` directory. Each plugin is a self-contained directory with a `plugin.rb` manifest.

### Plugin Manifest DSL

```ruby
# plugins/my_plugin/plugin.rb
Blackbox::PluginSystem.register("my_plugin") do
  name "My Plugin"
  version "1.0.0"
  author "Me"
  description "Does something cool"
  icon "fa-solid fa-rocket"
  category [:interaction, :tool, :agent]

  add_interaction "MyPlugin::Game"
  add_tool "MyPlugin::Tool::Analyzer"
  add_agent "MyPlugin::Agent::Player"
  add_behavior "MyPlugin::Wired::Engine"
  add_llm_provider "MyPlugin::LLM::CustomProvider"

  dashboard "my_plugin" do
    layout :standard
    events "my_plugin.**"
    hitl true
  end
end
```

### Plugin Categories

| Category | Concern | Registry Method |
|:---------|:--------|:----------------|
| `:interaction` | `InteractionPlugin` | `add_interaction` |
| `:tool` | `ToolPlugin` | `add_tool` |
| `:agent` | `AgentPlugin` | `add_agent` |
| `:behavior` | `BehaviorPlugin` | `add_behavior` |
| `:llm_provider` | `LlmProviderPlugin` | `add_llm_provider` |

Plugins can register multiple categories. The plugin system auto-discovers `plugin.rb` files and configures Rails autoload paths for each plugin's `app/` subdirectories.

### Plugin Runner

`Blackbox::PluginRunner` bridges plugin interactions into workspace sessions with event capture. It runs plugin interactions asynchronously in background threads.

```ruby
# Start a plugin run
run = Blackbox::PluginRunner.run("poker", { mode: :cash, num_players: 4 })
# => #<Blackbox::PluginRunner::Run id: "run_abc123", status: :starting, ...>

# Check status
run = Blackbox::PluginRunner.find("run_abc123")
run.status     # => :completed
run.events     # => [{ name: "poker.hand_started", data: {...} }, ...]
run.duration   # => 0.42

# List runs for a plugin
runs = Blackbox::PluginRunner.runs_for("poker")

# Stop a running plugin
Blackbox::PluginRunner.stop("run_abc123")
```

**Run lifecycle:** `starting → running → completed/failed/stopped`

The runner:
1. Finds the plugin definition and interaction entry point
2. Resolves the interaction class by trying multiple class name candidates
3. Loads all plugin Ruby files (services, interactions, agents, tools, models)
4. Instantiates the interaction with filtered params matching the constructor signature
5. Creates a workspace and session context
6. Subscribes to EventBus for plugin-scoped events
7. Runs the interaction in a background thread, calling `play!` or `run!`
8. Tracks run status, errors, start/end times, and captures all events

### Bundled Plugins

| Plugin | Identifier | Description |
|:-------|:-----------|:------------|
| **Poker** | `poker` | Texas Hold'em with LLM agents, tool calling, Wired behavioral integration |
| **Crownfall** | `crownfall` | RTS-style faction game with LLM-driven strategy |
| **Vault Race** | `vault_race` | Cooperative escape-room puzzle race with LLM teams |
| **Vybz** | `vybz` | Media/production tools plugin |
| **LLMiNull** | `llminull` | Liminal-space exploration game (Three.js rooms/walkways) |
| **Blackbox Demo** | `blackbox_demo` | Reference demo plugin |

Each plugin has its own `app/` directory with `interactions/`, `services/`, `agents/`, `tools/` subdirectories. Plugins can define custom routes via `config/routes.rb`.

---

## Governance: Leashed Integration

Blackbox integrates with [Leashed](https://github.com/...) for governance, policy enforcement, audit trails, and cost tracking. All integration points are guarded by `defined?(::Leashed) && Leashed.booted?` so Blackbox works standalone without Leashed installed.

### Gate Checks

Leashed `Control::Gate` runs governance checks before critical operations. If a check fails, a `Leashed::GateError` is raised before the operation proceeds.

| Integration Point | Location | Gate Action |
|:------------------|:---------|:------------|
| Agent dispatch | `Agent::Base#process` | `:dispatch` |
| Workspace boot | `WorkspaceLifecycle#boot!` | `:workspace_boot` |
| Plugin run | `PluginRunner#start_run` | `:plugin_run` |

Gate checks verify conditions like: WTF.md absent, PROJECT.md present, review lock status, checkpoint freshness, etc.

### Policy Enforcement

`Actor::Base#check_permissions!` runs Leashed rules after Blackbox's filesystem permission check. Both must pass — either can block.

```ruby
# In Actor::Base#check_permissions!
if defined?(::Leashed) && Leashed.booted? && task[:path]
  decision = Leashed.rules.decision_for(
    uri: "file://#{task[:path]}",
    role: @profile&.role || :agent,
    action: task[:action] || :write
  )
  raise PermissionDenied, "Policy denied: #{decision.reason}" unless decision.allowed
end
```

Blackbox's `Permissions` handles filesystem sandbox access. Leashed's `Rules` handles policy enforcement (who can do what, where).

### LeashedBridge

`Blackbox::LeashedBridge` is a bidirectional event bridge between EventBus and Leashed::Audit. It is **not** a merge — EventBus handles runtime events, Leashed::Audit handles governance events. They bridge, they don't merge.

**EventBus → Leashed::Audit:** Governance-relevant events are forwarded:
- `agent.*`
- `tool.executed`, `tool.error`
- `session.completed`
- `workspace.*`
- `hitl.*`
- `wired.events.*`

**Leashed::Audit → EventBus:** Gate and rule events are forwarded back:
- `gate.*` → `leashed.gate.*`
- `rule.*` → `leashed.rule.*`

Installed automatically by the engine initializer `blackbox.leashed_bridge` when Leashed is defined.

### Audit & Cost Tracking

`Session::LLMProcessor` emits audit events and tracks costs via Leashed after LLM processing completes:

```ruby
Leashed.audit.emit("llm.processing_completed", {
  duration: ...,
  content_length: ...
})

Leashed.config.cost_tracker.add_usage(
  model: @provider.model,
  input_tokens: 0,
  output_tokens: response[:content].length / 4  # estimated
)
```

**Note:** Token estimation (`content.length / 4`) is a placeholder. Future work should use actual token counts from the provider response.

**Project root wiring:** `Leashed.config.project_root` is set automatically in two places:
- Engine `after_initialize` — defaults to the engine root
- `Workspace#boot!` — updates to the workspace's `root_path` on each boot

---

## BigRig Integration

`Blackbox::Actor::BigRigActor` wraps BigRig agents, giving them full Blackbox lifecycle management (workspace, session, events, permissions, Leashed gates).

```ruby
bigrig_agent = MyBigRig::Agent.new(...)
actor = Blackbox::Actor::BigRigActor.new(bigrig_agent, model: :claude_45_sonnet)

# Delegates to BigRig agent's process method
result = actor.execute(prompt: "Do something", context: { workspace: ws })
```

**BigRigToolAdapter** adapts BigRig tools to the Blackbox tool interface and includes `Leashed::ToolContract` for governance compliance.

**Registration:** Registered at boot via `Blackbox::Agent::Registry.register_type(:bigrig, Blackbox::Actor::BigRigActor)` in the engine's `after_initialize` block. Resolve the class at runtime with `Blackbox::Agent::Registry.resolve_type(:bigrig)`.

---

## Web Dashboard

Blackbox includes a full web dashboard built with Phlex views, DaisyUI/Tailwind CSS, and Stimulus controllers. The dashboard provides real-time visibility into agents, sessions, events, plugins, and plugin runs.

### Views & Layout

- `ApplicationLayout` — Base HTML structure with sidebar, main content, and HITL queue container
- `DashboardView` — Engine overview (version, subsystem status, plugin list, event feed)
- `PokerDashboardView`, `CrownfallDashboardView`, `VaultRaceDashboardView`, `VybzDashboardView`, `LlminullDashboardView` — Plugin-specific dashboards
- `RunTranscriptView` — Event transcript for a specific plugin run
- `SessionsView`, `SessionChatView` — Session listing and chat interface
- `AgentsView` — Agent listing and status
- `WorkspaceView` — Workspace file browser
- `AnalyticsView` — LLM inference analytics
- `PluginPlaceholderView`, `NotFoundView` — Fallback views

All views live in `app/views/` (Phlex).

**Components:**
- `Sidebar` — Navigation with dynamic plugin links
- `EventFeed` — Real-time event feed with ActionCable
- `RunControls` — Start/stop plugin runs, recent runs list
- `HITLApprovalCard` — Human approval card for HITL decisions

### Stimulus Controllers

| Controller | Purpose |
|:-----------|:--------|
| `event_feed_controller.js` | Real-time event feed via ActionCable |
| `hitl_queue_controller.js` | HITL approval cards via ActionCable |
| `hitl_controller.js` | Individual HITL card button handling |
| `plugin_run_controller.js` | Dashboard run controls (start/stop/poll) |
| `run_transcript_controller.js` | Run transcript event polling |
| `chat_controller.js` | Session chat interface |

Controllers are loaded via `app/javascript/application.js` and served by `AssetsController` at `/assets/js/*`.

### ActionCable

`Blackbox::EventChannel` broadcasts all EventBus events to WebSocket clients. The engine installs a bridge in `after_initialize` that subscribes to `EventBus('*')` and broadcasts to `blackbox:events:*` channel.

Clients subscribe with a pattern filter:
```js
consumer.subscriptions.create(
  { channel: "Blackbox::EventChannel", pattern: "agent.**" },
  { received: (data) => console.log(data.event, data.data) }
);
```

### API Endpoints

All API endpoints are under `/api/` and return JSON. CSRF protection is skipped.

| Method | Path | Description |
|:-------|:-----|:------------|
| GET | `/api/health` | System health check |
| GET | `/api/plugins` | List all plugins |
| GET | `/api/plugins/:id` | Plugin details |
| PATCH | `/api/plugins/:id/toggle` | Enable/disable plugin |
| POST | `/api/plugins/:id/run` | Start a plugin run |
| GET | `/api/plugins/:id/runs` | List runs for a plugin |
| GET | `/api/runs/:run_id` | Run details |
| GET | `/api/runs/:run_id/events` | Run events (with `?limit=` param) |
| POST | `/api/runs/:run_id/stop` | Stop a running plugin |
| GET | `/api/agents` | List agents |
| GET | `/api/sessions` | List sessions |
| GET | `/api/sessions/:id` | Session details with messages |
| GET | `/api/events` | Recent events |
| GET | `/api/inferences` | LLM inference records + summary |

**View routes:**

| Method | Path | Description |
|:-------|:-----|:------------|
| GET | `/` | Main dashboard |
| GET | `/plugins/:plugin_id` | Plugin dashboard |
| GET | `/plugins/:plugin_id/runs/:run_id` | Run transcript |
| GET | `/sessions` | Session list |
| GET | `/sessions/:id` | Session chat |
| GET | `/agents` | Agent list |
| GET | `/workspace` | Workspace browser |
| GET | `/analytics` | Analytics dashboard |
| POST | `/hitl/:interaction_id/:decision` | Resolve HITL decision |
| GET | `/hitl/pending` | List pending HITL requests |

---

## CLI

`bin/blackbox` provides a CLI for workspace, agent, session, and LLM management.

```bash
bin/blackbox version              # Show version
bin/blackbox status               # System status
bin/blackbox init                 # Initialize workspace
bin/blackbox workspace list       # List workspaces
bin/blackbox workspace create     # Create workspace
bin/blackbox agent create         # Create an agent
bin/blackbox agent list           # List agents
bin/blackbox agent process        # Send prompt to agent
bin/blackbox session list         # List sessions
bin/blackbox session show <id>    # Show session messages
bin/blackbox llm chat             # Interactive LLM chat
bin/blackbox llm models           # List available models
bin/blackbox llm test             # Test LLM connectivity
bin/blackbox demo                 # Run the workgroup demo
```

---

## Itsi Server Shim

`Blackbox::Itsi` provides a compatibility shim for the Itsi server — a fiber-scheduled async HTTP server with location-based routing. The shim allows Blackbox to run standalone without the real Itsi server.

```ruby
# itSI.rb configuration file
bind 'http://localhost:9000'
fiber_scheduler!

location '/api' do
  rack do
    app_file 'config.ru'
  end
end

location '/ws' do
  stream_from 'blackbox.**'
end
```

The shim supports `endpoint`, `rack`, `proxy`, and `stream_from` location types. When the real Itsi server is available, it replaces the shim with fiber-scheduled async handling.

---

## Installation

### As a Standalone App

```bash
git clone <repo>
cd BLACKBOX-RAILS
bundle install
bin/rails db:migrate
bin/rails server
```

### As a Mounted Engine

Add to your host app's Gemfile:

```ruby
gem 'blackbox', path: 'path/to/BLACKBOX-RAILS'
```

Mount in `config/routes.rb`:

```ruby
Rails.application.routes.draw do
  mount Blackbox::Engine => "/blackbox"
end
```

Install migrations:

```bash
bin/rails blackbox:install:migrations
bin/rails db:migrate
```

See `docs/BLACKBOX_BOOT_REPORT.md` for the current verified mount/boot state.

---

## Configuration

### Engine Configuration

The engine is configured via initializers in `lib/blackbox/engine.rb`:

| Initializer | Purpose |
|:------------|:--------|
| `blackbox.configure_paths` | Adds `db/migrate` path |
| `blackbox.inflections` | Registers acronyms (LLM, I18n, MCP, API, HITL) |
| `blackbox.locale_paths` | Loads locale files |
| `blackbox.vent` | Configures Vent EventBus hybrid mode |
| `blackbox.leashed_bridge` | Installs LeashedBridge if Leashed is defined |
| `after_initialize` | Registers BigRigActor type, wires `Leashed.config.project_root`, activates Wired, VentBridge, WorkBridge, plugin types, ActionCable bridge |
| `blackbox.plugins` | Discovers and loads plugins from `plugins/` |

### Database

Default: SQLite (`db/blackbox_development.sqlite3`). To use PostgreSQL, update `config/database.yml`:

```yaml
development:
  adapter: postgresql
  database: blackbox_development
```

### ActionCable

Ensure `config/cable.yml` exists in the host app:

```yaml
development:
  adapter: async
production:
  adapter: redis
  url: <%= ENV.fetch("REDIS_URL") { "redis://localhost:6379/1" } %>
```

---

## Environment Variables

| Variable | Purpose | Required |
|:---------|:--------|:---------|
| `OPENROUTER_API_KEY` | OpenRouter API access | For LLM agents |
| `OR_API_KEY` | Alias for OPENROUTER_API_KEY | For LLM agents |
| `OPENAI_API_KEY` | OpenAI API access | Alternative LLM provider |
| `ANTHROPIC_API_KEY` | Anthropic API access | Alternative LLM provider |
| `GEMINI_API_KEY` | Google Gemini API access | Alternative LLM provider |
| `BLACKBOX_WIRED` | Set to `0` to disable Wired | Optional |
| `BLACKBOX_DEBUG` | Enable debug warnings | Optional |

API keys are loaded from `.env` via Dotenv. The `RubyLLMConfig` module handles provider configuration automatically.

---

## Development

### CSS Build

The dashboard uses Tailwind CSS + DaisyUI. To rebuild:

```bash
npx tailwindcss -i app/assets/css/blackbox.css -o app/assets/css/build/blackbox.css --minify
```

### Server

```bash
bin/rails server -p 3001
```

### Plugin Development

Create a new plugin:

```
plugins/my_plugin/
  plugin.rb              # Manifest (required)
  app/
    interactions/
      my_game.rb         # Interaction class with play! or run!
    services/
      my_service.rb      # Supporting services
    agents/
      my_agent.rb        # Agent classes
    tools/
      my_tool.rb         # Tool classes
  config/
    routes.rb            # Optional plugin routes
```

Plugin files use `require_relative` for internal dependencies. The `PluginRunner` loads all Ruby files from `app/` subdirectories (services, models, interactions, agents, tools) in that order.

### Reloading

In development, plugin manifests are automatically reloaded when `.rb` files in `plugins/` change, via an `ActiveSupport::FileUpdateChecker`.

---

## Testing

```bash
bundle exec rspec
```

Tests use RSpec (617 examples). The engine includes generators configured for RSpec.

**Caution:** `spec/unit/agent_spec.rb` makes real OpenRouter calls (~$0.0005/call) — set `BLACKBOX_STUB_LLM` once that flag lands, or run selectively.

---

## Project Structure

```
BLACKBOX-RAILS/
├── lib/
│   ├── blackbox.rb                    # Main entry point — loads all phases
│   ├── blackbox/
│   │   ├── version.rb                 # Version: 0.9.9
│   │   ├── engine.rb                  # Rails::Engine definition
│   │   ├── event_bus.rb               # In-memory pub/sub
│   │   ├── workspace.rb               # Sandboxed execution environment
│   │   ├── permissions.rb             # Filesystem access control
│   │   ├── middleware.rb              # Composable middleware DSL
│   │   ├── plugin_runner.rb           # Plugin execution service
│   │   ├── leashed_bridge.rb          # EventBus ↔ Leashed::Audit bridge
│   │   ├── itsi.rb                    # Itsi server shim
│   │   ├── agent.rb                   # Agent::Base
│   │   ├── actor.rb                   # Actor::Base
│   │   ├── work.rb                    # Work module
│   │   ├── persistence.rb             # Persistence module
│   │   ├── plugin_system.rb           # Plugin discovery & loading
│   │   ├── session/                   # Event-sourced sessions
│   │   │   ├── session.rb
│   │   │   ├── message.rb
│   │   │   ├── part.rb
│   │   │   ├── part_streamer.rb
│   │   │   ├── session_loop.rb
│   │   │   ├── session_manager.rb
│   │   │   └── llm_processor.rb
│   │   ├── llm/                       # LLM provider abstraction
│   │   │   ├── provider.rb
│   │   │   ├── ruby_llm_config.rb
│   │   │   ├── ollama_provider.rb
│   │   │   ├── ollama_config.rb
│   │   │   ├── snazzy_provider.rb
│   │   │   └── snazzy_config.rb
│   │   ├── tool/                      # Tool system
│   │   │   ├── base_tool.rb
│   │   │   ├── registry.rb
│   │   │   ├── read_file.rb
│   │   │   ├── list_files.rb
│   │   │   └── search_files.rb
│   │   ├── agent/                     # Agent layer
│   │   │   ├── registry.rb
│   │   │   ├── orchestrator.rb
│   │   │   ├── workspace_lifecycle.rb
│   │   │   └── vent_bridge.rb
│   │   ├── actor/                     # Actor model adapters (all actors)
│   │   │   ├── profile.rb
│   │   │   ├── registry.rb
│   │   │   ├── chi_actor.rb
│   │   │   ├── guise_actor.rb
│   │   │   └── bigrig_actor.rb        # BigRig actor wrapper
│   │   ├── wired/                    # Wired behavioral runtime
│   │   ├── hitl/                      # Human-in-the-loop
│   │   │   └── manager.rb
│   │   ├── concerns/                  # Plugin concerns
│   │   │   ├── interaction_plugin.rb
│   │   │   ├── tool_plugin.rb
│   │   │   ├── agent_plugin.rb
│   │   │   ├── behavior_plugin.rb
│   │   │   └── llm_provider_plugin.rb
│   │   ├── plugin_system/             # Plugin system internals
│   │   │   ├── definition.rb
│   │   │   ├── registry.rb
│   │   │   ├── dashboard_registry.rb
│   │   │   ├── loader.rb
│   │   │   └── configurator.rb
│   │   └── work/                      # Work module internals
├── app/
│   ├── views/                         # Phlex views
│   │   ├── application_layout.rb
│   │   ├── dashboard_view.rb
│   │   ├── run_transcript_view.rb
│   │   ├── sessions_view.rb
│   │   ├── session_chat_view.rb
│   │   ├── agents_view.rb
│   │   ├── workspace_view.rb
│   │   ├── analytics_view.rb
│   │   ├── not_found_view.rb
│   │   ├── plugin_placeholder_view.rb
│   │   ├── poker_dashboard_view.rb
│   │   ├── crownfall_dashboard_view.rb
│   │   ├── vault_race_dashboard_view.rb
│   │   ├── vybz_dashboard_view.rb
│   │   ├── llminull_dashboard_view.rb
│   │   └── components/
│   │       ├── sidebar.rb
│   │       ├── event_feed.rb
│   │       ├── run_controls.rb
│   │       └── hitl_approval_card.rb
│   ├── controllers/blackbox/
│   │   ├── application_controller.rb
│   │   ├── dashboard_controller.rb
│   │   ├── api_controller.rb
│   │   ├── plugin_dashboards_controller.rb
│   │   ├── plugin_runs_controller.rb
│   │   ├── hitl_controller.rb
│   │   ├── sessions_controller.rb
│   │   ├── agents_controller.rb
│   │   ├── workspace_controller.rb
│   │   ├── analytics_controller.rb
│   │   └── assets_controller.rb
│   ├── models/blackbox/
│   │   ├── application_record.rb
│   │   ├── conx.rb
│   │   ├── msg.rb
│   │   ├── event.rb
│   │   ├── inference.rb
│   │   ├── obj.rb
│   │   ├── plugin.rb
│   │   └── work/                    # Work namespace models (AR-backed)
│   │       ├── session.rb
│   │       ├── transcript.rb
│   │       ├── workflow_execution.rb
│   │       ├── workflow_step.rb
│   │       ├── flow/                # workflow/step/execution (objs-backed)
│   │       └── interactions/event.rb # STI event types on `events`
│   ├── channels/blackbox/
│   │   └── event_channel.rb
│   └── javascript/
│       ├── application.js
│       └── controllers/
│           ├── event_feed_controller.js
│           ├── hitl_queue_controller.js
│           ├── hitl_controller.js
│           ├── plugin_run_controller.js
│           ├── run_transcript_controller.js
│           └── chat_controller.js
├── plugins/
│   ├── poker/
│   ├── crownfall/
│   ├── vault_race/
│   ├── vybz/
│   ├── llminull/
│   └── blackbox_demo/
├── config/
│   ├── application.rb
│   ├── routes.rb
│   └── database.yml
├── db/migrate/
│   └── 001-012_*.rb
├── bin/
│   └── blackbox                      # CLI
├── docs/                              # Current reports & integration specs
│   ├── BLACKBOX_BOOT_REPORT.md
│   ├── WORKSTREAMS_REPORT.md
│   ├── SPEC_DESIGN_INPUTS.md
│   ├── INTEGRATION_SPEC.md
│   ├── RCAID_ANALYSIS.md
│   ├── COGITO_REANALYSIS.md
│   ├── SIM_AGENTS_REPORT.md
│   └── SIM_AGENTS_OFFLOAD_MAP.md
├── Gemfile
└── config.ru

# `.docs/` — local-only archive of stale docs/snapshots (gitignored, not in repo)
```

---

## Dependencies

### Ruby Gems

| Gem | Purpose |
|:----|:--------|
| `rails` (>= 7.0) | Web framework |
| `phlex-rails` | HTML views |
| `actioncable` (>= 7.0) | WebSocket support |
| `sqlite3` (~> 2.0) | Database (dev) |
| `zeitwerk` | Code autoloading |
| `async` | Async/fiber scheduling |
| `dotenv` | Environment variable loading |
| `ruby_llm` | LLM provider abstraction |
| `snazzy` | OpenRouter client (chat + decisions API) — local path dep on `LIBS/SNAZZY` |
| `ollama-ruby` | Ollama integration |
| `local_bus` | Local event bus |
| `concurrent` | Concurrency primitives (HITL) |

### In-House Libraries

| Library | Purpose | Required |
|:--------|:--------|:---------|
| `leashed` | Governance, policy, audit, cost tracking | Optional (graceful degradation) |
| `big_rig` | BigRig agent framework | Optional (for BigRigActor) |
| `guise` | Agent definitions/behaviors | Optional (for GuiseActor) |
| `chi` | State machines/workflows | Optional (for ChiActor) |
| `vent` | Event sourcing/aggregate | Optional (for Vent::Aggregate) |
| `rez` | Resource routing | Optional (for Wired) |
| `reg` | Registry | Optional |
| `ops` | Operations | Optional (for Work module) |
| `fs` | Filesystem | Optional |

---

## Documentation Index

Current reports live in `docs/`:

| Document | Description |
|:---------|:------------|
| `docs/BLACKBOX_BOOT_REPORT.md` | Boot-state audit — what loads, what works, what was repaired |
| `docs/WORKSTREAMS_REPORT.md` | Recent workstreams: Work namespace repair, snazzy wiring, COGITO/DEEZ changes |
| `docs/SPEC_DESIGN_INPUTS.md` | Design decisions & direction notes (engine form, agent protocol, ECS/TeaTime assessment) |
| `docs/INTEGRATION_SPEC.md` | DEEZ → FAUX → BLACKBOX(+darkroom) capture/judge/synthesize/optimize/replay loop |
| `docs/RCAID_ANALYSIS.md` | Host-app (TerrorGate) game state assessment |
| `docs/COGITO_REANALYSIS.md` | COGITO decision-reasoner analysis and mods |
| `docs/SIM_AGENTS_REPORT.md` | Sim-agent library survey |
| `docs/SIM_AGENTS_OFFLOAD_MAP.md` | Work-distribution map across LAB components |

Stale specs, old mirrors, and historical snapshots live in `.docs/.archive/` — **local only, gitignored, not in the repo**.
