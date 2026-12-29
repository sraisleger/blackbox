# WL Codegraph — Detailed Reference

> Derived from `lib/wl/codegraph/scanner.rb`, `lib/wl/codegraph/importer.rb`, `lib/wl/codegraph/query.rb`, `db/schemas/005_codegraph.rb`, `Rakefile`

## Overview

WL includes a separate **codegraph** subsystem for structural code analysis. It uses a vendored Rust binary (`vendor/CODEGRAPH/codegraph_scanner`) to scan codebases and produces a JSON graph of nodes (files, classes, modules, functions, methods) and edges (defines, calls, imports, extends, includes).

The graph is stored in a separate SQLite database (`store/codegraph.db`) using `extralite-bundle`.

## Components

### Scanner (`WL::Codegraph::Scanner`)

- **Binary:** `vendor/CODEGRAPH/codegraph_scanner/target/release/codegraph`
- **Languages:** `rb,js,py,rs` (configurable)
- **Excludes:** `node_modules,target,.git,vendor,pkg,.archive,build` (configurable)
- **Output:** JSON file written to `store/scans/codegraph_<basename>_<timestamp>.json`
- **Options:** `--track-all` flag to include text files in the scan

Invoked via `Open3.popen3` — runs the external binary and captures stdout/stderr.

### Importer (`WL::Codegraph::Importer`)

- Reads the JSON scan output
- Batch-inserts nodes (1000 per batch) into `cg_nodes` via `INSERT OR REPLACE`
- Batch-inserts edges into `cg_edges`
- Records scan metadata in `cg_scans`
- Provides `stats` and `duplicates` query methods
- `reset!` drops and recreates all tables

### Query (`WL::Codegraph::Query`)

Read-only query interface against the codegraph DB:

| Method | Description |
|--------|-------------|
| `by_type(type, limit:)` | Nodes by type (file, class, module, function, method) |
| `search(name, type:, limit:)` | Fuzzy name search (LIKE %name%) |
| `definitions_in(file_path)` | All nodes defined in a given file |
| `file_node(path)` | File node by path |
| `edges_from(node_id, edge_type:)` | Outgoing edges |
| `edges_to(node_id, edge_type:)` | Incoming edges |
| `neighborhood(node_id, depth:)` | N-depth subgraph around a node |
| `files_by_language(lang, limit:)` | File nodes by language |
| `source(node_id)` | Full source text of a node |
| `search_source(term, limit:)` | Full-text search in source |
| `stats` | Node/edge counts, by-type breakdown, duplicate groups |
| `duplicates` | Files with identical MD5 (via `cg_duplicates` view) |
| `query(sql, params)` | Raw SQL passthrough |

## Rake Tasks

| Task | Description |
|------|-------------|
| `rake codegraph:scan PATH=<path>` | Scan a codebase and produce JSON |
| `rake codegraph:import FILE=<json>` | Import a scan JSON into the DB |
| `rake codegraph:stats` | Show codegraph statistics |
| `rake codegraph:search NAME=<name>` | Search for nodes by name |
| `rake codegraph:dups` | Show duplicate file groups |

## Schema

See [Schema ERD](diagram-schema-erd.md#codegraph-database-storecodegraphdb) for the codegraph database schema.

## Relationship to WL Pipelines

The codegraph subsystem is **independent** of the main WL ingest/place/compose pipeline. It provides:
- Cross-codebase structural analysis
- Duplicate detection across scanned projects
- Call graph queries for understanding code relationships

It can be used to inform placement decisions (by understanding what a file defines and calls) but is not currently wired into the automated pipeline.
