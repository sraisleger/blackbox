# rcaid App Analysis — "TerrorGate"

**Date:** 2026-12-27 · Review of the game skeleton inside the rcaid host app.

## What it actually is

An **interrogation/investigation game**: interview suspects, identify the terrorist leader ("The Ascended Path") before time runs out. `GameTemplate` defines lore/victory+loss conditions/difficulty; `GameSession` is a run with live `metrics` (pressure/time/score/aggression) and `current_phase`; `SessionEntity` instances are suspects/locations cloned from `EntityTemplate`s that carry **`ai_system_prompt` + `knowledge_base` + `personality_traits`** — it was designed for LLM-driven NPCs from day one.

## How complete it is — ~80%, missing one critical layer

| Layer | Status |
|---|---|
| Models (14) | ✅ complete — template/session/entity/interaction/investigation/collectible/save_state/player_note |
| Services (4) | ✅ `GameSessionService` (creates sessions from templates), `InteractionService`, `MetricsService`, `EventService` — ~391 lines, coherent |
| Jobs (2) | ✅ `AIResponseJob` (turbo-stream broadcast + fallback rescue), `InvestigationJob`, `EventTriggerJob` |
| Controllers | ✅ sessions (create/save/load/abandon), interactions (turbo_stream chat), investigations |
| Views (Phlex) | ✅ `GameTemplates::Index`, `Game::Show`, interview_screen (256), investigation_canvas (234), intro_screen — real components, not stubs |
| Seeds | ✅ full TerrorGate template w/ persona'd suspects (Marcus Chen et al.) |
| **AI layer** | ❌ **`AI::ConversationalService` and `AI::AnalystService` don't exist** — `InteractionService` instantiates them; nothing defines them |

## The verdict: closer than you thought

The skeleton is **one missing namespace from playable**. `AI::ConversationalService` needs: `generate_response(player_message:, action_used:, conversation_history:)` → `{response, emotion, truthfulness, biofeedback}`. `AI::AnalystService` needs: `suggest_techniques(entity:, conversation_history:)` → `{suggestions}`. Everything downstream (trust_score mutation, metric deltas, turbo broadcasts) is already wired.

## Why this matters for the platform

1. **It's already a decision-model-shaped game.** `truthfulness` (score), `emotion` (choice), `suggest_techniques` (choice/ranked) are *exactly* the typed-judgment contract — a DEEZ `Decide` call per output class, near-free. The `response` text is the only chat-model need.
2. **EntityTemplate's `ai_system_prompt`/`knowledge_base`/`personality_traits` is a lightweight persona schema** — a couple fields shy of `Wired::Profile`. TerrorGate entities could be `Wired::Agent`s with a Profile and get dimensions/behavior-stacks/representations for free.
3. **COGITO fits the interrogation loop**: `Judgment{position,confidence}` = suspect truthfulness estimate; `uncertain?` (0.3–0.7 band) = "can't read this suspect yet" → player gets an honest "inconclusive" instead of a hallucinated biofeedback bar.
4. It's the best **living example of the intended architecture**: tiered cognition (rules for metrics, decision models for judgment, chat for voice), event-driven UI updates, save/load snapshots.

## Recommendation

**Don't delete — complete it.** It's simultaneously (a) a playable demo with ~2 missing classes, (b) the reference implementation for the sim platform's agent+cognition pattern, and (c) the natural first "game plugin" proving the engine concepts end-to-end. Cost to playable: implement `AI::ConversationalService` + `AI::AnalystService` (~150 lines on top of snazzy/decision calls), seed, run.

Reusable parts even if the game itself gets shelved later: `metrics` pressure-system, `save_states` snapshot/restore, entity-unlock progression (`locked→unlocked→interacted→resolved`), the InterviewScreen + biofeedback panel views.
