# Execution Flow Diagram

> Derived from `lib/wl/feed/intake.rb`, `lib/wl/feed/placement/*.rb`, `lib/wl/compose/pipeline.rb`, `lib/wl/api/job_registry.rb`

```mermaid
flowchart TD
    Start([File appears in hopper/])

    subgraph PhaseA["Phase A — Intake (provenance-only)"]
        direction TB
        A1[WL::Feed::Intake.new path]
        A2[Discover .rb / resource files]
        A3[MD5 fingerprint]
        A4[Prism parse → original_ns, defined_modules, requires]
        A5[INSERT wl_file_registry<br/>target_ns=NULL, placement_status='proposed']
        A6[INSERT wl_node_resources<br/>for non-Ruby files]
        A1 --> A2 --> A3 --> A4 --> A5
        A4 --> A6
    end

    subgraph PhaseB["Phase B — Placement (assign target_ns)"]
        direction TB
        B0{Mode?}
        B1[Manual<br/>WL::Feed::Placement::Manual.place!]
        B2[Rules<br/>WL::Feed::Placement::Rules.run!]
        B3[LLM Curator<br/>WL::Feed::Placement::LLMCurator.run!]
        B4[Reviewer<br/>WL::Feed::Placement::Reviewer.run!]
        B5[INSERT wl_placement_proposals<br/>status='pending']
        B6[UPDATE wl_file_registry<br/>placement_status='placed'<br/>target_ns = assigned]
        B7[UPDATE wl_namespace_nodes<br/>status='populated']

        B0 -->|manual| B1 --> B6
        B0 -->|rules| B2 --> B5
        B0 -->|llm| B3 --> B5
        B5 --> B4
        B4 -->|accept| B1
        B1 --> B6 --> B7
        B4 -->|reject| B8[proposal → 'rejected']
    end

    subgraph PhaseC["Phase C — Composition (emit gem)"]
        direction TB
        C1[WL::Compose::Pipeline.compose!]
        C2[Selector.call<br/>resolve --parts patterns<br/>against placed rows]
        C3[Rewriter.call<br/>prism parse → body extract<br/>+ byte-level reference rewrite<br/>+ structural rewrap to EmitNS::]
        C4[Scaffold.call<br/>write lib/ tree, gemspec,<br/>Gemfile, README, spec_helper]
        C5[Reviewer.call<br/>deterministic checks +<br/>optional LLM deep review]
        C6[Auto-fix loop<br/>≤ N iterations]
        C7[Snapshot.record!<br/>SHA256 state hash<br/>INSERT wl_compose_snapshots]
        C8[Output: build/EmitName/<br/>self-contained Ruby gem]

        C1 --> C2 --> C3 --> C4 --> C5
        C5 -->|issues found| C6
        C6 -->|fix & re-scaffold| C4
        C6 -->|no fix / max iter| C7
        C5 -->|success| C7
        C7 --> C8
    end

    subgraph Pipeline["Full Pipeline (API / CLI)"]
        P1[JobRegistry.enqueue<br/>kind: 'pipeline']
        P2[Ingest hopper/]
        P3[Run placement]
        P4[Compose selected parts]
        P1 --> P2 --> PhaseA --> PhaseB --> P4 --> PhaseC
    end

    Start --> PhaseA
    PhaseA --> PhaseB
    PhaseB --> PhaseC

    Start --> Pipeline
```

## Async Job Flow

```mermaid
sequenceDiagram
    participant Client
    participant API as WL::Api::App
    participant JR as JobRegistry
    participant Thread as OS Thread
    participant Hotline as HotlineBridge
    participant Pipeline as Compose/Ingest/Place

    Client->>API: POST /api/compose {parts, emit_name}
    API->>JR: enqueue(kind: 'compose', payload)
    JR->>Thread: Thread.new { Pipeline.compose!(...) }
    JR-->>API: {job_id, status: 'queued'}
    API-->>Client: 202 {job_id}

    Thread->>Pipeline: execute
    Pipeline->>Hotline: broadcast(job_id, progress: 0.5)
    Hotline-->>Client: SSE event {progress: 0.5}

    Pipeline->>Hotline: broadcast(job_id, status: 'done')
    Hotline-->>Client: SSE event {status: 'done', result: {...}}
```
