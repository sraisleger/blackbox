# Call Stack / Module Hierarchy Diagram

> Derived from `lib/wl.rb`, `lib/wl/**/*.rb` — shows the module nesting and key call paths.

```mermaid
graph TD
    WL["WL (top-level)<br/>lib/wl.rb"]

    subgraph Boot["Boot Sequence"]
        WL -->|"WL.setup!"| Setup["load_config!<br/>boot_db!<br/>boot_internal_stack!"]
        Setup --> Cfg["WL::Cfg::Settings"]
        Setup --> DB["WL::DB::Connection"]
        Setup --> Stack["WL::Core::StackManager"]
    end

    subgraph ServerLayer["Server Layer"]
        WL -->|"WL::Server.boot!"| Server["WL::Server"]
        Server --> AsyncPool["WL::DB::AsyncPool<br/>(extralite, fiber-safe)"]
        Server --> JobReg["WL::Api::JobRegistry<br/>(in-memory queue)"]
        Server --> Hotline["WL::Api::HotlineBridge<br/>extends WL::Hotline"]
    end

    subgraph FeedLayer["Feed Layer (Ingestion)"]
        WL --> Feed["WL::Feed"]
        Feed --> Intake["WL::Feed::Intake<br/>(Phase A)"]
        Feed --> Ingester["WL::Feed::Ingester<br/>(legacy)"]
        Feed --> Watcher["WL::Feed::Watcher"]
        Feed --> FP["WL::Feed::FilterPipeline"]
        Feed --> Prism["WL::Feed::PrismAnalyzer"]
        Feed --> Placement["WL::Feed::Placement<br/>(Phase B)"]
        Intake --> Prism
        Ingester --> FP
        FP --> Filters["Filters:<br/>FingerprintFilter<br/>NsRewriteFilter<br/>StorageRouter<br/>DbRegistrar"]
        Placement --> Manual["Placement::Manual"]
        Placement --> Rules["Placement::Rules"]
        Placement --> LLMC["Placement::LLMCurator"]
        Placement --> Rev["Placement::Reviewer"]
        Placement --> CV["Placement::CatalogView"]
    end

    subgraph ComposeLayer["Compose Layer (Phase C)"]
        WL --> Compose["WL::Compose"]
        Compose --> CP["WL::Compose::Pipeline"]
        Compose --> Sel["WL::Compose::Selector"]
        Compose --> RW["WL::Compose::Rewriter"]
        Compose --> Scaf["WL::Compose::Scaffold"]
        Compose --> Snap["WL::Compose::Snapshot"]
        Compose --> Rev2["WL::Compose::Reviewer"]
        Compose --> TE["WL::Compose::TransformEngine"]
        TE --> Transforms["WL::Compose::Transforms::*<br/>(MethodCall, RequirePath,<br/>Include, MethodRename,<br/>Superclass, AddMethod,<br/>ConstantRewrite)"]
        CP --> Sel
        CP --> RW
        CP --> Scaf
        CP --> Snap
        CP --> Rev2
    end

    subgraph CoreLayer["Core Layer"]
        WL --> Core["WL::Core"]
        Core --> Builder["WL::Core::Builder<br/>(rapid prototyper)"]
        Core --> Config["WL::Core::Config<br/>(runtime knobs)"]
        Core --> StackMgr["WL::Core::StackManager"]
        Core --> StackGen["WL::Core::StackGenerator"]
        Core --> LibMgr["WL::Core::LibraryManager"]
        Core --> SkillGen["WL::Core::SkillGenerator"]
        Core --> Stats["WL::Core::Stats"]
    end

    subgraph APILayer["API Layer"]
        WL --> Api["WL::Api"]
        Api --> App["WL::Api::App<br/>(Rack router)"]
        Api --> JReg["WL::Api::JobRegistry"]
        Api --> HB["WL::Api::HotlineBridge"]
        Api --> Ser["WL::Api::Serializers"]
        Api --> Controllers["WL::Api::Controllers::*<br/>Base, Status, Nodes, Files,<br/>Snapshots, Place, Catalog,<br/>Ingest, Compose, Jobs, Pipeline"]
        App --> Controllers
    end

    subgraph WebLayer["Web Dashboard"]
        WL --> Web["WL::Web::App<br/>(Phlex + htmx)"]
        Web --> Components["WL::Web::Components::*<br/>Dashboard, CatalogTree,<br/>FileTable, PlacementRunner,<br/>ComposeForm, PipelineRunner,<br/>JobList, Layout"]
    end

    subgraph CLILayer["CLI Layer"]
        WL --> CLI["WL::CLI::Main<br/>(Thor)"]
        CLI --> NsCmd["WL::CLI::NsCommands"]
        CLI --> StackCmd["WL::CLI::StackCommands"]
        CLI --> LibCmd["WL::CLI::LibCommands"]
        CLI --> Modes["WL::CLI::Modes::*<br/>Auto, Directed, Assigned,<br/>FileServer"]
    end

    subgraph DBLayer["DB Layer"]
        WL --> DBMod["WL::DB"]
        DBMod --> Conn["WL::DB::Connection<br/>(sqlite3, singleton)"]
        DBMod --> AP["WL::DB::AsyncPool<br/>(extralite, fiber-safe)"]
        DBMod --> NSP["WL::DB::NSProcs<br/>(namespace stored procs)"]
    end

    subgraph CodegraphLayer["Codegraph Layer"]
        WL --> CG["WL::Codegraph"]
        CG --> CGScan["WL::Codegraph::Scanner<br/>(vendor binary)"]
        CG --> CGImp["WL::Codegraph::Importer"]
        CG --> CGQ["WL::Codegraph::Query"]
    end

    subgraph AgencyLayer["Agency Layer"]
        WL --> Agency["WL::Agency"]
        Agency --> ALog["WL::Agency::Logger<br/>(DB + stdout)"]
    end

    subgraph CfgLayer["Config Layer"]
        WL --> CfgMod["WL::Cfg"]
        CfgMod --> CfgSet["WL::Cfg::Settings<br/>(YAML → OpenStruct)"]
    end
```

## Key Call Paths

### Ingest (Phase A)
```
WL::Feed::Intake.new(path).run
  → discover_files
  → fingerprint (MD5)
  → WL::Feed::PrismAnalyzer.analyze(source)
  → INSERT wl_file_registry (placement_status='proposed')
  → INSERT wl_node_resources (for non-Ruby)
```

### Place (Phase B)
```
WL::Feed::Placement::Manual.place!(fingerprint:, target_ns:)
  → SELECT wl_file_registry WHERE fingerprint
  → SELECT wl_namespace_nodes WHERE ns = target_ns
  → check conflict (target_ns, variant) uniqueness
  → UPDATE wl_file_registry SET placement_status='placed'
  → UPDATE wl_namespace_nodes SET status='populated'
```

### Compose (Phase C)
```
WL::Compose::Pipeline.compose!(emit_name:, parts:)
  → WL::Compose::Selector.call(patterns)
  → WL::Compose::Rewriter.call(part, emit_ns, part_index)
  → WL::Compose::Scaffold.call(rewritten, resources, ...)
  → WL::Compose::Reviewer.call (optional)
  → WL::Compose::Snapshot.record!
```
