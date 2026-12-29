# Layers, Middleware, Buses & Services Diagram

> Derived from `config.ru`, `lib/wl/server.rb`, `lib/wl/hotline.rb`, `lib/wl/api/app.rb`, `lib/wl/web/app.rb`, `lib/wl/core/stack_manager.rb`, `lib/wl/api/job_registry.rb`

## Request Processing Layers

```mermaid
graph TD
    Browser([Browser / Client])

    subgraph Itsi["Itsi Server (fiber scheduler)"]
        ItsiConfig["bind :3031<br/>fiber_scheduler true<br/>scheduler_threads 1"]
    end

    subgraph Rack["config.ru — Rack Cascade"]
        Router{Path routing}
        ApiApp["WL::Api::App<br/>(Rack application)"]
        WebApp["WL::Web::App<br/>(Phlex dashboard)"]
    end

    subgraph Middleware["Middleware / Infrastructure"]
        AsyncPool["WL::DB::AsyncPool<br/>(extralite, fiber-safe)<br/>size=4, yields to scheduler"]
        JobReg["WL::Api::JobRegistry<br/>(in-memory queue)<br/>Thread-based async execution"]
        Hotline["WL::Hotline<br/>(SSE pub/sub bus)<br/>channel-based, thread-safe"]
        HotlineBridge["WL::Api::HotlineBridge<br/>extends WL::Hotline<br/>job-specific broadcasts"]
    end

    subgraph Controllers["API Controllers"]
        Base["BaseController<br/>JSON rendering, error handling<br/>DB access via AsyncPool"]
        Ctrl["StatusController<br/>NodesController<br/>FilesController<br/>SnapshotsController<br/>PlaceController<br/>CatalogController<br/>IngestController<br/>ComposeController<br/>JobsController<br/>PipelineController"]
    end

    subgraph Services["Core Services"]
        Builder["WL::Core::Builder<br/>(rapid prototyper)"]
        Intake["WL::Feed::Intake<br/>(Phase A ingestion)"]
        Placement["WL::Feed::Placement::*<br/>(Phase B)"]
        Compose["WL::Compose::Pipeline<br/>(Phase C)"]
        StackMgr["WL::Core::StackManager<br/>(layered stack boot)"]
        LibMgr["WL::Core::LibraryManager<br/>(3-tier library system)"]
        SkillGen["WL::Core::SkillGenerator<br/>(SKILL.md generation)"]
    end

    subgraph DB["Database Layer"]
        SQLite["SQLite3 (primary)<br/>store/wl.db<br/>WAL mode, foreign_keys=ON"]
        CG["SQLite3 (codegraph)<br/>store/codegraph.db<br/>WAL mode"]
    end

    Browser -->|"HTTP request"| Itsi
    Itsi --> Router
    Router -->|"/api/*"| ApiApp
    Router -->|"/" or other| WebApp

    ApiApp --> Base
    Base --> Ctrl
    Ctrl --> AsyncPool
    Ctrl --> JobReg
    Ctrl --> Services

    WebApp --> AsyncPool
    WebApp --> JobReg

    JobReg -->|"Thread.new"| Services
    JobReg --> HotlineBridge
    HotlineBridge --> Hotline

    Hotline -->|"SSE /hotline"| Browser
    JobReg -->|"SSE /api/jobs/:id/stream"| Browser

    Services --> SQLite
    AsyncPool --> SQLite
    Services --> CG
```

## SSE / Hotline Bus Detail

```mermaid
graph LR
    subgraph Publishers["SSE Publishers"]
        JR["JobRegistry<br/>broadcast_job_progress()"]
        HB["HotlineBridge<br/>broadcast_job_list()"]
    end

    subgraph Bus["WL::Hotline — SSE Bus"]
        Channels["Channel-based pub/sub<br/>thread-safe connection registry"]
        Endpoint["Rack endpoint<br/>GET /hotline<br/>text/event-stream"]
    end

    subgraph Subscribers["SSE Subscribers"]
        Dashboard["Web Dashboard<br/>(htmx fragments)"]
        APIClient["API Client<br/>(job progress stream)"]
    end

    JR --> Channels
    HB --> Channels
    Channels --> Endpoint
    Endpoint -->|"SSE stream"| Dashboard
    Endpoint -->|"SSE stream"| APIClient
```

## Job Registry Flow

```mermaid
graph TD
    Enqueue["enqueue(kind, payload)<br/>generates UUID job_id"]
    Queue["In-memory queue<br/>(Hash of Job structs)"]
    Thread["OS Thread<br/>Thread.new"]
    Execute["Execute block<br/>with begin/rescue/ensure"]
    Progress["broadcast progress<br/>via HotlineBridge"]
    Complete["status: :done / :failed<br/>finished_at recorded"]
    Subscribers["Subscribers notified<br/>via job_subscribers callback"]

    Enqueue --> Queue
    Enqueue --> Thread
    Thread --> Execute
    Execute --> Progress
    Execute --> Complete
    Complete --> Subscribers
```

## Stack Layer Architecture (Internal & External)

```mermaid
graph TD
    subgraph Internal["Internal Stack (WL.root/stack/)"]
        direction TB
        IAI["ai/"]
        IENG["eng/"]
        ILIB["lib/"]
        IMID["mid/"]
        ISVC["svc/"]
        ISYS["sys/"]
        IVEND["vend/"]
    end

    subgraph External["External Stack (generated)"]
        direction TB
        EAI["ai/ — LLM services"]
        EENG["eng/ — Rack engines"]
        ELIB["lib/ — Ruby libraries"]
        EMID["mid/ — Rack middleware"]
        ESVC["svc/ — Service objects"]
        ESYS["sys/ — System backbone"]
        EVEND["vend/ — Vendored libs"]
        ERouter["router.rb — Stack router"]
        ELoader["stack.rb — Zeitwerk loader"]
        ERails["adapter/rails.rb — Rails integration"]
    end

    StackManager["WL::Core::StackManager<br/>LAYERS = ai, eng, lib, mid, svc, sys, vend"]
    StackGenerator["WL::Core::StackGenerator<br/>generates external stack skeleton"]

    StackManager --> Internal
    StackGenerator --> External
    StackManager -->|"install(lib_name, layer:)"| Internal
```

## Library Tier System

```mermaid
graph LR
    subgraph Tiers["3-Tier Library System"]
        Canonical["canonical<br/>(trusted, vetted)"]
        Alt["alt<br/>(alternative versions)"]
        Pool["pool<br/>(unvetted, imported)"]
    end

    LibMgr["WL::Core::LibraryManager"]
    LibMgr -->|"import + register"| Canonical
    LibMgr -->|"import + register"| Alt
    LibMgr -->|"import + register"| Pool

    LibMgr -->|"audit_drift!"| Tiers
    LibMgr -->|"fingerprint check"| Tiers

    SkillGen["WL::Core::SkillGenerator"]
    Canonical -->|"generate SKILL.md"| SkillGen
    Alt -->|"generate SKILL.md"| SkillGen
    Pool -->|"generate SKILL.md"| SkillGen
```
