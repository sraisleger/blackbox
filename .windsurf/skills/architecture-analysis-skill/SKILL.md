---
type: skill
name: system-architecture-analysis-skill
description: >-
  How to produce comprehensive system architecture documentation from an
  unfamiliar codebase — covering the exploration strategy, synthesis process,
  document structure, and the critical balance between visual structure and
  information density. Includes a real implementation as a reference example.
date: 2026-07-19
version: 1
topic: system.architecture.documentation
---

# System Architecture Documentation — Skill Definition

## Capability Overview

This skill defines a repeatable process for producing thorough, accurate system architecture documentation directly from source code. It covers the full lifecycle: initial codebase exploration, information synthesis, document structuring, and the art of balancing visual diagrams against prose density.

The output is a multi-document set: a main summary file with inline diagrams, supplemented by standalone Mermaid diagrams and deep-dive reference documents — all cross-linked and derived exclusively from code.

---

## Core Process

### Step 1 — Systematic Exploration

**Goal:** Read enough code to understand the system's purpose, boundaries, and internal structure without reading every file.

**Strategy: Entry-point-first, then radiate outward.**

1. **Find the entry points.** Read `bin/*`, `config.ru`, `*.gemspec`, `Rakefile`, and any boot/init files. These reveal the system's interfaces, dependencies, and startup sequence.
2. **Read the core domain logic.** Identify the main pipeline or request flow and read each class in that path end-to-end. For WL, this was: `Pipeline → Selector → Rewriter → Scaffold → Snapshot → Reviewer`.
3. **Read supporting subsystems.** After the core path is understood, branch out to supporting modules: database schemas, configuration, CLI commands, web/API layers, utility classes.
4. **Read schema/migration files in order.** Database schemas tell you the data model, constraints, and relationships — often more reliably than code comments. Read them sequentially (001, 002, ...) to understand evolution.
5. **Skim test files for behavior.** Tests reveal expected behavior and edge cases that may not be obvious from implementation alone.

**Key principle:** Don't try to understand everything before writing. Understand the skeleton, then fill in detail as you write each section. You'll naturally re-read files when documenting specific components.

### Step 2 — Information Synthesis

**Goal:** Transform raw code understanding into a structured mental model.

**Strategy: Identify the 5 axes, then write.**

Before writing anything, identify these five axes of the system:

| Axis | What to Look For | Output Artifact |
|------|-----------------|-----------------|
| **Purpose** | Gemspec summary, README, class/module comments | Section 1 of main doc |
| **Interfaces** | CLI commands, API routes, web pages, config options | Interfaces section + endpoints diagram |
| **Execution flow** | Main pipeline phases, request lifecycle, async patterns | Execution flow diagram |
| **Structure** | Module hierarchy, namespace tree, layer architecture | Call stack diagram + namespace diagram |
| **Data model** | Database tables, relationships, constraints, indexes | Schema ERD |

**Key principle:** Map each axis to a specific output artifact before writing. This prevents redundancy and ensures each diagram/document has a clear purpose.

### Step 3 — Document Architecture

**Goal:** Produce a linked set of documents that serves both quick-reference and deep-dive needs.

**Strategy: Hub-and-spoke with progressive disclosure.**

```
SYSTEM.md (hub)
├── Inline Mermaid: high-level architecture overview
├── Sections 1-12: narrative summary with links to spokes
└── Links to:
    ├── docs/sys/diagram-*.md (6 visual diagrams)
    └── docs/sys/supplemental-*.md (3 deep-dive references)
```

**Document types and their roles:**

| Type | Purpose | Audience | Length |
|------|---------|----------|--------|
| **Main summary** (SYSTEM.md) | Answer "what is this system?" in one read | New team members, stakeholders | ~200 lines |
| **Mermaid diagrams** | Show structure/relationships visually | Visual thinkers, quick reference | 1 diagram + brief table per file |
| **Supplemental docs** | Deep technical detail for specific subsystems | Engineers working in that area | 100-200 lines each |

**Key principle:** The main doc should be readable start-to-finish in 10 minutes. Anything that would make a section longer than ~20 lines should be linked out to a supplemental doc.

---

## Balancing Visual Structure and Information Density

This is the core tension. Too much visual structure (diagrams, tables, bullet lists) and the document becomes a slideshow — pleasant to skim but lacking substance. Too much prose and it becomes a wall of text — thorough but impenetrable.

### Decision Framework

```
What am I trying to convey?
│
├── Relationships / structure / flow
│   → MERMAID DIAGRAM
│   (entity relationships, call graphs, request layers, state machines)
│
├── Compact reference data (lookups, mappings, comparisons)
│   → TABLE
│   (CLI commands → descriptions, endpoints → controllers, transform types → classes)
│
├── Sequential process / narrative explanation
│   → PROSE WITH BOLD KEY TERMS
│   (how the rewriter works step-by-step, what the auto-fix loop does)
│
├── Enumerated capabilities / features
│   → BULLETED LIST WITH BOLD LEAD-IN
│   (feature lists, capability summaries)
│
└── Deep technical detail (implementation internals)
    → SUPPLEMENTAL DOC (linked, not inline)
    (byte-level rewrite algorithm, LLM prompt construction, schema migrations)
```

### Rules of Thumb

1. **One diagram per concept.** Don't split a single concept across multiple diagrams, and don't cram unrelated concepts into one diagram. The API endpoints diagram shows routes; the execution flow diagram shows the pipeline. They don't overlap.

2. **Tables for 1:1 or 1:many mappings.** When you have pairs (command → description, endpoint → controller) or small structured records, a table is denser than prose and more scannable than a list.

3. **Prose for "why" and "how."** Diagrams show "what" and "what connects to what." Prose explains why a design choice was made and how a process works step-by-step. Don't try to put process explanations into diagrams — use sequence diagrams for interactions, prose for logic.

4. **Bold the first 2-3 words of each bullet.** This creates a scannable visual rhythm. Readers can skim just the bold lead-ins to find the bullet they need, then read the full text. Example:
   - **Prism-based AST analysis** — Extracts `original_ns`, `defined_modules` from Ruby source
   - **MD5 fingerprinting** with project-scoped dedup isolation

5. **Inline diagrams for the overview, standalone for detail.** The main doc gets one inline Mermaid diagram (the high-level architecture). All other diagrams are standalone files linked from the main doc. This keeps the main doc readable while making detailed diagrams available on demand.

6. **Link, don't duplicate.** If a concept appears in a diagram, reference the diagram rather than re-explaining in prose. If a concept needs deep explanation, link to a supplemental doc rather than expanding the main doc.

7. **Code citations over paraphrasing.** When referencing specific code, cite the file path and line numbers. Don't paraphrase what the code does — point to it and explain the significance.

8. **Progressive disclosure.** The main doc answers "what is this?" Supplemental docs answer "how does X work internally?" Diagrams answer "what connects to what?" Each layer assumes the reader has consumed the previous layer.

### Anti-Patterns to Avoid

- **The Everything-Diagram:** One massive diagram with 50+ nodes trying to show the entire system. Break it into focused diagrams (API, execution flow, namespace, schema, layers).
- **The Prose-Only Doc:** No diagrams or tables. Technically complete but practically unusable for quick reference.
- **The Link Farm:** Main doc is nothing but links to other docs with no substantive content. The main doc must stand on its own.
- **The Stale Diagram:** Diagram that references code structures that no longer exist. Always derive diagrams from code, not from prior documentation.
- **The Over-Structured List:** Every paragraph converted to a nested bullet list. Use prose for narrative, lists for enumeration.

---

## Work Process Checklist

- [ ] Read entry points (bin, config.ru, gemspec, Rakefile)
- [ ] Read core domain pipeline end-to-end
- [ ] Read database schemas in migration order
- [ ] Read CLI commands and API controllers
- [ ] Read supporting subsystems (config, web, utility)
- [ ] Identify the 5 axes (purpose, interfaces, flow, structure, data)
- [ ] Draft main SYSTEM.md with inline architecture diagram
- [ ] Create focused Mermaid diagrams (one per concept)
- [ ] Create supplemental docs for deep technical detail
- [ ] Cross-link all documents (main ↔ diagrams ↔ supplementals)
- [ ] Verify all code citations reference real file paths
- [ ] Verify all diagram elements trace to actual code

---

## Reference Implementation

A complete implementation of this skill was applied to the **WhiteLabel (WL)** codebase — a Ruby-based namespace-management agent and rapid prototyper.

### Output Structure

```
docs/
├── SYSTEM.md                              # Main hub document (~200 lines)
└── sys/
    ├── diagram-api-endpoints.md           # API routes + controller mapping
    ├── diagram-execution-flow.md          # 3-phase pipeline + async job sequence
    ├── diagram-call-stack.md              # Full module hierarchy + call paths
    ├── diagram-namespace-structure.md     # Module tree + stack layers + catalog tree
    ├── diagram-schema-erd.md              # Primary + codegraph database ERDs
    ├── diagram-layers-services.md         # Request layers + SSE bus + job registry
    ├── supplemental-pipelines.md          # Phase A/B/C internals + transform engine
    ├── supplemental-interfaces.md         # CLI + API + Web + Server + Config
    └── supplemental-codegraph.md          # Scanner + importer + query API
```

### What Each Artifact Demonstrates

| Artifact | Demonstrates |
|----------|-------------|
| `SYSTEM.md` | Hub-and-spoke structure; inline overview diagram; progressive disclosure via links; tables for use cases and capabilities; bold-lead-in bullets for features |
| `diagram-api-endpoints.md` | Mermaid graph for route dispatch; table for endpoint reference; clean separation of visual + tabular |
| `diagram-execution-flow.md` | Flowchart for phase pipeline; sequence diagram for async interactions; subgraph grouping by phase |
| `diagram-call-stack.md` | Large module hierarchy graph with subgraph grouping by layer; key call paths as indented code blocks |
| `diagram-namespace-structure.md` | Multiple focused diagrams (module tree, stack layers, catalog tree, state diagram) in one file; each answers a different structural question |
| `diagram-schema-erd.md` | ERD entity diagrams for two databases; index/constraint reference table; relationship lines with cardinality |
| `diagram-layers-services.md` | Request processing graph; SSE bus detail; job registry flow; stack layer architecture; library tier system — five distinct diagrams for five distinct concerns |
| `supplemental-pipelines.md` | Deep technical detail on each pipeline phase; transform type reference table; process explanations in prose |
| `supplemental-interfaces.md` | CLI command tables; API endpoint reference; configuration layer breakdown |
| `supplemental-codegraph.md` | Subsystem deep-dive; query method table; rake task reference |

### Key Decisions in the WL Implementation

1. **Six diagrams, not one.** The initial temptation was a single "architecture diagram." Instead, six focused diagrams each answer one question: "What are the API routes?", "How does execution flow?", "What's the module hierarchy?", "What's the namespace structure?", "What's the database schema?", "What are the layers and services?"

2. **Three supplemental docs, not inline sections.** Pipeline internals, interface details, and codegraph subsystem would have inflated SYSTEM.md to 600+ lines. Linking them out keeps the main doc at ~200 lines while preserving full detail.

3. **Tables for reference data, prose for process.** The CLI commands, API endpoints, transform types, and database indexes are all tables — they're lookup data. The rewriter algorithm, auto-fix loop, and placement modes are prose — they're process explanations.

4. **Bold lead-ins for capability lists.** The featureset section uses bold-lead-in bullets (`**Prism-based AST analysis** — ...`) creating a scannable rhythm for ~40 capabilities across 8 categories.

5. **Derived from code only.** All content traces to specific source files. No existing prose documentation was used, as it was outdated. This ensures the documentation matches the actual implementation.

---

## Agent Interaction Instructions

1. When asked to document a codebase's architecture, follow the Core Process (Steps 1-3) in order.
2. Always start with entry points — never begin reading random files.
3. Map the 5 axes before writing anything. If you can't fill all 5, you haven't read enough code yet.
4. Use the Decision Framework for every piece of information: diagram, table, prose, list, or supplemental doc.
5. Keep the main summary document under ~200 lines. Link out anything that would push it longer.
6. One diagram per concept. If a diagram has more than ~25 nodes, split it.
7. Cite real file paths with line numbers, never paraphrase code locations.
8. Never use existing prose documentation as a source — derive from code. Existing docs are often stale.
9. Cross-link all documents bidirectionally: main → diagrams, main → supplementals, and back.
10. Run through the Work Process Checklist before declaring the task complete.
