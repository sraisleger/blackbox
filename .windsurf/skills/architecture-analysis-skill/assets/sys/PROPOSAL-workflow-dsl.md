# WL Workflow & Query DSL — Proposal

> Status: **Draft** — Awaiting user direction
> Date: 2026-07-19
> Target version: 1.9.0 → 2.0.0

---

## 1. Current State — What Exists vs. What's Missing

### What Exists

| Capability | Where | Limitation |
|------------|-------|------------|
| CLI commands | `WL::CLI::Main` (Thor) | One-off invocations; no scripting/composition |
| Placement rules (YAML) | `WL::Feed::Placement::Rules` | Only for placement; not general-purpose |
| Codegraph query API | `WL::Codegraph::Query` | Per-call methods; no templates, no cross-library |
| Compose pipeline | `WL::Compose::Pipeline` | Hardcoded steps; no customization |
| Filter pipeline (legacy) | `WL::Feed::FilterPipeline` | Fixed chain; not user-configurable |
| CLI output | `say` calls in `cli/main.rb` | Raw counts; no interpretation |
| Web dashboard | `WL::Web::App` | Basic; no guided workflows |

### What's Missing (the three gaps)

**Gap 1: Query Templates**
No way to say "give me the same information across all libraries" or "run this query pattern against project X." Every query is a one-off CLI call or manual DB access.

**Gap 2: Workflow DSL**
No way to compose multi-step operations into a reusable, scriptable workflow. The pipeline is hardcoded. You can't say "ingest this, place using these rules, compose these parts, verify the snapshot" in a single declarative file.

**Gap 3: Output Interpretation**
CLI output is raw counts (`proposed=5 placed=3 conflicts=1`). No explanation of what happened, what it means, or what to do next. A user who doesn't know the system can't tell if the result was good or bad.

---

## 2. Proposed Solution — Three Components

### Component A: `WL::Query` — Query Templates & Bulk Operations

A Ruby DSL for defining reusable query patterns that can run against the primary DB, codegraph DB, or both.

```ruby
# Define a query template
WL::Query.define :library_health do
  desc "Check placement status and drift for all libraries"
  
  on :primary do |db|
    db.execute("SELECT target_ns, COUNT(*) as files, 
                SUM(CASE WHEN placement_status='placed' THEN 1 ELSE 0 END) as placed
                FROM wl_file_registry GROUP BY target_ns")
  end
  
  on :codegraph do |db|
    db.query("SELECT type, COUNT(*) as cnt FROM cg_nodes GROUP BY type")
  end
end

# Run it
WL::Query.run(:library_health)

# Run across all registered libraries
WL::Query.run(:library_health, scope: :all_libraries)

# Run for a specific library
WL::Query.run(:library_health, scope: "wired")
```

**Built-in query templates to ship:**

| Template | Description |
|----------|-------------|
| `:catalog_summary` | Per-namespace: placed count, proposed count, resource count |
| `:library_health` | Drift status, file counts, placement coverage per library |
| `:compose_readiness` | Which namespace nodes have enough placed parts to compose |
| `:duplicate_scan` | Cross-library MD5 duplicates (uses codegraph) |
| `:placement_gaps` | Designed nodes with 0 placed files |
| `:variant_matrix` | All variants per target_ns in a matrix view |
| `:dependency_graph` | What does X depend on? (uses codegraph edges) |
| `:snapshot_history` | Compose snapshots with drift status |

**File-based templates (YAML):**

```yaml
# queries/placement_gaps.yml
name: placement_gaps
description: "Designed catalog nodes with no placed files"
databases: [primary]
query: |
  SELECT ns, kind, source_hint 
  FROM wl_namespace_nodes 
  WHERE status = 'designed' 
    AND ns NOT IN (SELECT DISTINCT target_ns FROM wl_file_registry WHERE placement_status = 'placed')
  ORDER BY ns
output_format: table
```

### Component B: `WL::Workflow` — Ruby DSL for Custom Pipelines

A Ruby DSL for defining, saving, and running multi-step WL operations.

```ruby
# workflows/wired_to_wl.rb
WL::Workflow.define "wired_ingest_and_compose" do
  desc "Ingest Wired source, place via rules, compose clock gem"
  
  step :ingest, path: "feed/hopper/wired/"
  step :place,  rules: "cfg/rules/wired_placement.yml", auto_apply: true
  step :review, auto_accept: 0.9
  step :compose, emit_name: "TinyClock", parts: "WL::Clock::*", auto_fix: true
  step :verify, snapshot: :last
  
  on_error { |step, error| puts "Failed at #{step}: #{error}" }
end
```

**Running workflows:**

```bash
# CLI
wl workflow run wired_ingest_and_compose
wl workflow list
wl workflow show wired_ingest_and_compose

# Ruby
WL::Workflow.run("wired_ingest_and_compose")
WL::Workflow.run("wired_ingest_and_compose", dry_run: true)
```

**Workflow DSL step types:**

| Step | Maps to | Key options |
|------|---------|-------------|
| `ingest` | `WL::Feed::Intake.new(path).run` | `path`, `force`, `scope` |
| `place` | `WL::Feed::Placement::Manual/Rules/LLMCurator` | `to`, `rules`, `llm`, `auto_apply`, `variant` |
| `review` | `WL::Feed::Placement::Reviewer.run!` | `auto_accept`, `filter` |
| `compose` | `WL::Compose::Pipeline.compose!` | `emit_name`, `parts`, `emit_ns`, `auto_fix`, `transform` |
| `verify` | `WL::Compose::Pipeline.verify!` | `snapshot` (id or `:last`) |
| `transform` | `WL::Compose::TransformEngine` | `file`, `rules`, `in_place` |
| `query` | `WL::Query.run` | `template`, `scope` |
| `build` | `WL::Core::Builder.new(name).build!` | `roles`, `services`, `description` |
| `hatch` | `WL::Core::Builder#hatch!` | `snapshot` |
| `scan` | `WL::Codegraph::Scanner.scan` | `path`, `languages` |
| `custom` | User-provided block | `block` |

**Workflow file format (YAML alternative):**

```yaml
# workflows/wired_to_wl.yml
name: wired_ingest_and_compose
description: "Ingest Wired source, place via rules, compose clock gem"
steps:
  - type: ingest
    path: "feed/hopper/wired/"
  - type: place
    rules: "cfg/rules/wired_placement.yml"
    auto_apply: true
  - type: review
    auto_accept: 0.9
  - type: compose
    emit_name: "TinyClock"
    parts: "WL::Clock::*"
    auto_fix: true
  - type: verify
    snapshot: :last
```

**Workflow execution model:**

```mermaid
flowchart TD
    Def["Workflow definition<br/>(Ruby or YAML)"]
    Runner["WL::Workflow::Runner"]
    
    Def --> Runner
    
    Runner --> Step1["Step 1: ingest"]
    Step1 -->|"result"| Context["Shared context<br/>(results, variables)"]
    Context --> Step2["Step 2: place"]
    Step2 -->|"result"| Context
    Context --> Step3["Step 3: compose"]
    Step3 -->|"result"| Context
    Context --> StepN["Step N: verify"]
    
    Step1 -->|"error"| Handler["on_error handler"]
    Step2 -->|"error"| Handler
    Step3 -->|"error"| Handler
    
    Handler -->|"halt"| Stop["Stop — report failure"]
    Handler -->|"continue"| Context
    
    StepN --> Report["WL::Report — interpret all results"]
```

### Component C: `WL::Report` — Output Interpretation

A layer that takes raw operation results and produces human-readable explanations.

```ruby
result = WL::Compose::Pipeline.compose!(emit_name: "TinyClock", parts: "WL::Clock::*")
WL::Report.compose(result).render(stdout)
```

**Output example:**

```
╔══════════════════════════════════════════════════════════════╗
║  COMPOSE REPORT — TinyClock                                   ║
╠══════════════════════════════════════════════════════════════╣
║                                                               ║
║  Status: ✓ SUCCESS                                            ║
║  Output: build/TinyClock/                                     ║
║  Snapshot: #42 (hash: a3f8b2c1...)                           ║
║                                                               ║
║  Parts composed (3):                                          ║
║    • WL::Clock::System     → Tiny::Clock::System             ║
║    • WL::Clock::PhaseClock → Tiny::Clock::PhaseClock         ║
║    • WL::Clock::Timer      → Tiny::Clock::Timer              ║
║                                                               ║
║  Resources included (2):                                      ║
║    • clock/README.md                                          ║
║    • clock/config.yml                                         ║
║                                                               ║
║  Dependencies harvested (4):                                  ║
║    • zeitwerk (runtime)                                       ║
║    • json (runtime)                                           ║
║    • rspec (development)                                      ║
║    • prism (development)                                      ║
║                                                               ║
║  Files written (7):                                           ║
║    lib/tiny_clock.rb, lib/tiny_clock/clock/system.rb, ...    ║
║                                                               ║
║  Reviewer: ✓ 0 issues (auto-fix ran 1 iteration)             ║
║                                                               ║
║  What this means:                                             ║
║    A self-contained gem was emitted at build/TinyClock/.     ║
║    It contains 3 rewritten Ruby files under the Tiny::        ║
║    namespace, a gemspec with 4 dependencies, and basic       ║
║    specs. You can cd into the directory and run               ║
║    `bundle install && bundle exec rspec` to verify.          ║
║                                                               ║
║  Next steps:                                                  ║
║    1. cd build/TinyClock && bundle install                    ║
║    2. bundle exec rspec                                       ║
║    3. wl compose verify 42 (to check for drift later)        ║
║                                                               ║
╚══════════════════════════════════════════════════════════════╝
```

**Report types:**

| Report | Input | What it explains |
|--------|-------|------------------|
| `WL::Report.ingest` | Intake result | What was proposed, what was deduped, what was rejected, and why |
| `WL::Report.place` | Placement result | What was placed where, what conflicted, what's still pending |
| `WL::Report.compose` | Pipeline::Result | What was emitted, what was rewritten, what deps were harvested, reviewer status |
| `WL::Report.verify` | Verify result | Whether the snapshot still matches, what drifted, what to do about it |
| `WL::Report.workflow` | Workflow run | Step-by-step summary of the entire workflow with pass/fail per step |
| `WL::Report.query` | Query result | Formatted table/chart of query results with context |

**Report design principles:**

1. **Always include "What this means"** — A plain-English explanation of the result
2. **Always include "Next steps"** — Actionable recommendations
3. **Color-coded status** — Green (success), yellow (warnings), red (errors)
4. **Progressive detail** — Summary first, details on expand
5. **Machine-readable option** — `--format json` for piping to other tools

---

## 3. Architecture

```mermaid
graph TD
    subgraph User["User Interfaces"]
        CLI["CLI: wl workflow run NAME"]
        Ruby["Ruby: WL::Workflow.run(NAME)"]
        Web["Web: /workflow page"]
    end

    subgraph WorkflowEngine["WL::Workflow Engine"]
        Def["WL::Workflow.define"]
        Runner["WL::Workflow::Runner"]
        Context["WL::Workflow::Context<br/>(shared state between steps)"]
        Steps["Step executors<br/>(ingest, place, compose, etc.)"]
    end

    subgraph QueryEngine["WL::Query Engine"]
        QDef["WL::Query.define"]
        QRunner["WL::Query::Runner"]
        Templates["Built-in templates<br/>(catalog_summary, library_health, etc.)"]
        YAML["YAML templates<br/>(queries/*.yml)"]
    end

    subgraph ReportEngine["WL::Report Engine"]
        RBuilder["WL::Report.ingest/place/compose/verify"]
        RRenderer["WL::Report::Renderer<br/>(text, json, html)"]
        Interp["Interpretation rules<br/>(what results mean)"]
    end

    subgraph Core["WL Core (existing)"]
        Intake["WL::Feed::Intake"]
        Placement["WL::Feed::Placement::*"]
        Compose["WL::Compose::Pipeline"]
        Codegraph["WL::Codegraph::Query"]
    end

    CLI --> Runner
    Ruby --> Runner
    Web --> Runner

    Runner --> Context
    Context --> Steps
    Steps --> Intake
    Steps --> Placement
    Steps --> Compose
    Steps --> Codegraph

    Steps -->|"raw result"| RBuilder
    RBuilder --> Interp
    RBuilder --> RRenderer
    RRenderer -->|"text/json/html"| User

    CLI -->|"wl query run TEMPLATE"| QRunner
    QRunner --> Templates
    QRunner --> YAML
    QRunner --> Core
    QRunner --> RBuilder
```

---

## 4. Implementation Plan

### Phase 1: `WL::Report` (smallest, highest immediate value)

**Files to create:**
- `lib/wl/report.rb` — Module entry point
- `lib/wl/report/base.rb` — Base report class with rendering
- `lib/wl/report/ingest.rb` — Ingest result interpreter
- `lib/wl/report/place.rb` — Placement result interpreter
- `lib/wl/report/compose.rb` — Compose result interpreter
- `lib/wl/report/verify.rb` — Verify result interpreter
- `lib/wl/report/renderer.rb` — Text/JSON/HTML renderers

**Integration:**
- Modify `WL::CLI::Main` to use `WL::Report` instead of raw `say` calls
- Add `--format json` option to CLI commands

**Effort:** ~300 lines new code + ~50 lines CLI modifications

### Phase 2: `WL::Query` — Query Templates

**Files to create:**
- `lib/wl/query.rb` — Module entry point + DSL
- `lib/wl/query/runner.rb` — Template runner with scope support
- `lib/wl/query/templates.rb` — Built-in templates
- `queries/*.yml` — YAML query templates

**Integration:**
- Add `wl query list` and `wl query run TEMPLATE` CLI commands
- Add `/api/query/:template` API endpoint

**Effort:** ~250 lines new code + ~50 lines CLI + ~50 lines API

### Phase 3: `WL::Workflow` — Workflow DSL

**Files to create:**
- `lib/wl/workflow.rb` — Module entry point + DSL
- `lib/wl/workflow/runner.rb` — Step executor with context passing
- `lib/wl/workflow/context.rb` — Shared state between steps
- `lib/wl/workflow/steps.rb` — Step type implementations
- `lib/wl/workflow/loader.rb` — Load Ruby and YAML workflow definitions
- `workflows/*.yml` — Example workflow files

**Integration:**
- Add `wl workflow list|show|run|validate` CLI commands
- Add `/api/workflow/run` API endpoint
- Add `/workflow` web dashboard page

**Effort:** ~400 lines new code + ~80 lines CLI + ~60 lines API

### Phase 4: Integration & Polish

- Wire `WL::Report` into `WL::Workflow` (workflow steps produce reports)
- Wire `WL::Query` into `WL::Workflow` (query as a workflow step)
- Add `--dry-run` to workflow execution
- Add workflow validation (check step options before running)
- Add `wl workflow new NAME --scaffold` to generate a workflow template

**Effort:** ~150 lines

---

## 5. File Structure

```
lib/wl/
├── report.rb                    # WL::Report module
├── report/
│   ├── base.rb                  # Base report class
│   ├── ingest.rb                # Ingest result interpreter
│   ├── place.rb                 # Placement result interpreter
│   ├── compose.rb               # Compose result interpreter
│   ├── verify.rb                # Verify result interpreter
│   ├── workflow.rb              # Workflow run interpreter
│   └── renderer.rb              # Text/JSON/HTML renderers
├── query.rb                     # WL::Query module + DSL
├── query/
│   ├── runner.rb                # Template runner
│   └── templates.rb             # Built-in templates
├── workflow.rb                  # WL::Workflow module + DSL
├── workflow/
│   ├── runner.rb                # Step executor
│   ├── context.rb               # Shared state
│   ├── steps.rb                 # Step implementations
│   └── loader.rb                # Ruby/YAML loader

queries/                         # YAML query templates
├── catalog_summary.yml
├── library_health.yml
├── compose_readiness.yml
├── placement_gaps.yml
└── variant_matrix.yml

workflows/                       # Workflow definitions
├── wired_to_wl.yml             # Example: ingest + place + compose
├── audit_all_libraries.yml     # Example: query across all libs
└── full_pipeline.yml            # Example: ingest → place → compose → verify
```

---

## 6. Design Decisions to Make

| Decision | Options | Recommendation |
|----------|---------|----------------|
| Workflow file format | Ruby only, YAML only, both | **Both** — Ruby for complex logic, YAML for simple declarative |
| Query template format | Ruby only, YAML only, both | **Both** — YAML for simple SQL, Ruby for cross-DB logic |
| Report output format | Text only, text+JSON, text+JSON+HTML | **Text + JSON** — text for CLI, JSON for API/piping |
| Workflow context | Shared mutable hash, immutable pass-through | **Shared hash** — steps can read prior results |
| Error handling | Halt on first error, continue with errors, configurable | **Configurable** — default halt, `on_error continue` to override |
| Scope for queries | All libraries, specific library, namespace prefix | **All three** — `scope: :all_libraries`, `scope: "wired"`, `scope: "WL::Clock"` |
| CLI integration | New subcommands, flags on existing commands | **New subcommands** — `wl workflow`, `wl query`, `wl report` |
| Backward compatibility | Replace CLI output with reports, add `--report` flag | **Replace** — reports are strictly better than raw `say` |

---

## 7. Open Questions for User

1. **Priority order** — Should we start with `WL::Report` (immediate value, smallest scope) or `WL::Workflow` (biggest impact, most work)?

2. **Scope of workflow DSL** — Should workflows be able to define custom Ruby logic (blocks/procs) or only call predefined step types?

3. **Query scope semantics** — When running a query "across all libraries," should each library get its own result set, or should results be aggregated?

4. **Report verbosity** — Should the default report be the full detailed version, or a compact summary with `--verbose` for details?

5. **Workflow persistence** — Should workflow runs be recorded in the DB (like compose snapshots) for later inspection, or are they ephemeral?

6. **Web dashboard integration** — Should the web dashboard get a workflow builder UI, or just a workflow runner (select from predefined + run)?
