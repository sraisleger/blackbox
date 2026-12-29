# DEEZ ↔ FAUX ↔ BLACKBOX Integration Spec — draft v1

Loop: blackbox produces agent decisions/transcripts → DEEZ judges + optimizes →
FAUX converts captured outcomes into reusable datasets → replayed as
seeds/fixtures back into blackbox and rcaid specs. Darkroom is a side channel
for asset generation, not a hard dep.

## Architecture — revised: DEEZ is a server, not a gem dep

DEEZ is two things: the adapter/module layer (`Decide`/`Decisions`/signature
compilation — genuinely a library, used by COGITO and experiments) and the
workbench (`lab/` Roda app, persistence ledger, jobs, evaluations, optimizers
— genuinely a server, already standalone on :9292). rcaid/blackbox need
**neither** on the decision hot path: `Snazzy::Client#decisions.create`
already wraps `POST /decisions`, and snazzy's api_call_log captures decisions
calls through the same `with_call_context` path as chat. Deez the gem stays
out of rcaid's Gemfile; the lab server runs independently and reads the
captured-call tables.

```
 ┌──────────┐  decide/chat      ┌───────────────┐   read   ┌──────────┐
 │ BLACKBOX │ ──(snazzy only)─▶ │ api_call_logs │ ───────▶ │ DEEZ Lab │
 │ (agents) │                  │ + transcripts │          │  server  │
 └──────────┘                  │  (rcaid db)   │ ◀────────│ :9292    │
      ▲                        └───────────────┘  better  │ judge/   │
      │ seeds/fixtures            templates/datasets       │ optimize │
      │                          ┌─────────┐     prompts  └──────────┘
      └───────────────────────── │  FAUX   │ ◀─────────────────┘
                                 └─────────┘
                    side channel: DARKROOM (assets per sim state)
```

## Stage details

### 1. CAPTURE — every model call lands in rcaid's DB

- **Decision + chat calls** → snazzy `api_call_log` (writes to an
  app-provided AR model: column whitelist, secret redaction, max-body
  truncation, per-endpoint context tags — `endpoint: "decisions"` vs
  `"chat_completions"` distinguishes call kinds). Needs: `api_call_logs`
  migration + `ApiCallLog` model in rcaid + `api_call_log:` config on the
  shared client in `SnazzyConfig.setup!`.
- **Conversation** → `blackbox_transcripts` / `events` / `wired_events`
  (already persisted by Work::Session + Wired EventStore).
- The lab server reads these same tables (its own ledger optional — point
  its persistence at the shared db if deeper deez-side metrics are wanted).

### 2. JUDGE — deez evaluates captured calls

- `evaluations` repository already grades calls (correct/score/expected/
  actual/notes, grader label).
- **Decide critics**: `transcript: string -> good: bool, issue: Literal[...]`
  — near-free judging over captured transcripts; feeds `evaluations`.
- `Cogito::Judgment#uncertain?` (0.3–0.7) → escalate to bigger panel or chat —
  the escalation gate now exists as a first-class API.

### 3. SYNTHESIZE — faux converts outcomes into reusable data

Faux's three fidelity tiers map onto captured data:

- **static**: `ObjectFactory.define(:suspect)` emitted from captured response
  shapes (a `from_records` adapter — new, ~80 lines).
- **distributions**: `DataCharter` params fit from real metrics (stack
  sizes, pressure curves, confidence histograms).
- **narrative**: deez-optimized signatures generate persona/dialogue text
  at seed time (the LLM tier — goes through Manager agents, currently on
  inlined llm_kit; candidate to reroute via snazzy/deez).

### 4. OPTIMIZE — deez closes the prompt loop

- `BootstrapFewShot` over graded `decision_calls` → few-shot demos baked into
  signatures.
- `MIPROv2` where supported (KNNFewShot/COPRO are broken at `compile` per
  issues.md #4 — don't expose).
- Revised signatures land in a per-plugin `signatures.rb` / prompt registry —
  versioned, diffable, deployable.

### 5. REPLAY — deterministic, zero-spend

- Faux datasets → rcaid `seeds.rb` + spec fixtures (the agent_spec real-spend
  problem dies here — captured responses become the stub corpus).
- `BLACKBOX_STUB_LLM` env flag (from SPEC_DESIGN_INPUTS) swaps live calls for
  the faux corpus in specs.

## Darkroom — side channel

Already mounted in rcaid (`darkroom_*` tables live). Two hooks:
(a) runtime asset gen — suspect portraits, scene cards, per-sim-state visuals
via its OpenRouter/Replicate API; (b) fixture assets for faux templates
(image URIs). Provider-style call, never a load-bearing dep.

## DEEZ changes shipped (for gem consumers — COGITO, experiments, lab internals)

rcaid does NOT take a deez gem dep; these serve embedders and the lab server:

~~1. **`SnazzyDecisions` accepts `client:`**~~ — DONE. `config[:client]` injects
   a shared `Snazzy::Client` (one connection/log/retry policy per process).
~~2. **`Deez::Decide.new` accepts `descriptions:`**~~ — DONE. Field descriptions
   → compiled question instructions without pre-built Signature objects.
~~3. **`Deez.decide(state:, questions:)` raw helper**~~ — DONE.
   `lib/deez/decisions.rb`: `Decisions.decide` (+ `model:` override,
   injectable `adapter=`); used by COGITO's DecideReasoner/DecideLens.
~~4. **Question builder**~~ — DONE. `Decisions.question(type:, instructions:,
   criteria:)` — validates type allowlist + required instructions at build
   time (ArgumentError instead of API 400).
5. **Lab reads rcaid's tables** — open; either mount the rcaid db read-only in
   lab config, or `Deez::Persistence.database_url` pointed at the shared
   sqlite. Preferred: a `decision_call` importer in lab that pulls from
   `api_call_logs` (one read path, lab keeps its own experiment ledger).

New coverage: `spec/deez/decisions_spec.rb` — 10 examples green. Full suite:
906 examples, 8 failures — all Redis::CannotConnectError (env-dependent jobs
specs; pass with MOCK_REDIS=1, pre-existing, unrelated).

## Faux additions (LAB copy — also safe to touch)

- `FauxRails::DatasetAdapter` — `from_records(name, rows) → template` +
  `define_from_examples`. Rows (decision_calls, transcripts, darkroom assets)
  become ObjectFactory definitions; distributions inferred from value shapes.
- (Later) reroute `Manager` LLM tier off inlined llm_kit → snazzy/deez.

## Blackbox additions

- `api_call_logs` migration + `ApiCallLog` model + snazzy `api_call_log:`
  config in `SnazzyConfig.setup!` — the unified capture seam (chat AND
  decisions land in one stream, `endpoint` column distinguishes).
- `Blackbox::Decisions` thin facade — `decide(state:, questions:)` →
  `SnazzyConfig.client.decisions.create` + a local question builder
  (~40 lines; `type:`/`instructions:`/`criteria:` validation so plugins get
  ArgumentError not API 400). No Deez objects on the hot path.
- `BLACKBOX_STUB_LLM` env flag — swaps live calls for the faux corpus in
  specs (the spend guardrail for the spec suite; Leashed gates runtime).
- NO `deez` in rcaid's Gemfile — the lab server is the consumer-side
  integration point (reads `api_call_logs`/`transcripts`, runs evaluations
  and optimizers, writes revised signatures/prompts back).

## Vertical slice to prove the loop (build order)

1. ~~DEEZ changes 1–4~~ — DONE (serve COGITO/lab; blackbox stays gem-free).
2. rcaid: `api_call_logs` migration + model + `api_call_log:` wiring.
3. `Blackbox::Decisions` facade + one real decision point wired (poker
   `heads_up?` advisory or a Wired dimension update).
4. `FauxRails::DatasetAdapter` + faux in rcaid Gemfile (faux stays a gem —
   it generates data *in-process* at seed/spec time; no server needed).
5. E2E: decide calls → `api_call_logs` → lab evaluations → faux template →
   spec fixture.

Estimated new code: ~400 lines + migrations. No new frameworks — every seam
verified to exist in this codebase.
