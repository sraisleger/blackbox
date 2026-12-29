# WL Pipelines — Detailed Reference

> Derived from codebase analysis. See individual source files for canonical truth.

## Phase A — Intake (`WL::Feed::Intake`)

**Source:** `lib/wl/feed/intake.rb`

The new intake system replaces the legacy `WL::Feed::Ingester`. It focuses on **provenance-only** recording — files are fingerprinted and analyzed but **not** assigned a `target_ns`.

### Process

1. **Discover** — Walk the given path, classify files as Ruby (`.rb`) or resources (`.md`, `.yml`, `.json`, `.txt`, etc.)
2. **Fingerprint** — MD5 hash of file content; checked against `wl_fingerprints` for dedup (scoped by `project_scope`)
3. **Analyze** — For Ruby files, `WL::Feed::PrismAnalyzer` uses Ruby's official `prism` parser to extract:
   - `original_ns` — the outermost module/class namespace
   - `defined_modules` — all module/class paths defined in the file (JSON array)
   - `requires` — all `require` / `require_relative` statements (JSON array)
   - Parse errors (if any)
4. **Record** — INSERT into `wl_file_registry` with `target_ns=NULL`, `placement_status='proposed'`
5. **Resources** — Non-Ruby files go into `wl_node_resources` with `status='proposed'`
6. **Move** — Processed files are moved to `feed/processed/`, rejected to `feed/rejected/` (configurable)

### Key Options

| Option | Default | Description |
|--------|---------|-------------|
| `move_files` | `true` | Move processed files to `feed/processed/` |
| `force` | `false` | Bypass duplicate check and re-register |
| `project_scope` | `'default'` | Dedup isolation scope |

### Legacy Ingester (`WL::Feed::Ingester`)

The legacy ingester runs files through a **Filter Pipeline** (`WL::Feed::FilterPipeline`):

1. `FingerprintFilter` — MD5 dedup check
2. `NsRewriteFilter` — Strip/rewrite namespaces to `WL::` prefix
3. `StorageRouter` — Route to filesystem or DB storage
4. `DbRegistrar` — INSERT into `wl_file_registry` with auto-assigned `target_ns`

Activated via `wl ingest <path> --legacy`.

---

## Phase B — Placement (`WL::Feed::Placement`)

**Source:** `lib/wl/feed/placement/*.rb`

Placement assigns a `target_ns` (a `WL::*` catalog node) to each proposed file. All modes funnel through `WL::Feed::Placement::Manual.place!` for the actual DB mutation.

### Manual Placement

Direct placement of a single file. Validates:
- File exists in `wl_file_registry` (by fingerprint)
- Target node exists in `wl_namespace_nodes`
- No conflict on `(target_ns, variant)` uniqueness
- File is not already placed (unless `--force`)

### Rules-Based Placement

YAML-driven. Rule file format:

```yaml
source: wired
rules:
  - from: 'Wired::Clocks::SystemClock'
    to:   'WL::Clock::System'
    variant: wired
  - from: 'Wired::Clocks::*'
    to:   'WL::Clock::*'
    variant: wired
```

Glob semantics: `*` in `from` matches one namespace segment; captured values substitute into `*` positions in `to`. Rules try the most-specific `defined_modules` path first (longest match).

With `--apply`, matched proposals are immediately committed via `Manual.place!`. Without `--apply`, proposals are queued in `wl_placement_proposals` for later review.

Rules also **auto-create** missing catalog nodes (`wl_namespace_nodes`) as `kind='leaf'` under existing designed branches.

### LLM-Curated Placement

Uses a pluggable proposer interface:

- **Heuristic** (default, offline) — Dice coefficient on character bigrams of the last namespace segment. Deterministic, no LLM calls.
- **DeezProposer** — Uses `Deez::ChainOfThought` with an injectable model (duck-typed `#complete`). Pre-filters catalog candidates using the heuristic, then sends a prompt with source namespace, excerpt, and top candidates. Parses JSON response for `{target, confidence, reasoning}`.

All proposals go to `wl_placement_proposals` with `status='pending'`. No `wl_file_registry` mutation.

### Reviewer

Interactive CLI walk of pending proposals. Per proposal:
- **accept** — Commits via `Manual.place!`, auto-supersedes sibling proposals for the same fingerprint
- **reject** — Sets proposal status to `rejected`
- **skip** — Leaves proposal as `pending`
- **quit** — Exits review session

`auto_accept` threshold: proposals at or above the given confidence are auto-accepted without prompting.

---

## Phase C — Composition (`WL::Compose::Pipeline`)

**Source:** `lib/wl/compose/pipeline.rb`, `lib/wl/compose/selector.rb`, `lib/wl/compose/rewriter.rb`, `lib/wl/compose/scaffold.rb`, `lib/wl/compose/snapshot.rb`, `lib/wl/compose/reviewer.rb`

### Selector

Resolves `--parts` patterns against `wl_file_registry` rows where `placement_status='placed'`.

Pattern syntax:
- `WL::Clock::System` — exact `target_ns`
- `WL::Clock::*` — direct children only
- `WL::Clock::**` — recursive (all descendants)
- `WL::Clock::*[wired]` — variant-tagged (only variant=wired)

Variant ambiguity: if multiple variants exist for the same `target_ns` and the user hasn't disambiguated, raises `VariantAmbiguityError`. Use `--multi-variant` to suppress.

Also loads attached `wl_node_resources` for matched `target_ns` values.

### Rewriter

Transforms each Part's source for the emit gem. Strategy: **body extraction + structural rewrap + byte-level reference rewrite**.

1. Parse source with `prism`
2. Find the **primary entity** (deepest module/class definition)
3. Extract body byte range (between header and `end` keyword)
4. Collect `ConstantPathNode` / `ConstantReadNode` references within the body
5. Match references against `part_index` (map of `primary_source_ns → emit_path`)
   - Exact match preferred; falls back to longest-prefix match
6. Apply byte-level rewrites in **reverse offset order** (preserves earlier offsets)
7. Rewrap body in target structural chain, replacing `WL::` prefix with `<EmitNS>::`
8. Preserve superclass verbatim; preserve comments and formatting (byte-level, not AST round-trip)

### Scaffold

Writes the emit gem directory tree:

```
build/<EmitName>/
  lib/
    <emit_underscore>.rb          — main entry (Zeitwerk + Error class)
    <emit_underscore>/
      <part-paths>.rb              — rewritten files (zeitwerk-aligned)
      _resources/                  — node resources shipped with gem
  spec/
    spec_helper.rb
    <emit_underscore>_spec.rb      — smoke spec
  <emit_underscore>.gemspec
  Gemfile
  README.md
```

Dependencies are harvested from parts' `requires` (non-relative, first path segment as gem name). The gemspec includes `zeitwerk` as a runtime dependency and `rspec` as a development dependency.

### Reviewer (Post-Compose)

Two-pass spot-check:

1. **Deterministic** (always runs):
   - Missing gem deps: `require "x"` in `lib/` not declared in gemspec
   - Dangling `require_relative` paths
   - Gemspec issues: missing summary, bad version format, invalid homepage URL

2. **LLM deep review** (opt-in via `llm_model:`):
   - Flags ambient/inferred dependencies
   - Catches mismatched namespace rewrites
   - Uses duck-typed `#complete(prompt, temperature:, max_tokens:)` interface

### Auto-Fix Loop

When the reviewer finds `missing_dep` issues, the pipeline re-scaffolds with augmented dependencies. Bounded by `auto_fix_iterations` (default: 3). Other issue types don't trigger auto-fix (loop breaks).

### Snapshot

Records a deterministic `state_hash`:

```
SHA256(canonical_json([
  {target_ns:, variant:, fingerprint:} ...sorted...,
  composer_version,
  emit_ns
]))
```

`verify!` re-derives the hash from current placement state and reports drift (added/removed/changed parts).

---

## Transform Engine (`WL::Compose::TransformEngine`)

**Source:** `lib/wl/compose/transform_engine.rb`, `lib/wl/compose/transforms/*.rb`

Applies surgical AST transformations using `Prism::Rewriter` for byte-level edits that preserve formatting and comments. Rules loaded from YAML.

### Transform Types

| Type | Class | Description |
|------|-------|-------------|
| `method_call` / `rewrite_method_call` / `remove_method_call` | `MethodCallTransform` | Rewrite or remove method calls |
| `require_path` / `remove_require_relative` / `remove_require` / `rewrite_require` | `RequirePathTransform` | Modify require statements |
| `include` / `add_include` / `remove_include` | `IncludeTransform` | Add/remove module includes |
| `method_rename` / `rename_method` | `MethodRenameTransform` | Rename method definitions and calls |
| `superclass` / `change_superclass` | `SuperclassTransform` | Change superclass declaration |
| `add_method` | `AddMethodTransform` | Add new method to a class/module |
| `constant_rewrite` / `rewrite_constant` | `ConstantRewriteTransform` | Rewrite constant references |

Edits are applied in **reverse offset order** to avoid invalidating earlier offsets.

---

## Full Pipeline (API / CLI)

**Source:** `lib/wl/api/controllers/pipeline_controller.rb`, `lib/wl/cli/main.rb`

The full pipeline runs all three phases sequentially as an async job:

1. **Ingest** — Run `WL::Feed::Intake` on the hopper directory
2. **Place** — Run placement (rules or LLM curator)
3. **Compose** — Compose selected parts into a gem

Triggered via:
- CLI: `wl start --mode auto` (continuous hopper processing)
- API: `POST /api/pipeline`
- Dashboard: `/pipeline` page

All async operations go through `WL::Api::JobRegistry`, which runs jobs on OS threads and broadcasts progress via `WL::Api::HotlineBridge` (SSE).
