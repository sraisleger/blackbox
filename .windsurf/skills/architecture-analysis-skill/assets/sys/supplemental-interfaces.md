# WL Interfaces — Detailed Reference

> Derived from `lib/wl/cli/main.rb`, `lib/wl/api/app.rb`, `lib/wl/web/app.rb`, `config.ru`, `Itsi.rb`

## CLI Interface (`bin/wl`)

**Framework:** Thor (`WL::CLI::Main < Thor`)

### Top-Level Commands

| Command | Description | Key Options |
|---------|-------------|-------------|
| `wl start [MODE]` | Start the WL agent | `--mode` (auto, directed, assigned, fileserver, watch), `--config` |
| `wl watch [PATH]` | Watch a path for new files and ingest | `--target_ns` |
| `wl ingest PATH` | Ingest files (Phase A) | `--legacy`, `--target_ns`, `--no-move`, `--force`, `--scope` |
| `wl stats` | Show WL agent status and metrics | — |
| `wl build NAME` | Generate a prototype in `build/<name>` | `--description`, `--roles`, `--services`, `--from_ns` |
| `wl hatch SNAPSHOT_ID` | Approve and hatch a build snapshot | — |
| `wl compose [NAME]` | Compose a gem from placed parts (Phase C) | `--parts`, `--emit_ns`, `--description`, `--output_root`, `--auto_fix`, `--multi_variant`, `--transform` |
| `wl compose verify <ID>` | Re-derive state hash for a snapshot | — |
| `wl transform FILE` | Apply AST transforms to a Ruby file | `--rules`, `--output`, `--in_place` |
| `wl place [FINGERPRINT]` | Place an ingested file (Phase B) | `--to`, `--variant`, `--notes`, `--force`, `--rules`, `--apply`, `--llm`, `--threshold`, `--limit`, `--review`, `--auto_accept`, `--proposer` |
| `wl catalog [show|seed]` | Inspect or seed the parts catalog | — |
| `wl serve` | Start the WL Itsi dashboard + API server | `--port` (default 7735), `--bind` (default localhost) |
| `wl skill generate NAME PATH` | Generate a SKILL.md for a library | — |

### Subcommands

| Subcommand | Class | Commands |
|------------|-------|----------|
| `wl ns` | `WL::CLI::NsCommands` | `list`, `rename FROM TO`, `history NS`, `rollback FROM TO` |
| `wl stack` | `WL::CLI::StackCommands` | `generate NAME`, `init [PATH]`, `install LIB_NAME --layer` |
| `wl lib` | `WL::CLI::LibCommands` | `import PATH --name --tier`, `list --tier`, `audit`, `skill NAME` |

### Agent Modes (`WL::CLI::Modes`)

| Mode | Description |
|------|-------------|
| `auto` | Continuous hopper processing loop — checks hopper and ingests on heartbeat interval |
| `directed` | Stays alive, responds to CLI commands |
| `assigned` | Polls task queue (future: `wl_assigned_tasks` table) |
| `fileserver` | WEBrick HTTP server on port 7733 serving `build/` directory |
| `watch` | Starts `WL::Feed::Watcher` on the hopper directory |

---

## API Interface (`WL::Api::App`)

**Framework:** Rack (raw, no framework)

**Mount point:** `/api/*` (via `config.ru` path routing)

**Content type:** `application/json` for all responses; `text/event-stream` for SSE.

### BaseController (`WL::Api::Controllers::BaseController`)

Provides:
- `render_json(data, status=200)` — JSON response helper
- `handle_error(e)` — Standardized error rendering
- `db` — Access to `WL::Server.async_pool` (fiber-safe Extralite pool)
- `parsed_params` — Parsed request body for POST endpoints

### Endpoint Reference

See [API Endpoints Diagram](diagram-api-endpoints.md) for the full route table.

### Job Lifecycle (via API)

1. `POST /api/{ingest|place|compose|pipeline}` → enqueues a job in `JobRegistry`
2. Response: `202 Accepted` with `{job_id, status: 'queued'}`
3. `GET /api/jobs` → list all jobs
4. `GET /api/jobs/:id` → job detail (status, result, error)
5. `GET /api/jobs/:id/stream` → SSE stream of job progress events

---

## Web Dashboard (`WL::Web::App`)

**Framework:** Phlex (server-rendered HTML) + htmx (interactivity, no SPA)

**Mount point:** `/` (via `config.ru`)

### Pages

| Path | Component | Description |
|------|-----------|-------------|
| `/` | `Components::Dashboard` | Overview with stats and recent jobs |
| `/catalog` | `Components::CatalogTree` | Namespace catalog tree with search |
| `/files` | `Components::FileTable` | Paginated file registry with status/namespace filters |
| `/place` | `Components::PlacementRunner` | Placement runner UI |
| `/compose` | `Components::ComposeForm` | Compose gem form |
| `/snapshots` | Inline Phlex component | Compose snapshots table |
| `/pipeline` | `Components::PipelineRunner` | Full pipeline runner UI |
| `/jobs` | `Components::JobList` | Job monitor with live updates |

### Layout

`WL::Web::Layout` wraps all pages with:
- Title (env-aware)
- Environment badge
- DB path display
- Tailwind CSS styling (dark theme)

### Data Access

The dashboard uses `WL::Server.async_pool` (Extralite, fiber-safe) for all DB queries, same as the API.

---

## Server Configuration

### Itsi Server (`Itsi.rb`)

```ruby
bind "http://localhost:3031"
fiber_scheduler true
scheduler_threads 1
threads 1
shutdown_timeout 5.0
auto_reload_config!
```

- **Fiber scheduler** enabled for non-blocking I/O
- Single thread, single scheduler thread
- `config.ru` loaded via `rackup_file` with `nonblocking: true`

### Rack Configuration (`config.ru`)

```ruby
require "wl"
WL.setup!
WL::Server.boot!
# Routes:
#   /api/*  → WL::Api::App
#   /*      → WL::Web::App
```

### Boot Sequence

1. `WL.setup!` — Load config, boot DB, boot internal stack
2. `WL::Server.boot!` — Initialize `AsyncPool`, `JobRegistry`, `HotlineBridge`
3. Itsi starts with fiber scheduler, serving the Rack app

---

## Configuration System

### Layer 1: `WL::Cfg::Settings` (YAML / env-derived)

**Source:** `cfg/db.yml`, `lib/wl/cfg/settings.rb`

Loaded from `cfg/db.yml` into an `OpenStruct` hierarchy. Per-environment overrides supported.

| Section | Key | Description |
|---------|-----|-------------|
| `db` | `primary`, `secondary`, `test`, `prod` | Database file paths |
| `feed` | `hopper_path`, `processed_path`, `rejected_path` | Feed directory paths |
| `namespaces` | `default_root` | Default namespace root (`WL`) |
| `storage` | `mode`, `db_threshold_bytes` | Storage routing policy |
| `build` | `output_dir` | Build output directory |
| `agency` | `heartbeat_interval` | Auto-mode heartbeat (seconds) |
| `watcher` | `paths`, `latency` | File watcher config |
| `skill` | `output_dir` | SKILL.md output directory |
| `logging` | `level` | Log level |

### Layer 2: `WL::Core::Config` (runtime agent/LLM knobs)

**Source:** `lib/wl/core/config.rb`

Runtime configuration layered on top of YAML settings. Includes:
- LLM model selection
- Iteration caps
- Token budgets
- Workspace/storage paths
- Feature flags
- Agent behavior parameters
