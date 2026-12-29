---
type: report
name: sim-agents-feasibility-analysis
description: Analysis of TinyTroupe (as template), DEEZ decision-model experiments, and BLKBOX platform — feasibility of a low-cost Ruby lite-simulation agents app
date: 2026-12-27
author: devin
status: draft
tags: [simulation, agents, tinytroupe, decision-models, blackbox, deez, cost-analysis]
---

# Lite Simulation Agents — Feasibility & Architecture Analysis

**Date:** 2026-12-27
**Scope:** Three codebases under review — (1) Microsoft TinyTroupe v0.7.0 as a template for a Ruby "lite" simulation-agents app, (2) the DEEZ decision-model prompt experiments and their recorded results, (3) BLKBOX v0.9.9 as a candidate runtime platform.
**Question driving this review:** the TinyTroupe-style app was shelved because LLM costs were prohibitive. How much of it can be offloaded to decision models and other techniques — and what's left that genuinely needs a chat LLM?

---

## 1. Executive Summary

**The cost math has fundamentally changed.** The shelved design assumed a TinyTroupe-like architecture where every agent decision and every quality check is a chat-LLM call — realistically 2–6 calls per agent per step, so ~10 agents × 100 steps ≈ 1,000–6,000 calls per run. At even cheap-chat prices ($0.002–0.005/call) that's $2–30 per run, and 10–50× that on frontier models. That killed the project.

The DEEZ experiments have since proven that a large class of agent cognition is expressible as **typed decision questions** answered by OpenRouter "decision models" (typesafe/jev, cloudflare/clef, liquid/d1.3, perplexity deciders, etc.) at **~$0.000007–0.0002 per call** — 100–1000× cheaper, with measured latencies of 225–315ms, and several models free. Decision models don't generate prose — they return calibrated probabilities and typed answers — but the *decision-making* parts of a sim agent (what action, whether to act, who's the target, is this output good enough, should I escalate) are exactly that.

**Verdict: a TinyTroupe-inspired lite-sim is now feasible at near-zero marginal cost**, provided it's designed as a *tiered cognition* system rather than a TinyTroupe clone:

- **Tier 0 — deterministic rules** (free): sim mechanics, schedules, needs decay, explicit-pattern behaviors. `decision_agent` (pure-Ruby DMN, vendored in DEEZ) and plain Ruby systems.
- **Tier 1 — decision models** (~$0.00001–0.0002/call): action selection (`choice`), act/rest gating (`noul`), target selection (`choice`), quality scoring (`score`), memory relevance triage (`noul`), intervention preconditions (`predicate`).
- **Tier 2 — cheap/free chat** (nemotron/gemma `:free`, deepseek cheap): persona-voiced utterances, memory summaries — the only tier that *generates* text.
- **Tier 3 — strong LLM**: rare escalations — ensemble disagreement (E3), low-confidence gates (E2/E5), novel/high-stakes moments, narrative steering.

Recommended path: **don't port TinyTroupe** — extract ~10 of its architectural patterns into a small Ruby core (~3–5K lines), use BLKBOX as the platform *after* a boot-verification + dependency-repair milestone, and rewrite the shelved spec around the decision-model tier rather than "LLM vs scripted" duality.

---

## 2. TinyTroupe — Review as Template

Source: `PETRI/tinytroupe-deep-dive-analysis.md` (thorough, still accurate against `PETRI/TinyTroupe-main/`, v0.7.0).

### 2.1 What TinyTroupe actually is

An LLM-powered **people-simulation** framework: `TinyPerson` agents (persona + dual memory + mental faculties + quality-checked action generation) inside `TinyWorld` environments (step loop, action routing, interventions), wrapped in a `Simulation`/`Transaction` layer that makes runs deterministic and cacheable. Supporting pillars: population factories, results extraction, A/B experimentation, steering, empirical validation.

Its design goal — *psychologically plausible humans for market research* — is both its strength and its mismatch for us. We want "lite" simulation games, not validated human simulacra.

### 2.2 Why it was unaffordable

Every cognitive step is a chat completion, and the per-call prompts are heavy:

- `tiny_person.v2.mustache` is a ~300-line system prompt; persona + memory windows + stimuli get appended per call. Realistically 2–6K tokens in per `act()`.
- `ENABLE_MEMORY_CONSOLIDATION=True` and `ENABLE_CONTINUOUS_CONTEXTUAL_SEMANTIC_MEMORY_RETRIEVAL=True` add LLM + embedding calls on top (config.ini defaults).
- Quality checks exist but ship **disabled** (`ENABLE_QUALITY_CHECKS=False`) — each check is a `Proposition` LLM call; enabling all five would ~5× the per-step cost. The defaults themselves are an admission that the quality layer is unaffordable.

### 2.3 Patterns worth taking (ranked for a lite port)

| Pattern | Why it matters for lite-sim |
|---|---|
| **Stimulus/response split** (`listen()`/`act()`) | Clean agent I/O boundary; maps directly onto a decision-question pipeline — "given stimuli, choose next action" |
| **Mental faculties** | Plugin units that contribute action definitions + constraints to the prompt → in our port, they define the *action catalog* that a `choice` question picks over. Composable = per-scenario capability sets |
| **Episodic + semantic memory split** | Episodic (fixed prefix + lookback window) is cheap and deterministic — keep. Semantic (vector index) is the expensive part — optional/downgrade for lite |
| **Interventions** (steering) | Precondition → effect. Precondition eval is a `noul`/`predicate` question in the offload design |
| **`Proposition` eval** (0–9 scoring) | LLM-as-judge — ports directly to `score` questions at ~$0.00001 |
| **Transactional caching** (`control.py`) | Cache-hit replays whole simulation state. Conceptually valuable; in Ruby/event-sourced world, event replay + LLM response cache (snazzy `cache_writer`, `Deez::Cache`) covers most of it without full state snapshots |
| **Population factory** | Persona generation is a one-time, cacheable cost — fine to keep generative |
| **`@llm` semantic functions / `LLMChat`** | DEEZ signatures/modules already provide this in Ruby, better |
| **Multi-action turns ending in DONE** | Good shape for "act until done"; the DONE gate itself is a `noul` |
| **Serialization registry** | Standard JSON persistence — modest value, easy in Ruby |

### 2.4 What to leave behind

- **Full cognitive-fidelity modeling** (goals/context/attention/emotions updated by LLM every turn). For lite games: keep them as *state fields* updated by rules + occasional `score` questions, not chat calls.
- **Pydantic-forced output schemas per call** — decision questions *are* typed output; keep schemas at the question level.
- **LLaMa-Index RAG grounding** — heavy dep; for lite sims use keyword/embedding-lite retrieval or skip entirely.
- **LLM quality-check pipeline as designed** — re-implement with `score`/`noul` questions only where it earns its cost (spot checks, not per-action).
- **The Python ecosystem dependencies** (pandas/scipy/llama-index/jupyter). Statistical testing → plain Ruby or `decision_agent`-adjacent code; dashboards → BLKBOX Phlex.

### 2.5 Bottom line on TinyTroupe

Treat it as a **reference architecture**, not a port target. Its best ideas (stimulus/response, faculties, episodic memory, interventions, propositions, transactional determinism) are ~80% portable to a 3–5K-line Ruby core. Its cost model is the anti-goal — and the DEEZ experiments have already proven the replacement layer.

---

## 3. DEEZ Decision-Model Experiments — Review

Sources: `DEEZ/experiments/e*.rb`, `DEEZ/docs/EXPERIMENTS.md`, `DEEZ/db/deez_development.db` (408 logged decision calls + 283 evaluations), `DEEZ/lib/deez/modules/decide.rb`, `DEEZ/lib/deez/models/snazzy_decisions.rb`.

### 3.1 What decision models are (as established by the experiments)

OpenRouter "System One" models reachable via `POST /api/v1/decisions`: they take an application `state` (hash/text; multimodal content-parts on some models) plus typed `questions`, and return typed answers with calibrated probabilities. **No text generation** — they compress judgment into numbers/picks.

- **17 question types**: `noul`, `predicate`, `choice`, `multi_choice`, `score`, `box`, `extract_text/number/date/time/datetime/duration/estimate`, `multi_extract_*`, `extract_forecast`.
- **13+ models capability-probed** (E16, persisted to `models.question_types`): most support noul/predicate/choice/score; `typesafe/jev-1.16` uniquely adds `box`; `pplx-decider-v1.3:free` uniquely adds extract_text/multi_extract_text; `clef-omni`/`gemini-decision-2`/`heygen-decision-1`/`jev` take image/audio state.
- **Measured economics** (408 logged calls): jev avg **$0.000013/call** (145K input tokens for $0.0031 total), clef-2 ~$0.0002, d1.3/guardian/subq-snap ~$0.000002, pplx-decider **free**. Latency 225–315ms median; pplx-free ~795ms. E21 ran ~280 calls for **$0.00185 total**.
- Chat dev chain also cheap: `nvidia/nemotron-3-ultra-550b-a55b:free` primary + `~deepseek/deepseek-pro-latest` backup via SNAZZY failover (proved itself live when ultra 404'd).

### 3.2 Proven capabilities (experiment verdicts)

| Evidence | Finding | Sim-agents relevance |
|---|---|---|
| **E2** | Confidence-gated escalation: high-p decision answers agree with chat LLM ~always | The core cost lever — escalate only the uncertain slice |
| **E3** | Ensemble of cheap deciders fixed jev's miss — errors are independent | Majority-vote tier for important decisions, still ~free |
| **E4** | Label audit caught 2/2 planted mislabels, 0 false positives | Data-quality gate for scenario/persona corpora |
| **E5** | noul p is calibrated: clear cases at extremes, ambiguous cluster mid-band | p∈[0.4,0.6] = reliable "uncertain → escalate" trigger |
| **E12** | NL → tool routing 10/10, calibration mirrors ambiguity | Request/intent routing for player commands + agent stimuli |
| **E13** | "Will it compile" 10/10 vs real parser | Cheap pre-flight gates on generated artifacts/code |
| **E14** | Per-tool noul masks dangerous tools 100% (~$0.00006/task) | Dynamic action-space masking per agent per context — the mental-faculty mask |
| **E15** | Signature → GraphQL schema → live decide call works | Auto-generated typed API surface for sim services |
| **E17/E11** | Image suit classification 12/12; audio genre via clef-omni $0.0004/clip | Multimodal state works if games want visual/audio judgment |
| **E18** | Rules 6/8 vs jev 6/8 with *complementary* misses | Tier-0 rules + tier-1 noul hybrid chains are the right shape |
| **E19/E23–25** | Dossier judgments 4/4; canonical-pick needed *relational/measured* state to be right | Decision quality tracks state quality — dossier design matters; also directly useful for the library-organization effort |
| **E20** | `score` ranks plausibly vs human read | Quality grading of generated content/artifacts |
| **E21** | 6-model matrix: free deciders *matched* jev (27/30 vs 26/30) | Free-tier ensemble is viable, not just a fallback |

### 3.3 What exists vs. what's still just proven-but-unbuilt

**In the library now:**
- `Deez::Decide` — signature-driven module compiling outputs → questions; probability capture; persistence logging. Specced (`spec/deez/modules/decide_spec.rb`).
- `Deez::Models::SnazzyDecisions` — adapter over SNAZZY's `/decisions` endpoint.
- Persistence: `experiments`, `decision_calls`, `evaluations`, `models` tables — per-call cost/latency/answers all recorded. This observability layer is a real asset for a sim platform.

**Proven in experiments, not yet library code** (the build list):
- `DecideEnsemble` — parallel decide + vote (E3)
- `min_probability:` / `fallback:` escalation gate on Decide (E2)
- `Dataset#audit!` label auditing (E4)
- Multimodal `parts:` state convention for Decide signatures (E11/E17 used raw client calls)
- Respan per-model state adapter (state shape differs)
- Scenario→model selector (E22 — E21 matrix is its training data)
- `Decide`-inside-ReAct step gating (E10)

### 3.4 Bottom line on the experiments

Strong, honest, well-instrumented work — findings include failures (E23/24 ensemble fooled by cosmetic mtimes, nemotron-decision-8b:free degraded server-side). The technique isn't theoretical: **the cheap tier already demonstrably matches the paid tier on routine decisions**, and the abstention/escalation machinery has been validated end-to-end.

---

## 4. BLKBOX — Platform Review

Sources: `BLKBOX_ANALYSIS.md`, `BLKBOX_SIM_PLATFORM_SPEC.md` (v0.2.0), `HANDOFF.md`, `PUNCHLIST.md`, code scan of `lib/blackbox/`, `plugins/`, Gemfile, git state.

### 4.1 What blackbox actually has

A Rails engine gem (v0.9.9) — "event-sourced AI coding agent framework" — containing:

- **EventBus** — in-memory pub/sub with glob patterns + replay (`lib/blackbox/event_bus.rb`)
- **Session layer** — event-sourced sessions, messages, parts
- **Workspace + Permissions** — sandboxed FS with glob ACL
- **Middleware DSL** — composable processing layers
- **Agent::Base / Actor adapters** (Chi, Guise, BigRig) — lifecycle + tool + LLM agent base
- **Wired** — the behavioral runtime: 6 clock types, 10 layers (environmental pressure, collective influence…), 7 dimensions, 8 interaction types, 14 representations, 3 engines incl. TickHandler. **This is already a simulation-mechanics engine in spirit.**
- **Work** — orchestration: workgroups, workstations, 11 routers, 14 interfaces, 12 interactions, 7 spaces
- **Components** — lazy registry: 10 tools, 14 prompts, 8 providers, 6 routers, 6 endpoints, 15 capabilities, 5 engines, MCP client+server
- **Plugin system** — manifest DSL (`add_interaction`/`add_tool`/`add_agent`/`add_behavior`/`dashboard`) + **four working game plugins**: Crownfall (RTS territory/diplomacy with persona'd agents — warmonger, turtle, economist…), VaultRace, Poker, Vybz
- **Leashed bridge** — governance gates, audit, cost tracking
- **Phlex dashboard + ActionCable/SSE** — real-time web UI

That's a legitimately good substrate: the Crownfall plugin proves the "game on top of the agent runtime" pattern works, and Wired's clocks/layers/interactions are 70% of a sim-mechanics engine already.

### 4.2 State of the code (the honest part)

- **Mid-reorganization, never load-verified.** HANDOFF.md (2026-08-17): the 211-file AST namespace rewrite (`Wired::*`→`Blackbox::Wired::*` etc.) was applied mechanically but the engine was never booted. Structural issues likely.
- **Punchlist has real criticals:** `namespace_fixer.rb` executes code at require-time (will crash on load); `WiredEvent` table-name mismatch (`events` vs `wired_events`); broken `Work::Session` associations; `Workgroup` has ~6 broken methods; missing `Flow::Step`/`Flow::Execution` models.
- **Dependency rot:** undeclared deps (`dry-initializer`, `dry-configurable`, `fast_mcp`, `dynamic_mcp`, `sublayer`, `jsonb_accessor`); gemspec missing all the in-house gems; Gemfile points at stale paths — notably **`llm_kit` (absorbed into SNAZZY per E19)** and `leashed → LIBS/LEASHED2`.
- **Uncommitted drift:** spec addendum + ~20 modified files sitting in the working tree since August.
- Spec's `prj/` reference projects (crush_ecs, belts, simcity clone) **aren't in this copy** — they live at `/home/scott/projects/2026/PRJ/KIT/PLC_KIT/lib/crush_ecs`, `/home/scott/projects/2026/LIBS/BLACKBOX/prj/`, `/home/scott/projects/2026/PRJ/HQ/STACK/MID/simcity-threejs-clone-main`.

### 4.3 The shelved spec — what holds up, what doesn't

`BLKBOX_SIM_PLATFORM_SPEC.md` (v0.2.0, 2026-08-28 — written and shelved same day; commit `fb60738 "SIMBOX SYMBOX, SYMPL, WHATEVATHEFOOKBOX"`). Implementation never started: no `lib/blackbox/crush/`, no GameLoop/RoundManager/Prefab/Scene.

**Still right:**
- Crush ECS as the entity/systems foundation (it's functional Ruby with specs; for lite games it's adequate and swappable)
- Wired as the sim-mechanics layer (clocks/layers/dimensions/interactions map cleanly)
- Event-sourced state → save/replay/branch — matches TinyTroupe's transactional-determinism goal
- Leashed for rules + **token budget per agent/turn** — exactly the governor a tiered-cognition system needs
- Phlex-first rendering, decoupled frontend
- Plugin manifests as the scenario/mod mechanism

**Needs rewriting:**
- **The LLM strategy.** The spec's dual-nature agent ("LLM for strategic, scripted for routine") predates decision models. The right design is a *4-tier* cognition ladder (rules → decide → cheap chat → strong chat) with confidence-gated escalation, budgeted by Leashed. This is the spec's single biggest stale assumption — it's what makes "LLM-native agents" cheap enough to be first-class rather than rationed.
- **Multiplayer topology.** Each-player-hosts-a-Rails-server + central tick server is a big lift with dubious payoff for lite games. Descope to single-process sessions for v1; the event-sourced design keeps federation possible later.
- **Phased plan is stale.** Phase 1 (Crush integration) is still the right start but must be preceded by a "make it boot" milestone (punchlist criticals + dep repair). The spec's phase estimates assumed a working engine.
- **Scenario generation via DEEZ** stays, but gains the Decide tier (structured game-def questions, not just generative).
- Missing from the spec entirely: **agent cognition model** (persona/memory/stimulus-response — the TinyTroupe-shaped layer), **extraction/reporting**, **intervention/steering**, **population factory**. The spec covers the game shell, not the agent brains. The two documents are complementary halves of one platform.

### 4.4 Gap list — blackbox vs. a working lite-sim platform

| Need | Status |
|---|---|
| Bootable engine | ❌ unverified, likely broken (punchlist) |
| Tick loop / round manager | ❌ never built (spec Phase 1) |
| ECS / entity model | ❌ crush_ecs exists elsewhere, never integrated — and arguably optional for lite games |
| Agent cognition (persona, memory, stimulus/response) | ❌ absent — this is the TinyTroupe-shaped piece |
| Decision-model tier | ❌ absent — lives in DEEZ (`Deez::Decide`), needs wiring in |
| Event bus / pub-sub | ✅ exists, works |
| Event-sourced persistence + replay | ⚠️ exists, has the `wired_events`/`events` table bug |
| Plugin/scenario system | ✅ exists, proven by 4 game plugins |
| Sim mechanics runtime | ✅ Wired exists; ⚠️ unverified post-rewrite |
| Governance/budgets | ✅ Leashed bridge exists |
| Dashboard/UI | ✅ Phlex + ActionCable exists |
| LLM providers | ⚠️ savvy_openrouter provider — stale (snazzy now); ollama + ruby_llm present |

---

## 5. Synthesis — How Much Can Be Offloaded?

### 5.1 The key decomposition

TinyTroupe conflates two things in one chat call: **judgment** (what to do, whether to act, is this good) and **expression** (the actual words). Judgment compresses to typed questions; expression is the only part requiring generative models — and most sim utterances are mundane enough for free-tier chat or templates.

### 5.2 Offload map (summary — full table in `SIM_AGENTS_OFFLOAD_MAP.md`)

| TinyTroupe call site | Offload target | Question type | Evidence |
|---|---|---|---|
| Action-type selection (TALK/THINK/DONE/…) | Decision model | `choice` over action catalog | E12 routing, E14 masking |
| "Should I act this turn?" / DONE gate | Decision model or rule | `noul` | E5 calibration |
| Target/agent selection | Decision model | `choice` | E12 |
| Cognitive-state updates (attention/emotion) | Rules + occasional | `score`/`noul` | E20 |
| Memory relevance triage | Decision model | `noul` per candidate (batch) | E14-style per-item masking |
| Action quality checks (Propositions) | Decision model | `score` 0–9 | E20, E4 |
| Intervention preconditions | Decision model | `predicate`/`noul` | E5 |
| Extraction to typed fields | Decision model | `extract_*`/`choice` | E1, pplx extract support |
| Normalization to categories | Decision model | `choice` | E12 |
| **TALK/THINK content** | **Cheap chat or template** | — | only truly generative part |
| Persona/factory generation | Chat (one-time, cached) | — | amortized to ~$0 |
| Story/steering narratives | Strong chat (rare) | — | high-value, low frequency |
| Validation vs. empirical data | Decision + stats | `score`/noul | E20 |

### 5.3 Cost model — naive vs. tiered

Scenario: 10 agents, 100 steps, ~1 act decision + content each step.

| Approach | Calls | Est. cost/run |
|---|---|---|
| TinyTroupe-naive (cheap chat model) | ~2,000 chat (act + 1 check avg) | ~$4–10 |
| TinyTroupe-naive (frontier) | same | ~$40–300 |
| Tiered: rules + decide + free chat | ~1,000 decide @~$1.3e-5 + ~1,000 free-chat + ~50 escalations | **~$0.05–0.50** |
| Tiered + paid floor | same shape, some paid deciders | ~$0.50–2 |

**~50–500× cheaper**, and the free-model tiers (pplx-decider, nemotron, gemma) make much of it literally $0. Caching (API response + event replay) drops reruns to ~$0 for deterministic sections.

### 5.4 Techniques beyond decision models

- **Event-driven activation** — agents sleep until a stimulus targets them; don't `act()` every agent every tick (TinyTroupe runs all agents every step).
- **Attention radius** — only agents near an event/decision get cognition; distant agents get rule-driven drift.
- **Batching in one call** — multiple questions per `/decisions` call (E21 did multi-question states).
- **Ensemble only on disagreement** — run one decider; when p is mid-band (E5) or stakes are high, ballot 3 models (E3).
- **Rules-first short-circuit** — E18's pattern: DMN rules answer explicit cases free; noul only on no-match.
- **Confidence-gated escalation** — E2's pattern, the central mechanism.
- **LLM response caching** — snazzy `cache_writer` + `Deez::Cache` + deterministic seeds (TinyTroupe's `FIXED_TEST_DATETIME` pattern) for reruns/tests.
- **Template/canned utterances** — background NPCs don't need generated prose; template pools voiced by persona traits suffice for ambient dialogue.

---

## 6. Recommendations

### 6.1 Build order

1. **Verify blackbox boots.** Fix punchlist criticals (P-001 load-time execution, P-002 table mismatch, broken Work models), repair deps (drop `llm_kit` → snazzy; `savvy_openrouter` → snazzy; declare or remove dry-*/fast_mcp/sublayer). Until `require 'blackbox'` runs clean, everything else is speculation.
2. **Extract the "lite TinyTroupe" core** as a small standalone lib first (persona + episodic memory + stimulus/response + Decide-driven action pipeline). Keep it Rails-agnostic; blackbox is the host, not the foundation.
3. **Build the unbuilt Decide features** in DEEZ: `DecideEnsemble`, `min_probability:`/`fallback:` escalation, `parts:` multimodal state. These are the lib-level versions of E2/E3.
4. **Thin sim loop**: a simple tick engine + entity state (defer or skip Crush ECS — for lite games, entity state hashes + systems may be enough; ECS earns its complexity at scale).
5. **Rewrite the spec** (v0.3.0): re-scope multiplayer out of v1, add the cognition layer + decision-model tier, add boot-verification milestone 0.
6. **Leashed budget gates** from day one: per-agent-per-turn token/decide budgets with scripted fallback.

### 6.2 Design principles for the port

- Persona = data, not prompt surgery. Persona traits → state fields + voice hints for the chat tier.
- Every cognitive call returns a probability — treat p as a first-class signal (abstain/escalate), not just output.
- Log everything through the DEEZ persistence pattern (decision_calls + evaluations). The sim platform gets observability for free.
- Favor `choice` over `extract_*` — choice is supported on every probed model; extract support is rare.
- Stimulus routing via EventBus glob patterns (already built).

### 6.3 Risks / open questions

- **Blackbox might not boot at all** — the verification milestone is gating; budget time for namespace-rewrite fallout.
- **Decision-model supply risk** — free tiers degrade (nemotron-8b already did); keep jev/clef as paid primaries (still ~free at these prices) and use the model matrix (E21) for failover.
- **Decision quality ceiling** — relational judgment needs relational state (E23–25 lesson: feed measured deltas, not raw metadata). Agent-state dossier design is the real engineering work.
- **Utterance quality on free chat** — nemotron/gemma persona voicing is unproven for character quality; worst case, template pools + rare strong-LLM lines.
- **Wired's fitness as sim-mechanics** — conceptually right, unverified in practice post-rewrite.

---

## 7. Suggested immediate next steps

1. `cd blackbox && bundle exec ruby -e "require 'blackbox'"` — confirm/deny bootability. That answer drives everything else.
2. Prototype the Decide-driven agent loop in DEEZ experiments first (e26-style script): one agent, stimulus → `choice` action → template/cheap utterance → memory append. ~50 lines, proves the tier pipeline end-to-end before building the real core.
3. Draft spec v0.3.0 re-scoping decisions to review with you before any implementation.

---

*Report generated from live code + database inspection: `PETRI/tinytroupe-deep-dive-analysis.md` + `TinyTroupe-main` source; `DEEZ/experiments/*` + `docs/EXPERIMENTS.md` + `db/deez_development.db` (408 decision_calls, 283 evaluations, 13 capability-mapped models); `blackbox/` (spec, punchlist, handoff, lib/plugins scan, git state).*
