# API Endpoints Diagram

> Derived from `lib/wl/api/app.rb` and `lib/wl/api/controllers/*.rb`

```mermaid
graph LR
    Client([Client / Dashboard])

    subgraph Rack["config.ru — Rack Router"]
        Router{"/api/* ?"}
    end

    subgraph API["WL::Api::App — Rack Application"]
        direction TB
        R{Route Dispatch}

        subgraph Controllers
            SC[StatusController]
            NC[NodesController]
            FC[FilesController]
            SnC[SnapshotsController]
            PC[PlaceController]
            CC[CatalogController]
            IC[IngestController]
            PlC[PlaceController]
            CoC[ComposeController]
            JC[JobsController]
            PiC[PipelineController]
        end
    end

    subgraph SSE["SSE / Hotline"]
        Hotline["WL::Hotline<br/>/hotline stream"]
        JobSSE["JobsController#stream<br/>SSE per-job"]
    end

    Client -->|"GET /api/status"| Router
    Client -->|"GET /api/nodes"| Router
    Client -->|"GET /api/files"| Router
    Client -->|"GET /api/snapshots"| Router
    Client -->|"POST /api/place"| Router
    Client -->|"GET /api/catalog"| Router
    Client -->|"POST /api/ingest"| Router
    Client -->|"POST /api/compose"| Router
    Client -->|"GET /api/jobs"| Router
    Client -->|"POST /api/pipeline"| Router
    Client -->|"GET /hotline"| Router

    Router -->|"/api/*"| R
    Router -->|"/hotline"| Hotline

    R -->|"/status"| SC
    R -->|"/nodes , /nodes/:ns"| NC
    R -->|"/files"| FC
    R -->|"/snapshots , /snapshots/:id/verify"| SnC
    R -->|"/place , /place/accept , /place/reject"| PC
    R -->|"/catalog"| CC
    R -->|"/ingest"| IC
    R -->|"/compose , /compose/:id/verify"| CoC
    R -->|"/jobs , /jobs/:id , /jobs/:id/stream"| JC
    R -->|"/pipeline"| PiC

    JC -->|"SSE stream"| JobSSE
    JobSSE --> Hotline
```

## Endpoint Summary

| Method | Path | Controller | Action |
|--------|------|------------|--------|
| GET | `/api/status` | StatusController | `index` — DB stats |
| GET | `/api/nodes` | NodesController | `index` — list namespace nodes |
| GET | `/api/nodes/:ns` | NodesController | `show` — node detail + children + files |
| GET | `/api/files` | FilesController | `index` — paginated file registry |
| GET | `/api/snapshots` | SnapshotsController | `index` — list compose snapshots |
| GET | `/api/snapshots/:id/verify` | SnapshotsController | `verify` — re-derive state hash |
| POST | `/api/place` | PlaceController | `create` — enqueue placement job |
| POST | `/api/place/accept` | PlaceController | `accept` — accept a proposal |
| POST | `/api/place/reject` | PlaceController | `reject` — reject a proposal |
| GET | `/api/catalog` | CatalogController | `index` — catalog tree |
| POST | `/api/ingest` | IngestController | `create` — enqueue ingest job |
| POST | `/api/compose` | ComposeController | `create` — enqueue compose job |
| GET | `/api/compose/:id/verify` | ComposeController | `verify` — verify snapshot |
| GET | `/api/jobs` | JobsController | `index` — list all jobs |
| GET | `/api/jobs/:id` | JobsController | `show` — job detail |
| GET | `/api/jobs/:id/stream` | JobsController | `stream` — SSE job progress |
| POST | `/api/pipeline` | PipelineController | `create` — enqueue full pipeline job |
| GET | `/hotline` | WL::Hotline | SSE bus — real-time updates |
