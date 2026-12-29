# Namespace Structure Diagram

> Derived from `lib/wl/core/stack_manager.rb`, `lib/wl/core/stack_generator.rb`, `db/schemas/003_catalog.rb`, `lib/wl/feed/placement/catalog_view.rb`

## WL Module Namespace Tree

```mermaid
graph TD
    WL["WL (root module)"]

    WL --> Cfg["WL::Cfg"]
    Cfg --> CfgSettings["WL::Cfg::Settings"]

    WL --> DB["WL::DB"]
    DB --> DBConn["WL::DB::Connection<br/>(singleton, sqlite3)"]
    DB --> DBAsync["WL::DB::AsyncPool<br/>(extralite, fiber-safe)"]
    DB --> DBNSP["WL::DB::NSProcs<br/>(namespace stored procs)"]

    WL --> Core["WL::Core"]
    Core --> CoreBuilder["WL::Core::Builder"]
    Core --> CoreConfig["WL::Core::Config"]
    Core --> CoreStackMgr["WL::Core::StackManager"]
    Core --> CoreStackGen["WL::Core::StackGenerator"]
    Core --> CoreLibMgr["WL::Core::LibraryManager"]
    Core --> CoreSkillGen["WL::Core::SkillGenerator"]
    Core --> CoreStats["WL::Core::Stats"]

    WL --> Feed["WL::Feed"]
    Feed --> FeedIntake["WL::Feed::Intake"]
    Feed --> FeedIngester["WL::Feed::Ingester"]
    Feed --> FeedWatcher["WL::Feed::Watcher"]
    Feed --> FeedFP["WL::Feed::FilterPipeline"]
    Feed --> FeedPrism["WL::Feed::PrismAnalyzer"]
    Feed --> FeedPlace["WL::Feed::Placement"]
    FeedPlace --> PlaceManual["::Manual"]
    FeedPlace --> PlaceRules["::Rules"]
    FeedPlace --> PlaceLLM["::LLMCurator"]
    FeedPlace --> PlaceRev["::Reviewer"]
    FeedPlace --> PlaceCV["::CatalogView"]
    Feed --> FeedFilters["WL::Feed::Filters::*"]
    FeedFilters --> FFF["::FingerprintFilter"]
    FeedFilters --> FNF["::NsRewriteFilter"]
    FeedFilters --> FSR["::StorageRouter"]
    FeedFilters --> FDR["::DbRegistrar"]

    WL --> Compose["WL::Compose"]
    Compose --> ComposePipe["::Pipeline"]
    Compose --> ComposeSel["::Selector"]
    Compose --> ComposeRW["::Rewriter"]
    Compose --> ComposeScaf["::Scaffold"]
    Compose --> ComposeSnap["::Snapshot"]
    Compose --> ComposeRev["::Reviewer"]
    Compose --> ComposeTE["::TransformEngine"]
    Compose --> ComposeTrans["::Transforms::*"]

    WL --> Api["WL::Api"]
    Api --> ApiApp["::App"]
    Api --> ApiJobReg["::JobRegistry"]
    Api --> ApiHotline["::HotlineBridge"]
    Api --> ApiSer["::Serializers"]
    Api --> ApiCtrl["::Controllers::*"]

    WL --> Web["WL::Web"]
    Web --> WebApp["::App"]
    Web --> WebComp["::Components::*"]

    WL --> CLI["WL::CLI"]
    CLI --> CLIMain["::Main"]
    CLI --> CLINs["::NsCommands"]
    CLI --> CLIStack["::StackCommands"]
    CLI --> CLILib["::LibCommands"]
    CLI --> CLIModes["::Modes::*"]

    WL --> Server["WL::Server"]
    WL --> Hotline["WL::Hotline"]
    WL --> Agency["WL::Agency"]
    Agency --> AgencyLog["::Logger"]

    WL --> Codegraph["WL::Codegraph"]
    Codegraph --> CGScanner["::Scanner"]
    Codegraph --> CGImporter["::Importer"]
    Codegraph --> CGQuery["::Query"]
```

## Stack Layer Architecture

> From `WL::Core::StackManager::LAYERS` and `WL::Core::StackGenerator`

```mermaid
graph TD
    subgraph Stack["Stack Architecture (7 layers)"]
        direction TB
        AI["ai/ — LLM-based services"]
        ENG["eng/ — Rack engines (Rails-like)"]
        LIB["lib/ — Standard Ruby libraries"]
        MID["mid/ — Rack middleware"]
        SVC["svc/ — Service objects"]
        SYS["sys/ — System backbone (Vent, FS, etc.)"]
        VEND["vend/ — Vendored 3rd-party libs"]
    end

    Router["router.rb — Main stack router<br/>dispatches /stack-name/* to internal services"]
    Loader["stack.rb — Zeitwerk loader<br/>boots system backbone"]

    Router --> AI
    Router --> ENG
    Router --> LIB
    Router --> MID
    Router --> SVC
    Router --> SYS
    Router --> VEND
    Loader --> Router
```

## Catalog Namespace Tree (wl_namespace_nodes)

> The designed catalog tree stored in the DB. Nodes are `branch` or `leaf`; `leaf` nodes are placement targets.

```mermaid
graph TD
    WLROOT["WL (depth=0, branch)"]
    WLROOT --> WLCore["WL::Core (branch)"]
    WLROOT --> WLAgent["WL::Agent (branch)"]
    WLROOT --> WLClock["WL::Clock (branch)"]
    WLROOT --> WLBus["WL::Bus (branch)"]
    WLROOT --> WLFeed["WL::Feed (branch)"]

    WLCore --> WLCoreBuilder["WL::Core::Builder (leaf)"]
    WLCore --> WLCoreConfig["WL::Core::Config (leaf)"]

    WLAgent --> WLAgentTool["WL::Agent::Tool (branch)"]
    WLAgentTool --> WLAgentToolFR["WL::Agent::Tool::FileRead (leaf)"]

    WLClock --> WLClockSys["WL::Clock::System (leaf)"]
    WLClock --> WLClockPhase["WL::Clock::PhaseClock (leaf)"]

    WLBus --> WLBusEvent["WL::Bus::Event (leaf)"]
```

## Namespace Lifecycle

```mermaid
stateDiagram-v2
    [*] --> designed: seed / rules auto-derive
    designed --> populated: first file placed under node
    populated --> deprecated: node marked deprecated
    deprecated --> [*]
```
