# Workstreams Report — 2026-12-28

Four workstreams completed. Engine spec suite still green: **617 examples, 0 failures, 1 pending**.
COGITO suite green: **214 examples, 0 failures**.

## 1. rcaid game analysis — `RCAID_ANALYSIS.md`

The host app is a ~80% complete interrogation game (TerrorGate seeds). GameTemplate→GameSession
pipeline, serialized metrics (pressure/time/score/aggression), suspects w/ AI prompts,
interactions→jobs→services all present. **Missing only the `AI::ConversationalService` /
`AI::AnalystService` namespace** — `InteractionService`/`AIResponseJob` call into it but it was
never written. That's the integration seam for Wired agents.

## 2. COGITO decision-model mods — done

- **`Cogito::Reasoners::DecideReasoner`** (`lib/cogito/reasoners/decide_reasoner.rb`): renders a
  `Judgment` through a single `Deez::Decide` call instead of chat-priced CoT. Position ← the
  answer (bool→:yes/:no, Literal→symbol), confidence ← calibrated probabilities (noul p, chosen
  option's share of the probabilities map, 0.5 fallback), JudgmentTrace attached,
  `:cogito_judgment_rendered` emitted same as base Reasoner.
- **`Cogito::Lenses::DecideLens`** (`lib/cogito/lenses/decide_lens.rb`): each principle becomes a
  per-key noul question (question text → field description → API instructions, which the
  Decisions API 400s without). noul probability = 0..1 raw score → standard weighted-score
  pipeline unchanged. `filter` passes full serialized observation (decision questions need the
  whole state, not key-slices).
- **`llm_kit` dropped** from the Gemfile — nothing in lib referenced it.
- 16 new specs in `spec/cogito/decide_spec.rb` covering both classes (mocked Decide — no API
  spend). `LlmReasoner`/`LlmLens` untouched — still available as the optional rationale tier.

## 3. Snazzy wiring — done

`savvy_openrouter` is gone from the codebase; Snazzy is the drop-in (same
`chat.completions(model:, messages:)` / `completions_stream` surface, same retry-config shape).

- `llm/savvy_provider.rb` → **`llm/snazzy_provider.rb`** (`SnazzyProvider`, `Snazzy::Client`,
  PRIMARY/BACKUP model envs unchanged, fallback chain preserved).
- `llm/savvy_config.rb` → **`llm/snazzy_config.rb`** (`SnazzyConfig.setup!` builds a memoized
  `Snazzy::Client` w/ `chat_retries`; auto-runs when OPENROUTER_API_KEY/OR_API_KEY present).
- `SavvyProvider`/`SavvyConfig` kept as aliases — nothing else referenced them anyway.
- `Provider.default` now prefers Ollama → `SnazzyProvider` (when `Snazzy` loaded + key set) →
  RubyLLM.
- Plugin refs updated: crownfall example, vybz `LLM::Helper` (`Snazzy::ApiError`).
- Verified: `SnazzyConfig.client` is a live `Snazzy::Client` at boot. Bonus: `client.decisions`
  gives the Decisions API — same client covers the `Deez::Decide` backend later.

## 4. Work namespace repair — done, verified end-to-end

The Work AR models were ported expecting an Obj-style universal store + tables that never
existed. Nothing referenced them. Now all load AND function:

**New files**
- `app/models/blackbox/work/interactions/event.rb` — `Interactions::Event` module: `Base <
  Blackbox::Event` (polymorphic `record`, `actor=` persists agent id+role, `details`→payload,
  `replay` republishes to EventBus, uuid/occurred_at defaults) + Started/Completed/Failed/
  Paused/Resumed/MessageSent STI subclasses.
- `app/models/blackbox/work/flow/step.rb` + `flow/execution.rb` — `Flow::Workflow`'s
  `has_many :steps`/`:executions` targets; spec'd in associations but never written (same
  pattern as the missing Wired integrations).
- `db/migrate/012_create_blackbox_work_tables.rb` → installed as
  `20261228040013_create_blackbox_work_tables.blackbox.rb` — `blackbox_sessions` +
  `blackbox_transcripts` (string PKs, uuid-assigned per engine convention).

**Fixes**
- `Blackbox::Obj`: `jsonb_accessor` shim (store_accessor + defaults — gem not bundled) and
  `before_create` uuid assignment (objs.id is NOT NULL, app-assigned).
- `Blackbox::Event`: added `chronological` scope (Session#replay_events + Transcript use it).
- `Work::Session`: `belongs_to :workspace/:workgroup` repointed at `Blackbox::Obj` (the POROs
  can't be associations); uuid before_create.
- `Work::Transcript`: uuid before_create.
- `Work::WorkflowExecution`: `alias_attribute :created_on/:updated_on → created_at/updated_at`;
  `belongs_to :workflow` → `Flow::Workflow` (plain `Work::Workflow` never existed).
- `Work::WorkflowStep`: `alias_attribute :collective_id → group_id`; wired the orphaned
  `set_default_position` into `before_validation`; `belongs_to :workflow` → `Flow::Workflow`
  with `foreign_key: :group_id` (belongs_to's FK read path bypasses alias_attribute — kept the
  alias for `where(collective_id:)` compat).
- `Flow::Workflow`: `::Obj` → `Blackbox::Obj` (no top-level Obj); `order(position:)` →
  `order(seq:)`; `idx:` → `seq:` (neither is a column).
- `Event::Base#actor` returns `ActorRef(id:, role:)` for non-Obj actors so Transcript's
  `entry.event.actor.role` exports work.

**Verified live**: session lifecycle → 5 events + 2 transcripts, export_conversation /
generate_summary, WorkflowStep auto-seq (1, 2, ...), WorkflowExecution start/complete with
results, Flow::Workflow.generate_steps! → Flow::Step rows, Flow::Execution lifecycle.

## Remaining notes for the spec

- `Work::Session#start!` double-records `Started` (after_create + start!) — cosmetic, spec it.
- `Interactions::Event::Base#actor` Obj lookup only resolves persisted Objs — agents that aren't
  objs return ActorRef (has `.role`, enough for exporters).
- `agent_spec` still spends real money — the `BLACKBOX_STUB_LLM` flag idea from
  SPEC_DESIGN_INPUTS is still open.
- `/blackbox/events` sidebar link is still dead (no route).
