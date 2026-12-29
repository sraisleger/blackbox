# Blackbox Sim Platform — Design Inputs for Re-Spec

**Date:** 2026-12-27 — responses to design questions after successful boot in rcaid.

## 1. DEEZ + VCR + Faux for development

- **Spec suite**: `BLACKBOX_STUB_LLM=1` env flag + recorded fixtures at the `provider.chat` seam (single point, simpler than full VCR middleware). Optionally VCR gem for HTTP-level recording of both chat + decision calls.
- **Runtime guardrail**: Leashed budgets — `Leashed::Control::Gate` already gates `agent.process` on `:dispatch`. Wire a cost/call-count budget → bug loops can't spend. VCR protects tests; Leashed protects runtime. Both needed.
- **FauxRails pipeline**: DEEZ batch run → record responses → Faux templates/factories → deterministic spec fixtures → outcomes back to DEEZ for prompt revision (iterative loop; also the first real test of both libs).
- Deez lab endpoint (prompts from plaintext) = front of that loop.

## 2. Darkroom

Already mounted + serving in rcaid = the game-asset pipeline (OpenRouter + Replicate). Keep. Verify version vs LIBS copy later.

## 3. UI topology

- **Blackbox engine UI = admin/ops console** (event feed, plugin status, HITL queue, transcripts). Keep as-is for ops.
- **Player-facing UI lives in rcaid host app** — per-game routes, own view layer. Engine UIs fight asset-path/layout control anyway; game UI in host is better design.

## 4. rcaid app — do not delete

35 files, real game skeleton: `GameTemplate → GameSession` + serialized `metrics` (pressure/time/score/aggression), Investigations, Collectibles, PlayerNotes, SaveStates, SessionEntities. Machinery (metrics-driven pressure, save/load, session event log) is sim-relevant regardless of game quality. Review before deciding.

## 5. Engine vs app vs libraries

Stay an engine. Blackbox is currently **four things in one namespace**:

1. Session/agent runtime (agent, session, workspace, tool)
2. **Wired** — behavioral sim kernel (self-contained: own agent/profile/dimensions/clocks/event store/representations + activate! lifecycle)
3. Work orchestration (routers, workflows, pipelines)
4. Plugin host + dashboard

If decomposition ever happens, **Wired is the first extraction** — a library in all but name, and the only part with standalone value (`wired-rb` = agent cognition layer for Ruby). Engine limitations (can't own `/`, shared DB, copied migrations) aren't blocking anything today.

## 6. Chi/Guise/BigRig

- Verified: **no plugin uses the actor subclasses** — orphaned adapters (~888 lines incl. agent.rb).
- Guise coupling in Wired is thin: only `wired/agent.rb` (`Agent < Guise::Actor`) + `guise_vent_adapter.rb`.
- Target: narrow **agent protocol** (`process`, `activate!`/`standby!`, `system_prompt`, `state`, `goals`) + per-library adapters. Leashed's gate is already duck-typed (`check!(actor:, action:)`). The spec's own test says "satisfies Chi::Agent interface" — formalize as `Blackbox::AgentProtocol`; plugins pick their agent lib.

## 7. components/ — quarantined parts warehouse

70 files / 1.2MB, never loaded at boot. Mixed quality (`capabilities/rule_bound.rb` is a `puts` stub). Worth mining later:
- **Capabilities taxonomy** — trait vocabulary for sim agents (rule_bound, triggerable, perceptive, tool_user, collaborative)
- `engines/` — plan/react/reason/workflow = alternate cognition patterns for the decision-model tiering

Keep, don't wire, don't delete.

## 8. crush_ecs / TeaTime

- **ECS for the LLM-agent tier: wrong tool.** ECS pays off on homogeneous entities + cache-friendly iteration + parallel systems; bottleneck here is 200ms+ decision calls, not CPU. For tens of agents, plain objects win.
- **Where it could pay**: ambient tier — crowds/traffic/ecosystems (hundreds+ entities, cheap per-tick updates, no LLM). Suggests two-tier sim: `Wired::Agent` actors + data-oriented ambient layer. crush_ecs could fill it, but a minimal entity store is ~200 lines vs ~1 day of Crystal residue removal.
- **TeaTime**: replicated-simulation protocol — only matters for multiplayer/shared-world. For single-process sims, Wired's clock/tick covers it. Evaluate the impl when found; likely reference material not a dependency.

## 9. Direction

**Strengths**: EventBus; Wired — the genuinely novel piece (profile→dimension→behavior-stack→representation = agent cognition middleware unique in Ruby); plugin system; HITL; Leashed governance; proven game loops (poker suite runs full tournaments).

**Weaknesses**: no session persistence (`Work::*` tables missing); demo UI; snazzy unwired; Wired's deepest features (representations, i18n locations, layer engines) load but unexercised; zero decision-model integration.

**Call**: sim-agent platform. The representation system (`agent >> :narrative`, `agent.to(observer)`) is the differentiated tech — agents that *become* different things per observer/context is a novel primitive, not a game feature.

### Creative directions

- **Sitcom/writers-room engine** — persona troupe with persistent dimensions, run scenes (TinyTroupe's best use case; maps 1:1 to Wired + plugins)
- **TTRPG engine** — DM + party agents; dice/rules = free Tier-0 cognition, decision models for NPC judgment, chat for voice only. Poker proves the turn-based loop
- **Meeting/scenario rehearsal** — run the negotiation/standup/incident before it happens; ensembles as synthetic panel
- **Purple-team/adversarial sims** — agents probe product flows/processes for weaknesses
- **Social-dynamics lab** — ensemble decision models as population; observer-dependent representations = right primitive for framing/perception studies
- **Observatory mode** — agents running experiments on agents; `to(observer)` is built for it

Common thread: the good options exploit Wired's observer/context-dependent representations — build toward that regardless of shell.
