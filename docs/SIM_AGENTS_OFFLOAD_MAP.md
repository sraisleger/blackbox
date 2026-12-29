---
type: reference
name: sim-agents-offload-map
description: Detailed offload map — every TinyTroupe LLM call site mapped to decision-model / rules / chat-tier replacements with evidence and cost estimates
date: 2026-12-27
author: devin
status: draft
tags: [decision-models, offload, tinytroupe, deez, architecture, cost]
companion: SIM_AGENTS_REPORT.md
---

# Offload Map — TinyTroupe Call Sites → Decision Models, Rules, Chat Tiers

Companion to `SIM_AGENTS_REPORT.md`. Maps every place TinyTroupe spends LLM money to a concrete replacement in a Ruby lite-sim port, with the DEEZ experiment evidence backing each move.

## Cost reference (measured, `deez_development.db`, 398 calls)

| Tier | Typical call | Measured cost | Latency |
|---|---|---|---|
| Rules (decision_agent DMN / plain Ruby) | — | $0 | <1ms |
| Decision model (jev-1.16) | state ~360 tok + typed questions | ~$0.000013 | ~224ms |
| Decision model (clef-2) | same | ~$0.0002 | ~304ms |
| Decision model (d1.3, guardian, subq-snap) | same | ~$0.000002 | ~270–315ms |
| Decision model (pplx-decider :free) | same | $0.00 | ~795ms |
| Multimodal (clef-omni, 4.5MB audio) | state parts | ~$0.0004 | — |
| Cheap chat (nemotron :free / deepseek) | ~2–6K tok prompt | $0–0.0002 | 1–4s |
| Strong chat (frontier) | ~2–6K tok prompt | $0.002–0.05 | 2–10s |

Decision-model question types (17): `noul`, `predicate`, `choice`, `multi_choice`, `score`, `box` (jev only), `extract_*` family (rare support — prefer `choice`).

---

## A. Per-step agent cognition (the hot path)

This is where TinyTroupe burns nearly all its money — every agent, every step. Design goal: **a routine step should cost ≤ 2 decision calls and 0 chat calls.**

| TinyTroupe mechanism | Cost today | Offload | Notes |
|---|---|---|---|
| `ActionGenerator` — generate tentative action | 1 chat call/agent/step | `choice` over the scenario's action catalog (`{move, gather, talk, trade, rest, done, …}`) | E12/E14 prove NL-state → pick; catalog is per-scenario like faculties |
| Multi-action sequence until DONE | same call, more tokens | loop: `noul` "anything else worth doing?" after each action | p≈0.5 = "maybe" → take one more or stop; E5 |
| Target selection (who to talk to / act on) | inside the call | `choice` over `accessible_agents` + "nobody" | include persona-relevant relations in state |
| Stimulus→relevance ("does this concern me?") | implicit in call | `noul` per incoming stimulus, or rules (proximity/mention) | event-driven activation — skip cognition entirely on irrelevant stimuli |
| Cognitive-state update (goals/context/attention/emotions) | inside every call | Rules for decay/drift; `score` questions only on state transitions that matter | keep as data fields; don't re-derive each turn |
| Memory relevance (retrieve_relevant) | embedding + in-context scan | `noul` "relevant to current intent?" per candidate episode (batch in one call — multiple questions per request) | E14's per-tool masking pattern applied per-memory |
| `RECALL_WITH_FULL_SCAN` | batch LLM extraction | same `noul` batch over episodic buffer; reserve full scan for escalations | |
| Memory consolidation (episode → summary) | chat call per episode (10–15 stimuli) | cheap-chat summary on episode commit, or defer to end-of-scene batch | background job, not on the hot path |
| Persona adherence check | Proposition call (disabled by default!) | `score` question, sampled (e.g. 1-in-10 actions or on novel action types only) | E20 score ranking is plausible; spot-check not per-action |
| Self-consistency/fluency/suitability checks | Proposition calls (disabled) | skip for lite; `noul` only for safety-relevant constraints | |
| Repetition/similarity guard | `textdistance` (already deterministic) | keep — Ruby `text` gem or simple shingle Jaccard | already free |
| Regeneration on failed check | +1 chat call per retry | re-ask the `choice` with the rejected option removed (cheap) | |
| `REACH_OUT` routing | inside call | `choice` + relation-graph rules (TinySocialNetwork-style ACL is deterministic anyway) | |
| `CONSULT`/document access | RAG + call | skip for lite, or `choice` over a small doc index | llama-index dep not worth it |

**Per-step budget target:** ~1 `choice` (+ occasional `noul`) ≈ **$0.00001–0.00002** vs. ~$0.002–0.05 chat. Only actions whose *content* is text (TALK/THINK/narrate) proceed to a generation tier — and TALK is itself a `choice` the agent may rarely make.

## B. Utterance generation (the only truly generative tier)

| TinyTroupe mechanism | Offload |
|---|---|
| TALK content (persona-voiced dialogue) | Template pool voiced by persona traits for ambient NPCs; cheap chat (nemotron :free/deepseek) for focal agents; strong chat only for player-facing or pivotal lines |
| THINK content | same — or skip generating think-text for background agents entirely (it's mostly flavor) |
| Persona `style` enforcement | prompt-side, not a separate call |

Quality lever: ensemble the *decision* (which line/intent) cheaply, spend chat tokens once on the chosen line. Never ensemble the generation.

## C. Simulation control & steering

| TinyTroupe mechanism | Offload |
|---|---|
| `Intervention` textual preconditions | `predicate`/`noul` against serialized sim state | E5 |
| `Intervention` functional preconditions | already deterministic | keep |
| `TinyStory` narrative start/continuation | strong chat — rare by design (scene beats, not per-step) | |
| Simulation checkpoint / deterministic replay | event sourcing (blackbox WiredEvent — fix the table bug) + snazzy `cache_writer` + seeded RNG | replaces transactional state-snapshot cache; lighter, fits Ruby |
| `FIXED_TEST_DATETIME` cache-key stability | same trick — freeze sim clock in tests | free |

## D. Population & content generation (amortized, one-time)

| TinyTroupe mechanism | Offload |
|---|---|
| `TinyPersonFactory` persona generation | chat call once per persona — cacheable, amortized to ~$0 across runs; `score` self-check optional |
| Demographic sampling plan | one `choice`/`score` planning call or plain rules |
| Persona dedup/uniqueness | deterministic similarity on mini-bios | |
| `Normalizer` (free text → canonical categories) | `choice` over canonical set | E12 |
| `ResultsExtractor` structured fields | `extract_*` where supported (pplx-free) else `choice`/cheap-chat JSON | E1 |
| `ResultsReducer` | already rule-based | keep |
| `ResultsReporter` | cheap/strong chat — per-report, not per-step | |

## E. Validation & evaluation

| TinyTroupe mechanism | Offload |
|---|---|
| `Proposition` boolean eval | `noul` | E5 — calibrated, abstention built-in |
| `Proposition.compute_score` (0–9) | `score` with criteria anchors | E20 |
| `StatisticalTester` | already deterministic (t-test, Mann-Whitney, etc.) — small Ruby port or `decision_agent` has stats-ish helpers | free |
| `SimulationExperimentEmpiricalValidator` | decision `score`/`noul` for semantic proximity + Ruby stats | E20/E4 |
| Label/trainset auditing (ours, not TT's) | `noul` per row — E4's `Dataset#audit!` | |

## F. Platform plumbing (non-cognitive)

| Need | Solution |
|---|---|
| Per-agent action-space masking | E14 pattern — per-action `noul` or relation/rules ACL (~$0.00006/agent-step worst case) |
| Player NL command → intent | E12 pattern — `choice` over command catalog |
| Generated-artifact pre-flight | E13 pattern — `noul` "will this parse/run?" before executing |
| Scenario→model routing | E21 matrix + E22 selector — per (task, model) accuracy×cost table already logged |
| LLM failover | SNAZZY router (proved itself live) + decision-model roster |
| Observability | DEEZ persistence (decision_calls + evaluations) wired into sim session |

---

## The tiered-cognition contract

```
stimulus arrives
  → rules match? (T0, $0)                     → act, done
  → Decide choice over action catalog (T1)    → p ≥ 0.85? act
  → p in [0.4,0.85]?                          → ensemble 3 deciders (E3)
  → ensemble split or p < 0.4?                → escalate cheap chat (T2)
  → stakes:high or still unresolved?          → strong chat (T3)
  → action needs text?                        → T2 (or T3 if pivotal)
```

Every tier emits probabilities into `decision_calls` — the sim platform gets per-decision telemetry (cost, latency, confidence) for free, which is also the tuning data for where to set thresholds.

## Lib build list (DEEZ, from experiment findings)

1. `Deez::DecideEnsemble` — parallel decide + majority vote + disagreement detection (E3)
2. `Decide#min_probability:` + `fallback:` — the E2 escalation gate as API
3. `Decide` multimodal `parts:` state convention (E11/E17 did raw client calls)
4. `Dataset#audit!` (E4)
5. Per-model state adapters (respan shape) + capability lookup from `models.question_types` (E16)
6. `Decide` inside ReAct/loop step-gating (E10)
