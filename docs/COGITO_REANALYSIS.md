---
type: report
name: cogito-crush-dopler-reanalysis
description: Reanalysis of COGITO (decision-model readiness), crush_ecs (port viability), and DOPLER-BLKBX (blackbox fallback) — verified against live test runs
date: 2026-12-27
author: devin
status: draft
tags: [cogito, decision-models, crush_ecs, dopler, wired, reanalysis, cost]
companion: SIM_AGENTS_REPORT.md
---

# COGITO / crush_ecs / DOPLER-BLKBX — Reanalysis

**Date:** 2026-12-27
**Context:** Follow-up to `SIM_AGENTS_REPORT.md`. Three libraries reviewed in light of the DEEZ decision-model findings (jev-class models at ~$0.000002–0.0002/call returning typed answers + calibrated probabilities). All claims verified by actually loading the code and running the test suites.

---

## 1. COGITO — Reanalysis in Light of Decision Models

**Verdict: this library was architecturally right all along — it just needed a cheap judgment backend. It is the most decision-model-native codebase in the lab.** Recommended: return to development.

### 1.1 Verified state

- **Loads clean:** `require 'cogito'` → OK (v0.9.0, Zeitwerk lazy-loads; `deez` only touched by `LlmReasoner`/`LlmLens`).
- **Suite verified:** **198 examples, 0 failures** via `bundle exec rspec` — but only after fixing two stale Gemfile paths (`LIBS/deez` → `LAB/DEEZ`, `LIBS/llm_kit` → `LIBS/LLM_KIT`; the lowercase dirs don't exist — *I made this edit, flag if unwanted*).
- **Canonical copy:** LAB/COGITO ≈ `prj/cogito_sort/cogito` ≈ `prj/cogito_sort/COGITO (1)` (lib-identical; `prj/cogito_sort/cogito` has a stray `lib/cogito/prj/`). `cogito2` is an old 0.5.5 — archive it. `BOARDROOM` is a separate Rails app.
- ~6.1K lines, well-organized: reasoner/lens/judgment core, 16 reasoners, 3 lenses, 5 collectives, 5 aggregators, 6 directors, Domain/Verdict/Events layer.

### 1.2 Why it's decision-model-native

The whole architecture is **judgments with calibrated confidence** — which is literally the decision-model output contract:

| COGITO concept | Decision-model equivalent |
|---|---|
| `Judgment.position` (`:bullish`/`:agree`/`:support`/…) | `choice` answer over a position set |
| `Judgment.confidence` (0–1, `uncertain?` = 0.3–0.7) | The returned probability — and the 0.3–0.7 band is **exactly E5's verified abstention trigger** |
| `Judgment.trace` / explainability | Already generated deterministically (principle scores + weights) — no LLM needed for "why" |
| `Lens` (principles + weights over qualitative data) | Per-principle `score`/`noul` questions — turns prose into weighted scores at ~$0.00001/principle |
| `Collective`/`Panel`/`BoardRoom` + `Aggregators` | **The E3 ensemble, generalized** — vote/weighted/confidence aggregation already built |
| `Influence` / `absorb` / `radiate` | Opinion dynamics — pure Ruby probability propagation, $0 |
| `Director#synthesize` → `Directive` (allocations/constraints) | `choice`/`score`/`multi_choice` for structured outputs; cheap chat only for rationale text |

The shelved cost problem lives in exactly **two 43-and-29-line files**: `reasoners/llm_reasoner.rb` (`Deez::ChainOfThought` — a full chat call per `reason()`) and `lenses/llm_lens.rb` (`Deez::Predict`). Everything else is already deterministic math.

### 1.3 The build that unlocks it

Two small additions make the whole library near-free to run:

```ruby
# DecideReasoner — signature outputs compile to decision questions.
# position ← choice answer, confidence ← returned probability,
# reasoning ← JudgmentTrace (deterministic) or optional cheap-chat.
class Cogito::Reasoners::DecideReasoner < Cogito::Reasoner
  def reason(observation)
    result = @decide.call(**normalize(observation).data)
    Judgment.new(
      position:   result.position,                 # choice over SIGNALS
      confidence: @decide.probabilities[:position], # calibrated p
      reasoning:  build_reasoning(...)              # trace-derived or T2 chat
    )
  end
end

# DecideLens — each principle becomes a score/noul question over the
# observation; weighted score composes identically to lambda principles.
class Cogito::Lenses::DecideLens < Cogito::Lens
  # principles: { moat_strength: "Rate the durability of this company's moat", ... }
  # → per-principle score question → weighted_score pipeline unchanged
end
```

Consequences:

1. **Personality-weighted ensembles.** A `Panel` of DecideReasoners with *different lenses* = an ensemble whose members genuinely disagree for principled reasons (different criteria in state), which is better than E3's same-question-different-model votes — diversity is the cheapest defense against correlated errors. `Judgment.aggregate` already does weighted/majority/strongest.
2. **Confidence semantics unify.** `uncertain?` (0.3–0.7) + E5's mid-band trigger = the escalation gate can live at the `Judgment` level: `uncertain?` → convene a bigger panel or escalate to chat.
3. **`reasoning:` stays free.** `JudgmentTrace` already records principle_scores + weights — `build_reasoning` generates template explanations. Real prose rationale optional via T2.
4. **Observation subtypes unblocked.** The shelved "Proposition/Concern/Deduction" subtypes map cleanly onto question types (proposition→noul, consideration→score) — the design work that stalled probably assumed chat-priced evals.
5. **Events** already guarded-emit to Vent — transcripts/replay for free where Vent is loaded.

### 1.4 Remaining gaps (honest list)

- `LlmReasoner` spec mocks Deez entirely — the integration path was never exercised live.
- Directors' `synthesize` with TechnicalAnalyst/ValuationReasoner outputs — unverified (punchlist item).
- LLM backend migration listed as pending (Deez→RubyLLM/LLMKit). Recommendation: **migrate to `Deez::Decide` instead** — it's the same deez dependency already in the Gemfile, and it converts the library's only paid surface into a near-free one. Keep `LlmReasoner` as the optional T2/T3 rationale generator.
- `string` principles in `Lens#score_string_principle` are weak (substring presence check) — DecideLens replaces them properly.
- Gemfile/Gemfile.lock hygiene: stale paths (fixed), `llm_kit` dependency is dead weight (absorbed into snazzy — can drop entirely; nothing references it in lib).

### 1.5 Fit with the sim-agents work

Not part of the sim platform per your note — but worth flagging: COGITO's Panel/Aggregator/BoardRoom is a ready-made **decision engine for high-stakes sim moments** (e.g., a faction's council deliberating strategy = a BoardRoom of persona-lensed DecideReasoners), and its `uncertain?`→escalate pattern is the same shape as the sim's tier-3 escalation. If it goes back into development, keep the APIs aligned with `Deez::Decide` so both efforts share the backend.

---

## 2. crush_ecs — Verdict: mechanical port, non-functional; fix or archive

**The spec's claim that Crush is "already functional Ruby (v0.6.0)" is false.** Verified:

- `require "crush"` fails immediately — `lib/crush.rb` uses `require "./crush/**"` (glob requires don't work in Ruby).
- `lib/crush/engine.rb` is transliterated Crystal: `@entities = Array(Crush::Entity)` class-body ivars, `Hash.new(String, Crush::Entity)` (ArgumentError), `def get_entity_by_name(name = String) = Crush::Entity | Nil` (type annotations as return expressions), `ComponentMatchingFamily(self, *components)` missing `.new`, a stray `---` mid-file, and `require "event_handler"` — a Crystal shard with no Ruby equivalent.
- **The specs are still Crystal source** — `require "spec"`, `getter`, `.should be()`, `Float64`. They were never ported; "has specs" in the spec doc is misleading.
- `crystal-to-ruby-analysis.md` already diagnosed this correctly ("syntactically valid but not semantically functional") and mapped the deps (`event_handler` → ~30-line hand-rolled emitter, or wisper/dry-events).

**Assessment:** The real logic is small (~1.1K lines; the only non-trivial piece is `ComponentMatchingFamily`'s 550-line cached-query machinery). A proper port is a day-ish of work, not weeks. But per the main report, the lite-sim platform probably doesn't need ECS at all for v1 — entity hashes + system loops are fine at ≤1K entities.

**Recommendation:** **Archive for now, with a note that the analysis doc contains the conversion recipe.** Revisit only if a scenario genuinely needs ≥1K entities/tick — at that point either finish the port properly (delete the Crystal specs, write real RSpec) or reconsider. Do not plan the sim platform around it in its current state.

---

## 3. DOPLER-BLKBX — Verdict: healthy, nearly-green; the credible blackbox fallback

**This is the sleeper finding.** While blackbox sits unverifiable post-rewrite, standalone Dopler is in much better shape:

- **Test suite runs: 258 runs, 507 assertions, 0 failures, 7 errors** — and the errors are trivial:
  - 6× same bug: `hybrid_interaction.rb` line 13 calls `transition_threshold` (method) instead of `@transition_threshold` (ivar, or `config[:transition_threshold]`). One-line fix.
  - 1× `Dopler::VERSION` uninitialized — `test_helper.rb` require_relative's lib files individually and skips `version.rb`; also one-line.
- **Testability is designed-in:** `test_helper.rb` stubs Guise/Vent/LocalBus inline and loads lib files directly — the core is provably independent of the agent libs.
- Same content as `Blackbox::Wired` minus the namespace: clocks, dimensions, engines (TickHandler, ContextualBehavior), interactions (swarm/ecosystem/hybrid/temporal/reflective), layers, representations, routing, agents (Automaton, AutonomousAgent, **SimulationAgent**), EventStore, i18n location loader.

**Caveats:**
- `lib/dopler.rb` hard-requires `guise/vent/reg/rez` (gemspec says "provided by host" — inconsistent). ALTS paths in the Gemfile: `ALTS/guise` is missing (it's at `LIBS/GUISE`); `ALTS/{vent,reg,rez}` exist. For sim use without blackbox, the test-helper stub pattern shows how to run it with just `reg`/`rez`.
- It's the *pre-namespace* codebase — no `Blackbox::` wrapper, no Rails engine. That's actually a feature for a lean sim runtime.

**Recommendation:** **Fix the two trivial bugs and keep it warm as the Plan B.** If blackbox's boot verification goes badly, Dopler + a thin sim shell (tick loop + Decide agents + SQLite event store) is a viable leaner platform — you lose the dashboard/plugin system but gain a codebase whose suite is 97% green today.

---

## 4. Updated stack picture

| Library | State | Role going forward |
|---|---|---|
| **DEEZ** | Working, proven vs live APIs | Decision-model backend (`Decide`), persistence, chat failover |
| **SNAZZY** | Working (canonical OpenRouter client) | `/decisions` + chat transport |
| **COGITO** | **Green (198/198)** | Judgment/ensemble engine — revive on `Deez::Decide` |
| **DOPLER-BLKBX** | Near-green (258 runs, 2 trivial bugs) | Sim-mechanics runtime; Plan B platform core |
| **blackbox** | Unverified, likely broken boot | Plan A platform — pending your dep work |
| **TinyTroupe** | Reference only | Pattern source, not a port target |
| **crush_ecs** | Non-functional port | Archive (conversion recipe saved) |
| **decision_agent** (vendored) | Working | Tier-0 deterministic rules |

## 5. Immediate actionable items

1. **COGITO:** add `DecideReasoner`/`DecideLens` (est. ~100 lines each + specs) — converts it from "LLM-priced" to ~free. Migrate `LlmReasoner` to optional-rationale role. Drop `llm_kit` dep.
2. **DOPLER:** one-line fix `@transition_threshold`; add `version` require to test_helper.
3. **crush_ecs:** tag/archive; note the `crystal-to-ruby-analysis.md` recipe if ever resumed.
4. **cogito_sort:** canonical = LAB/COGITO confirmed; `cogito2` (0.5.5) and the duplicate 0.9.0 copies can be archived — matches what the E23–25 canonical-pick methodology would conclude (identical libs, LAB copy has the working docs/tests layout).
