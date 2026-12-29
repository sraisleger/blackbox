# Database Schema ERD

> Derived from `db/schemas/001_base_schema.rb` through `db/schemas/006_dedup_scoping.rb`
> Two SQLite databases: **primary** (`store/wl.db`) and **codegraph** (`store/codegraph.db`)

## Primary Database (`store/wl.db`)

```mermaid
erDiagram
    wl_file_registry {
        INTEGER id PK
        TEXT fingerprint UK
        TEXT original_path
        TEXT original_ns
        TEXT target_ns
        TEXT variant
        TEXT placement_status "proposed|placed"
        TEXT placed_at
        TEXT placed_by
        TEXT placement_notes
        TEXT defined_modules "JSON array"
        TEXT requires "JSON array"
        TEXT mtime
        TEXT lib_root_guess
        INTEGER size_bytes
        TEXT status "pending|stored|archived|rejected|db_only"
        TEXT storage_mode "fs|db|both"
        TEXT created_at
        TEXT updated_at
    }

    wl_fingerprints {
        INTEGER id PK
        TEXT md5
        TEXT sha256
        INTEGER byte_size
        TEXT project_scope "default"
        TEXT first_seen
        INTEGER seen_count
        BLOB content "only when storage_mode=db"
    }

    wl_namespace_map {
        INTEGER id PK
        TEXT original_ns
        TEXT target_ns
        TEXT mod_ns
        TEXT class_name
        INTEGER version
        TEXT state_hash
        TEXT created_at
        TEXT renamed_from
        TEXT renamed_at
        TEXT notes
    }

    wl_namespace_nodes {
        INTEGER id PK
        TEXT ns UK
        TEXT parent_ns
        TEXT segment
        INTEGER depth
        TEXT kind "branch|leaf"
        TEXT status "designed|populated|deprecated"
        TEXT description
        TEXT source_hint
        TEXT created_at
        TEXT updated_at
    }

    wl_node_resources {
        INTEGER id PK
        TEXT fingerprint
        TEXT original_path
        TEXT kind "markdown|yaml|json|text|other"
        INTEGER size_bytes
        TEXT target_ns
        TEXT status "proposed|attached|rejected"
        BLOB content
        TEXT notes
        TEXT created_at
        TEXT updated_at
    }

    wl_placement_proposals {
        INTEGER id PK
        TEXT fingerprint
        TEXT source_ns
        TEXT proposed_target
        TEXT variant
        TEXT proposer "rule|llm|manual|heuristic"
        TEXT proposer_ref
        REAL confidence
        TEXT reasoning
        TEXT status "pending|accepted|rejected|superseded"
        TEXT decided_at
        TEXT decided_by
        TEXT decision_notes
        TEXT created_at
    }

    wl_compose_snapshots {
        INTEGER id PK
        TEXT emit_ns
        TEXT emit_name
        TEXT parts_selector
        TEXT parts_resolved "JSON"
        TEXT composer_version
        TEXT state_hash "SHA256"
        TEXT status "draft|composed|verified|failed"
        TEXT build_path
        TEXT notes
        TEXT created_at
        TEXT composed_at
        TEXT verified_at
    }

    wl_build_snapshots {
        INTEGER id PK
        TEXT name
        TEXT description
        TEXT namespace_hash
        TEXT status "draft|approved|hatched|failed"
        TEXT build_path
        TEXT generator
        TEXT created_at
        TEXT hatched_at
        TEXT notes
    }

    wl_ns_renames {
        INTEGER id PK
        TEXT from_ns
        TEXT to_ns
        TEXT status "pending|applied|rolled_back"
        TEXT applied_at
        TEXT rolled_back_at
        TEXT created_at
    }

    wl_libraries {
        INTEGER id PK
        TEXT name
        TEXT tier "canonical|alt|pool"
        TEXT path
        TEXT version
        TEXT fingerprint
        TEXT skill_path
        TEXT status "active|deprecated|archived"
        TEXT created_at
        TEXT updated_at
    }

    wl_skills {
        INTEGER id PK
        TEXT name UK
        TEXT kind "skill|skillset"
        INTEGER library_id FK
        TEXT content
        TEXT path
        TEXT version
        TEXT created_at
        TEXT updated_at
    }

    wl_agent_log {
        INTEGER id PK
        TEXT level "debug|info|warn|error"
        TEXT category
        TEXT message
        TEXT payload "JSON"
        TEXT created_at
    }

    wl_file_registry ||--o{ wl_placement_proposals : "fingerprint"
    wl_namespace_nodes ||--o{ wl_file_registry : "target_ns = ns"
    wl_namespace_nodes ||--o{ wl_node_resources : "target_ns = ns"
    wl_namespace_nodes ||--o{ wl_placement_proposals : "proposed_target = ns"
    wl_libraries ||--o{ wl_skills : "library_id"
```

## Codegraph Database (`store/codegraph.db`)

```mermaid
erDiagram
    cg_nodes {
        TEXT id PK
        TEXT type "file|class|module|function|method|text_file"
        TEXT name
        TEXT properties "JSON"
        TEXT file_path
        TEXT language
        INTEGER line_start
        INTEGER line_end
        TEXT md5
        INTEGER size
        TEXT source
    }

    cg_edges {
        TEXT from_id FK
        TEXT to_id FK
        TEXT type "defines|calls|imports|extends|includes"
    }

    cg_scans {
        INTEGER id PK
        TEXT scan_path
        TEXT json_path
        TEXT imported_at
        INTEGER node_count
        INTEGER edge_count
        INTEGER file_size
    }

    cg_duplicates {
        TEXT md5
        INTEGER dup_count
        TEXT paths
    }

    cg_nodes ||--o{ cg_edges : "from_id"
    cg_nodes ||--o{ cg_edges : "to_id"
```

## Key Indexes & Constraints

| Table | Index/Constraint | Type | Purpose |
|-------|-----------------|------|---------|
| `wl_file_registry` | `idx_wl_file_registry_fingerprint` | UNIQUE | Dedup by MD5 |
| `wl_file_registry` | `idx_wl_fr_placed_variant` | UNIQUE (partial) | One placement per (target_ns, variant) where `placement_status='placed'` |
| `wl_fingerprints` | `idx_wl_fingerprints_md5_scope` | UNIQUE | Project-scoped dedup (md5 + project_scope) |
| `wl_namespace_nodes` | `idx_wl_ns_nodes_parent` | INDEX | Parent lookup |
| `wl_namespace_nodes` | `idx_wl_ns_nodes_status` | INDEX | Status filter |
| `wl_node_resources` | `idx_wl_nr_attached_unique` | UNIQUE (partial) | One resource per (target_ns, fingerprint) where `status='attached'` |
| `wl_placement_proposals` | `idx_wl_pp_status` | INDEX | Pending queue |
| `wl_compose_snapshots` | `idx_wl_cs_state` | INDEX | Hash lookup |
| `wl_libraries` | `idx_wl_libraries_name_tier` | UNIQUE | One entry per (name, tier) |
