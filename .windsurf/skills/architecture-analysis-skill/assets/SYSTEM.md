---
type: skill
description: WhiteLabel system architecture and documentation
name: white-label-system-architecture
date: 2026-07-19
tags: [white-label, architecture, documentation]
---

# WL System Documentation

> **Source of truth:** This document is derived entirely from the WL codebase (`lib/wl/**/*.rb`, `db/schemas/*.rb`, `config.ru`, `Itsi.rb`, `Rakefile`, `cfg/db.yml`). Existing prose documentation was intentionally excluded as it is outdated.

---

## 1. What WL Is

WhiteLabel (WL) is a **self-building namespace-management agent and rapid prototyper**. It ingests arbitrary Ruby codebases, re-maps them to `WL::` namespaces, deduplicates via MD5 fingerprinting, and rapidly prototypes new systems from its accumulated feedstock using an embedded toolkit.

**Gemspec summary:**
> WhiteLabel (WL) ingests arbitrary codebases, re-maps them to WL:: namespaces, deduplicates via MD5 fingerprinting, and rapidly prototypes new systems from its accumulated feedstock using its embedded toolkit.

**Ruby version:** >= 3.2
**Runtime:** Itsi web server (fiber scheduler), Rack, SQLite3 (via `sqlite3` + `extralite-bundle`)
**Key dependencies:** `prism` (AST parsing), `phlex` (web dashboard), `thor` (CLI), `zeitwerk` (autoloading), `dry-monads` (result types), `deez` (LLM chain-of-thought), `listen` (file watcher)

---

## 2. Architecture Overview

WL operates as a three-phase pipeline with multiple interfaces (CLI, API, Web Dashboard) and supporting subsystems (Codegraph, Stack Management, Library Management, Skill Generation).

### High-Level Architecture

```mermaid
graph TD
    subgraph Interfaces
        CLI["CLI (bin/wl)<br/>Thor-based"]
        API["API (WL::Api::App)<br/>Rack, /api/*"]
        Web["Web Dashboard<br/>(WL::Web::App)<br/>Phlex + htmx, /"]
    end

    subgraph Core["Core Systems"]
        Pipeline["3-Phase Pipeline<br/>Intake → Placement → Composition"]
        Builder["WL::Core::Builder<br/>(rapid prototyper)"]
        StackMgr["WL::Core::StackManager<br/>(7-layer stack)"]
        LibMgr["WL::Core::LibraryManager<br/>(3-tier libraries)"]
    end

    subgraph Infra["Infrastructure"]
        Server["WL::Server<br/>(boot singletons)"]
        JobReg["JobRegistry<br/>(async thread pool)"]
        Hotline["WL::Hotline<br/>(SSE pub/sub bus)"]
        DB["SQLite3<br/>store/wl.db"]
        CG["Codegraph<br/>store/codegraph.db"]
    end

    CLI --> Pipeline
    API --> Pipeline
    Web --> API

    Pipeline --> DB
    Builder --> DB
    JobReg --> Pipeline
    JobReg --> Hotline
    API --> JobReg
    Web --> JobReg
    Server --> JobReg
    Server --> Hotline
```

**Full architecture diagram:** [Call Stack / Module Hierarchy](sys/diagram-call-stack.md)

---

## 3. Primary Purpose & Common Use Cases

### Primary Purpose

WL serves as a **codebase consolidation and prototyping engine**. It takes in arbitrary Ruby code, normalizes it into a managed namespace catalog, and can emit self-contained gems from selected parts.

### Common Use Cases

| Use Case | How |
|----------|-----|
| **Ingest a codebase** | Drop files into `feed/hopper/` or run `wl ingest <path>`. Files are fingerprinted, prism-parsed, and recorded as `proposed` in the file registry. |
| **Place files into the catalog** | Use `wl place` with manual targets, YAML rules, or LLM curator. Review pending proposals interactively. |
| **Compose a new gem** | Run `wl compose Tiny --parts 'WL::Clock::*,WL::Bus::Event'`. WL resolves placed parts, rewrites namespaces, scaffolds a gem, and records a reproducible snapshot. |
| **Verify a compose** | Run `wl compose verify <snapshot_id>` to check that the current placement state produces the same hash. |
| **Prototype a new system** | Run `wl build MySystem --roles Foo,Bar --services EventBus`. The Builder scaffolds, wires roles/services, and generates an auto-spec. |
| **Watch for new files** | Run `wl watch` or `wl start --mode watch` to auto-ingest files appearing in the hopper. |
| **Manage libraries** | Run `wl lib import <path> --name X --tier canonical` to register a library. Audit for drift with `wl lib audit`. |
| **Generate skills** | Run `wl skill generate MyLib /path/to/lib` to create a `SKILL.md` that gives the agent context for working with a library. |
| **Generate a stack** | Run `wl stack generate MyStack` to create a 7-layer external stack architecture skeleton. |
| **Scan code structure** | Run `rake codegraph:scan PATH=<path>` then `rake codegraph:import` to build a queryable code graph. |
| **Serve the dashboard** | Run `wl serve` to start the Itsi server with the web dashboard and API. |

---

## 4. Capabilities & Featureset

### Ingestion (Phase A)

- **Prism-based AST analysis** — Extracts `original_ns`, `defined_modules`, `requires` from Ruby source using Ruby's official parser
- **MD5 fingerprinting** with project-scoped dedup isolation
- **Provenance-only recording** — Files are recorded as `proposed` with `target_ns=NULL`; no automatic namespace assignment
- **Resource handling** — Non-Ruby files (`.md`, `.yml`, `.json`, `.txt`) are stored in `wl_node_resources`
- **File watcher** — `WL::Feed::Watcher` monitors the hopper directory using the `listen` gem
- **Legacy pipeline** — `WL::Feed::Ingester` with filter chain (Fingerprint → NsRewrite → StorageRouter → DbRegistrar) for backward compatibility

### Placement (Phase B)

- **Manual placement** — Direct fingerprint → target_ns assignment with variant support
- **Rules-based placement** — YAML-driven with glob patterns (`*` captures, segment substitution)
- **LLM-curated placement** — Pluggable proposer interface with built-in Heuristic (Dice coefficient) and DeezProposer (LLM chain-of-thought)
- **Interactive reviewer** — Walk pending proposals with accept/reject/skip/quit; auto-accept by confidence threshold; sibling auto-supersede
- **Catalog tree** — Designed namespace tree (`wl_namespace_nodes`) with branch/leaf nodes, auto-creation of missing nodes from rules
- **Variant system** — Multiple implementations of the same target namespace (e.g. `WL::Clock::System` with variant `wired` vs `blackbox`)
- **Uniqueness constraints** — Partial unique index on `(target_ns, variant)` for placed rows

### Composition (Phase C)

- **Pattern-based selection** — `WL::X` (exact), `WL::X::*` (children), `WL::X::**` (recursive), `WL::X[variant]` (variant-tagged)
- **Byte-level namespace rewriting** — Prism AST parse → body extraction → constant reference rewrite → structural rewrap. Preserves comments, formatting, and superclass declarations
- **Gem scaffolding** — Complete gem structure: `lib/`, `spec/`, gemspec, Gemfile, README, spec_helper, smoke spec. Zeitwerk-aligned file paths
- **Dependency harvesting** — Extracts gem names from `require` statements (non-relative, first path segment)
- **Post-compose review** — Deterministic checks (missing deps, dangling requires, gemspec issues) + optional LLM deep review
- **Bounded auto-fix loop** — Re-scaffolds with augmented dependencies when reviewer finds missing deps (≤ 3 iterations)
- **Reproducibility** — SHA256 state hash over canonical JSON of parts + composer version + emit namespace. `verify!` detects drift
- **Transform engine** — YAML-driven surgical AST transforms via `Prism::Rewriter` (method calls, requires, includes, renames, superclass changes, constant rewrites, method additions)

### Rapid Prototyping (`WL::Core::Builder`)

- Scaffolds new prototypes using build tools (Bong, Dynamo, Boombox)
- Wires facades/roles and generates service providers
- Persists build snapshots in `wl_build_snapshots`
- Generates auto-specs using Qbert integration
- `hatch!` approves and activates a build snapshot

### Stack Management

- **7-layer architecture:** `ai`, `eng`, `lib`, `mid`, `svc`, `sys`, `vend`
- **Internal stack** — WL's own code organized into layers, booted via `WL::Core::StackManager` with Zeitwerk loaders
- **External stack generation** — `WL::Core::StackGenerator` creates a complete stack skeleton with router, loader, Rails adapter, and system backbone
- **Library installation** — Install registered libraries into specific stack layers

### Library Management

- **3-tier system:** `canonical` (trusted/vetted), `alt` (alternative versions), `pool` (unvetted/imported)
- **Drift auditing** — Fingerprint comparison to detect code drift from registered state
- **Skill generation** — `WL::Core::SkillGenerator` creates `SKILL.md` files from library analysis (README extraction, class detection, dependency scanning)

### Codegraph

- **Structural code analysis** via vendored Rust binary
- **Multi-language support:** Ruby, JavaScript, Python, Rust
- **Graph storage:** Nodes (files, classes, modules, functions, methods) + Edges (defines, calls, imports, extends, includes)
- **Duplicate detection** across scanned codebases via MD5
- **Query API:** Type filtering, name search, source search, neighborhood traversal, file-to-definitions lookup

### Infrastructure

- **Async job system** — `WL::Api::JobRegistry` with in-memory queue, OS thread execution, progress tracking, and subscriber callbacks
- **SSE real-time bus** — `WL::Hotline` with channel-based pub/sub, thread-safe connection management, Rack SSE endpoint, and embedded client JS
- **Fiber-safe DB pool** — `WL::DB::AsyncPool` using `extralite-bundle` with fiber scheduler yield on progress
- **Dual DB connections** — `WL::DB::Connection` (sqlite3, singleton) for CLI; `WL::DB::AsyncPool` (extralite) for server
- **Agent logger** — `WL::Agency::Logger` writes to both `wl_agent_log` table and stdout

---

## 5. System Interfaces

### CLI

Thor-based command-line interface (`bin/wl`). See [Interfaces — Detailed Reference](sys/supplemental-interfaces.md#cli-interface-binwl).

### API

Rack application serving JSON + SSE at `/api/*`. See [API Endpoints Diagram](sys/diagram-api-endpoints.md) and [Interfaces — Detailed Reference](sys/supplemental-interfaces.md#api-interface-wlapiapp).

### Web Dashboard

Phlex-based server-rendered HTML with htmx at `/`. See [Interfaces — Detailed Reference](sys/supplemental-interfaces.md#web-dashboard-wlwebapp).

### Server

Itsi web server with fiber scheduler. See [Interfaces — Detailed Reference](sys/supplemental-interfaces.md#server-configuration).

---

## 6. Pipeline Phases

### Phase A — Intake

Records file provenance without assigning target namespaces.

**Key class:** `WL::Feed::Intake`
**Source:** `lib/wl/feed/intake.rb`

### Phase B — Placement

Assigns `target_ns` to proposed files through manual, rules-based, or LLM-curated modes.

**Key module:** `WL::Feed::Placement`
**Source:** `lib/wl/feed/placement/*.rb`

### Phase C — Composition

Emits self-contained Ruby gems from selected placed parts.

**Key class:** `WL::Compose::Pipeline`
**Source:** `lib/wl/compose/pipeline.rb`

**Full pipeline reference:** [Pipelines — Detailed Reference](sys/supplemental-pipelines.md)

---

## 7. Execution Flow

```mermaid
flowchart LR
    A[File in hopper/] --> B[Phase A: Intake]
    B --> C[Phase B: Placement]
    C --> D[Phase C: Composition]
    D --> E[build/EmitName/ gem]
```

**Full execution flow diagram:** [Execution Flow Diagram](sys/diagram-execution-flow.md)

---

## 8. Database Schema

Two SQLite3 databases:

- **Primary** (`store/wl.db`) — File registry, fingerprints, namespace map, catalog nodes, placement proposals, compose snapshots, build snapshots, libraries, skills, agent log, namespace renames
- **Codegraph** (`store/codegraph.db`) — Code structure graph (nodes, edges, scans, duplicates view)

**Full ERD:** [Database Schema ERD](sys/diagram-schema-erd.md)

---

## 9. Namespace Structure

WL organizes all code under the `WL::` root namespace. The catalog tree (`wl_namespace_nodes`) is a designed hierarchy of branch and leaf nodes. Leaf nodes are placement targets.

**Full namespace diagram:** [Namespace Structure Diagram](sys/diagram-namespace-structure.md)

---

## 10. Layers, Middleware, Buses & Services

- **Request layers:** Itsi → Rack router → API App / Web App → Controllers → Services → DB
- **Middleware:** AsyncPool (fiber-safe DB), JobRegistry (async execution), HotlineBridge (SSE)
- **Buses:** WL::Hotline (SSE pub/sub), JobRegistry subscriber callbacks
- **Services:** Builder, Intake, Placement, Compose, StackManager, LibraryManager, SkillGenerator

**Full diagram:** [Layers, Middleware, Buses & Services Diagram](sys/diagram-layers-services.md)

---

## 11. Configuration

Two configuration layers:

1. **`WL::Cfg::Settings`** — YAML-derived (`cfg/db.yml`), loaded into OpenStruct. Covers DB paths, feed paths, storage, build, agency, watcher, skill, logging.
2. **`WL::Core::Config`** — Runtime agent/LLM knobs: model selection, iteration limits, token budgets, feature flags.

**Details:** [Interfaces — Detailed Reference](sys/supplemental-interfaces.md#configuration-system)

---

## 12. Codegraph Subsystem

Independent structural code analysis using a vendored Rust binary. Separate SQLite database. Not wired into the automated pipeline but provides cross-codebase analysis capabilities.

**Full reference:** [Codegraph — Detailed Reference](sys/supplemental-codegraph.md)

---

## Diagrams & Supplemental Documents

All diagrams and supplemental documents are in `./docs/sys/`:

### Diagrams (Mermaid)

| Document | Description |
|----------|-------------|
| [API Endpoints](sys/diagram-api-endpoints.md) | API routes, controllers, SSE endpoints |
| [Execution Flow](sys/diagram-execution-flow.md) | Phase A→B→C pipeline flow + async job sequence |
| [Call Stack / Module Hierarchy](sys/diagram-call-stack.md) | Full module nesting and key call paths |
| [Namespace Structure](sys/diagram-namespace-structure.md) | WL module tree, stack layers, catalog tree, node lifecycle |
| [Database Schema ERD](sys/diagram-schema-erd.md) | Primary + Codegraph database entity relationships |
| [Layers, Middleware, Buses & Services](sys/diagram-layers-services.md) | Request processing, SSE bus, job registry, stack layers, library tiers |

### Supplemental Documents

| Document | Description |
|----------|-------------|
| [Pipelines — Detailed Reference](sys/supplemental-pipelines.md) | Phase A/B/C internals, transform engine, full pipeline |
| [Interfaces — Detailed Reference](sys/supplemental-interfaces.md) | CLI commands, API endpoints, web dashboard, server config, configuration system |
| [Codegraph — Detailed Reference](sys/supplemental-codegraph.md) | Scanner, importer, query API, rake tasks, schema |
