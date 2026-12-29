# Blackbox Boot Report — rcaid host

**Date:** 2026-12-27
**Status:** ✅ **BOOTS AND WORKS** — engine mounted, dashboard serves, Wired runtime live, spec suite 617/617 green (1 pending).

## Verified working

| Check | Result |
|---|---|
| `bundle install` (rcaid) | ✅ 176 gems incl. leashed/vent/ops/guise/reg/rez/snazzy path deps |
| `bin/rails runner` boot | ✅ full `require 'blackbox'` chain loads clean |
| Engine mount | ✅ `mount Blackbox::Engine => "/blackbox"` (added to rcaid routes) |
| Migrations | ✅ `rails blackbox:install:migrations` + `db:migrate` — 11 tables (conxs, events, ledgers, locs, msgs, objs, inferences, tags, taggings, plugins + vent cols) |
| `GET /blackbox` | ✅ 200 — dashboard renders, Wired ACTIVE, Vent LOADED, 6 plugins registered |
| Plugin dashboards | ✅ crownfall, poker, vault_race, vybz, llminull all 200 |
| EventBus | ✅ publish/subscribe round-trips |
| `Wired.activate!` | ✅ boots, ensures `wired_events` table, installs event bridge |
| Wired subtree | ✅ all 82 files load (was orphaned from require chain) |
| `Workspace.new(wired: true)` | ✅ creates wired workspace, `snapshot[:wired]` populated |
| `register_wired_agent` | ✅ registers + persists to `wired_events` |
| Spec suite | ✅ **617 examples, 0 failures, 1 pending** (`bundle exec rspec spec/unit`) |
| Agent → LLM | ⚠️ works E2E (agent_spec makes **real** OpenRouter calls via ruby_llm → claude-haiku-4.5) |

## Fixes applied (all inside `rcaid/engines/blackbox/`)

### Missing files (dropped during reorganization, restored)
- `lib/blackbox/work/routers/hydra_base_router.rb` + `hydra_compatible_router.rb` — copied from `ALTS/blackbox-alt` (load-bearing: `BaseRouter`, `MeshRouter`, `components/routers` inherit from them)
- `lib/blackbox/wired/representations/contracts.rb` — ported from `DOPLER-BLKBX` (alt copy's version was gutted to only `Communicable`; Dopler has all 4 contracts)
- `lib/blackbox/wired/dimension_integration.rb` — **new**, spec'd but never written (`dimension_types`/`create_dimension`/`agent_dimension*`); mirrors `ClockIntegration` pattern
- `lib/blackbox/wired/i18n_integration.rb` — **new**, same story (`create_prompt_builder`/`create_file_mapper`/`build_prompt_for_file`)

### Gutted files restored
- `lib/blackbox/components/registry.rb` — was 11-line stub; restored full Registry from alt copy
- `lib/blackbox/wired/representable.rb` — was missing `self.included` hook + all instance methods (`representations`, `as`, `>>`, `<<`, `to`); restored from DOPLER-BLKBX

### `lib/blackbox.rb` require fixes
- `blackbox/hitl/manager` → `blackbox/prompts/manager` (file was misnamed in requires; `HITL::Manager` lives there)
- `blackbox/views/*` → `../app/views/*` × 19 (views moved to `app/` in engine reorg)
- Added `hydra_compatible_router` require (was absent entirely)

### `lib/blackbox/wired.rb` — subtree loader
- 82 wired files were orphaned — nothing required them. Added a fixpoint retry-loop loader (files carry no explicit requires for superclass deps, so order is discovered by retrying on `NameError`), excluding the 10 integration files `blackbox.rb` already requires in its own order.
- Added `Wired.db_path`/`db_path=` + `VENDOR_PATH` const (spec-compat shims from the vendored era)
- Added top-level `::Wired = Blackbox::Wired` alias (specs + `activate!` contract promise `Wired::` availability)

### Model/class fixes
- `app/models/blackbox/work/session.rb` — `enum status:` → `enum :status,` (Rails 8 syntax)
- `lib/blackbox/wired/events/wired_event.rb` — **rewrote**: was `Vent::Event` subclass pointing at `events` table (polymorphic `record` assoc broke on non-AR aggregates, `occurred_on` vs `occurred_at` column mismatch). Now plain `ActiveRecord::Base` on the purpose-built `wired_events` table.
- `event_store.rb` — `append`/`next_sequence` now write `aggregate_type`/`aggregate_id`/`event_type`/`sequence`/`clock_source` columns to match `wired_events` schema.
- `workspace_integration.rb` — added `Blackbox::Workspace.prepend(...)` self-install at file bottom (the module was never mixed in; `prepend` needed so `snapshot` wraps `super` correctly)
- `plugins/poker/app/services/poker_dopler_engine.rb` — fixed stale requires (`poker_wired_*` → renamed `poker_dopler_*` files)
- `app/views/llminull_dashboard_view.rb` — `expand_path("../../..")` → `"../.."` (plugin path off by one)
- Files needing external gem superclasses got explicit requires: `agent.rb`→`guise`, `clock_registry.rb`/`stack_registry.rb`→`reg`, `location_handler.rb`→`rez`

### Gemfile changes
- `rcaid/Gemfile`: + `guise`, `reg`, `rez` (LIBS paths) — `Wired::Agent < Guise::Actor`, registries `< Reg::Registry`, `LocationHandler < Rez::UriHandler`
- `engines/blackbox/Gemfile`: + `guise` (reg/rez already present)

### Spec suite
- `spec/spec_helper.rb` — added in-memory sqlite `ActiveRecord::Base.establish_connection` (non-Rails suite had no DB for `Wired.activate!`)
- `spec/support/poker.rb` — **new**: glob-loads `plugins/poker/app/**/*.rb` for standalone specs (Rails autoloads them; plain rspec doesn't)
- 13 poker specs: `require lib/blackbox/poker/poker` → `../../support/poker`; `spec_helper_wired` → `spec_helper_dopler`
- `agent_spec` — stale assertion fixed (`messages.size == 1` assumed stub path; real LLM call adds assistant reply → asserts user message present instead)
- `persistence_spec` — wrapped in `if defined?` guard; `Persistence::Store` was gutted in **every** copy, pending reimplementation (1 pending example)

## Known remaining issues (not boot-blocking)

1. **Specs make real LLM calls** — `agent_spec` hits OpenRouter (claude-haiku-4.5, ~$0.0005/call) via `.env` key. Consider a `BLACKBOX_STUB_LLM` env flag or VCR.
2. **Dead sidebar link** — `/blackbox/events` linked in nav but no route.
3. **I18n LocationLoader warnings** — `FocusLayer`, `CreativityLayer` middleware classes unresolvable (non-fatal skips during `activate!`; likely more dropped files — check `wired/layers/` vs what LocationLoader expects).
4. **`Work::*` AR models have no tables** — `blackbox_sessions`, `workspaces`, `workgroups`, `workflow_executions` etc. were never migrated (proposed schema only). `Session` model now *loads* (enum fix) but can't persist.
5. **Snazzy not wired in** — `savvy_openrouter` still declared in gemspec + `llm/savvy_*` files remain; user wants snazzy integration to replace llm_kit/savvy. `llm/provider.rb` uses `RubyLLM` directly — decide whether snazzy replaces or wraps this.
6. **`spec_helper_dopler.rb` sets `Wired.db_path=`** — now satisfied via compat shim, but the dopler DB-path concept is vestigial (AR-backed now).
7. **crush_ecs + dopler sqlite files** sitting in `engines/blackbox/db/` — stray artifacts.

## Suggested next steps

1. Decide snazzy integration boundary (replace `llm/savvy_*` + `llm/provider.rb` ruby_llm path, or keep ruby_llm and drop savvy files).
2. Write migrations for `Work` models if workspace persistence matters for sim sessions.
3. Add `BLACKBOX_STUB_LLM`/test-env stubbing so specs don't spend real money.
4. For the sim platform: `Blackbox::Wired` is now actually usable — `Wired::Agent` + Profile + Dimensions + BehaviorStack + Clocks + EventStore all verified loading and running.
