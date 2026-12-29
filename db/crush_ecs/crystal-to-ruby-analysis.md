---
type: report
name: crystal-to-ruby-analysis
title: Crystal-to-Ruby Conversion Analysis
description: Feasibility assessment and dependency mapping for converting the Prism game engine and Crash ECS framework from Crystal to functional Ruby
date: 2026-08-22
version: 0.1.0
status: draft
tags: crystal, ruby, port, ecs, game-engine, opengl
---

# Crystal-to-Ruby Conversion Analysis

## Executive Summary

The codebase consists of two Crystal projects mechanically converted to syntactically-similar Ruby:

- **crash-master** — An Entity-Component-System (ECS) framework (~6 source files, ~400 lines)
- **prism-master** — A 3D game engine built on Crash + OpenGL (~82 source files, ~3000+ lines)

The conversion is **syntactically valid Ruby but not semantically functional**. The find/replace approach caught the surface syntax but missed deep language semantics. There is genuine value here — the architecture is sound and the ECS layer is close to runnable — but the OpenGL/rendering layer requires substantial rework.

---

## 1. Crystal Dependencies → Ruby Gem Mapping

### 1.1 `event_handler` (crystallabs/event_handler)

**Used in:** `crash/entity.rb`, `crash/engine.rb`

**What it does:** Provides `event` declarations, `emit`, `on`, `off` — a typed pub/sub system.

**Crystal pattern:**
```crystal
include EventHandler
event ComponentAddedEvent, entity = Crash::Entity, component_class = Crash::Component.class
emit ComponentAddedEvent, self, component_class
entity.on(Crash::Entity::ComponentAddedEvent) do |e| ... end
```

**Ruby replacements:**

| Gem | Notes |
|-----|-------|
| **`observable`** (stdlib) | Ruby's built-in `Observable` module. Simple but limited — no typed events, single `update` callback. |
| **`dry-events`** | Most direct replacement. Publish/subscribe with named events. From dry-rb ecosystem. |
| **`wisper`** | Broadcast events from objects, listeners subscribe. Clean, lightweight. Very close fit. |
| **`ruby-event`** | Simple event system. |
| **Hand-rolled** | A ~30-line `EventEmitter` module with `on`/`emit`/`off` would cover everything Crash needs. Honestly the best option given the simplicity. |

**Recommendation:** **Hand-roll a simple EventEmitter module** or use **`wisper`**. The event usage is simple (3 event types in Entity, 1 in Engine) and doesn't need typed parameters. A hand-rolled module gives you exact API compatibility with minimal code.

**Effort:** Low. ~50 lines of Ruby to replace the entire `event_handler` dependency.

---

### 1.2 `render_loop`

**Used in:** `prism/engine.rb`, `prism/clock.rb`, input handling

**What it does:** Abstract game loop — provides `Tick`, `Input`, `Size`, frame timing, window management abstraction.

**Crystal pattern:**
```crystal
class Engine < RenderLoop::Engine
  def tick(tick: RenderLoop::Tick, input: RenderLoop::Input)
```

**Ruby replacements:**

| Gem | Notes |
|-----|-------|
| **`gosu`** | Complete 2D game framework. Has its own loop, window, input. Would replace both `render_loop` AND the GLFW adapter. But it's 2D-focused (though it supports OpenGL). |
| **`ruby2d`** | Simple 2D game framework. Similar to Gosu but simpler. |
| **`mittsu`** | 3D engine for Ruby (Three.js-inspired). Already has scene graph, meshes, materials, shaders. **This is the most interesting option** — it could replace much of Prism's rendering layer. |
| **Hand-rolled** | A simple game loop is ~20 lines: `loop { calculate_dt; process_input; update; render; sleep }`. The complexity is in the windowing/input, not the loop itself. |

**Recommendation:** For a functional experiment, **`mittsu`** is the strongest candidate — it's a 3D engine that already wraps OpenGL. Alternatively, hand-roll the loop and use **`opengl`** gem directly (see below).

**Effort:** Medium. The loop itself is trivial; the integration with windowing/input is where the work is.

---

### 1.3 `lib_gl` (Crystal OpenGL bindings)

**Used in:** `prism/shader/compiled_program.rb`, `prism/shader/loader.rb`, `prism/model/model.rb`, `prism/texture/texture.rb`, `prism/engine.rb`, many stdlib files

**What it does:** Crystal's `lib` binding to OpenGL C functions. Provides `LibGL.create_program`, `LibGL.viewport`, etc.

**Crystal pattern:**
```crystal
LibGL.viewport(0, 0, width, height)
LibGL.draw_elements(LibGL::TRIANGLES, count, LibGL::UNSIGNED_INT, offset)
```

**Ruby replacements:**

| Gem | Notes |
|-----|-------|
| **`opengl`** | Ruby bindings for OpenGL via FFI. Provides `GL.*` namespace. Direct 1:1 mapping possible: `LibGL.viewport` → `GL.Viewport`. |
| **`opengl-core`** | Another FFI-based OpenGL binding, more modern API. |
| **`ffi-opengl`** | FFI-based, includes GLFW bindings too. |
| **`mittsu`** | Abstracts OpenGL away entirely. If you use mittsu, you don't need raw OpenGL. |

**Recommendation:** **`opengl`** gem (or `ffi-opengl`) for a direct port. The API mapping is mechanical: `LibGL.function_name` → `GL.FunctionName`. Crystal's `LibGL::CONSTANT` → Ruby's `GL::CONSTANT`.

**Key differences:**
- Crystal's `pointerof(var)` → Ruby FFI `memory_pointer` or `FFI::MemoryPointer`
- Crystal's `out var` → Ruby FFI `:pointer` params or `FFI::MemoryPointer.new`
- Crystal's `to_unsafe` → Ruby FFI handles this via `to_ptr`
- Crystal's `Pointer(Void).new(0)` → Ruby FFI `FFI::Pointer::NULL`

**Effort:** Medium-High. ~15+ files use LibGL. Each needs mechanical translation but the pointer/output-parameter patterns require care.

---

### 1.4 `annotation` (Crystal annotations)

**Used in:** `prism/shader/uniform_struct.rb`, `prism/camera.rb`, `spec/spec_helper.rb`

**What it does:** Crystal's annotation system — `@[Shader::Field]`, `@[Shader::UniformStruct::Options]`. Used for metaprogramming-based serialization of uniform structs.

**Crystal pattern:**
```crystal
annotation Field; end
@[Shader::Field(name: "position")]
@pos = Vector3f.new
```

**Ruby replacements:**

| Approach | Notes |
|----------|-------|
| **No direct equivalent** | Ruby doesn't have annotations. Closest is method-level metadata via class methods or DSL. |
| **DSL approach** | Replace annotations with class-method DSL: `field :pos, name: "position"` |
| **`dry-types` / `dry-struct`** | Could model uniform structs as typed structs with serialization. |

**Recommendation:** **Rewrite as a DSL**. The `UniformStruct` module uses Crystal macros (`{% for ivar in @type.instance_vars %}`) to introspect annotated fields at compile time. In Ruby, you'd replace this with a `field` class method that registers fields, then `to_uniform` iterates the registered fields. This is a **fundamental rewrite** of `uniform_struct.rb`, not a port.

**Effort:** High. The `uniform_struct.rb` file is ~170 lines of Crystal macro code. The Ruby version would be ~80-100 lines but requires completely different architecture (runtime introspection vs compile-time macros).

---

### 1.5 `baked_file_system`

**Used in:** `spec/spec_helper.rb`

**What it does:** Embeds files at compile time so they're available as an in-memory filesystem.

**Crystal pattern:**
```crystal
class DemoStorage
  extend BakedFileSystem
  bake_folder "./storage"
end
```

**Ruby replacements:** Not needed. Ruby doesn't have a compile step. Just read files from disk at runtime. Replace `DemoStorage.get(path)` with `File.read(path)`.

**Effort:** Trivial.

---

### 1.6 `matrix` (Crystal standard library)

**Used in:** `prism/maths/matrix4f.rb`

**What it does:** Crystal's `Matrix` type from the standard library.

**Ruby replacements:**

| Gem | Notes |
|-----|-------|
| **`matrix`** (stdlib) | Ruby also has a `Matrix` class in the standard library! Very similar API. `Matrix.build(4, 4) { |r, c| ... }` |

**Recommendation:** Ruby's `matrix` stdlib is nearly identical. The API mapping is straightforward:
- `Matrix.new(4, 4)` → `Matrix.build(4, 4) { |r, c| ... }`
- `matrix[row, col]` → same in Ruby
- `matrix * other` → same in Ruby

**Effort:** Low. Mostly mechanical API differences.

---

## 2. Crystal Language Features → Ruby Equivalents

### 2.1 Type Annotations in Method Signatures

**Everywhere.** The find/replace converted `def foo(x : Int32)` to `def foo(x: Int32)` or `def foo(x = Int32)`, which in Ruby means `Int32` is a **default value** (a class object), not a type constraint.

**Fix:** Remove all type annotations. Ruby is dynamically typed.

```ruby
# Crystal: def add(component = Crash::Component, component_class = Crash::Component.class)
# Ruby:    def add(component, component_class = nil)
```

**Effort:** High volume but mechanical. Every method signature needs cleanup.

---

### 2.2 `abstract class`

**Used in:** `crash/component.rb`, `crash/system.rb`, `prism/texture/texture.rb`

**Fix:** Remove `abstract`. For enforcement, raise `NotImplementedError` in methods that must be overridden.

```ruby
class Component; end  # just a base class

class System
  def update
    raise NotImplementedError, "System subclasses must implement #update"
  end
end
```

**Effort:** Low.

---

### 2.3 `Struct.new` (Crystal struct vs Ruby struct)

**Used in:** `prism/clock.rb` (`Struct.new(Clock)`), `prism/maths/quanternion.rb` (`Struct.new(Quaternion)`)

**Problem:** In Crystal, `Struct.new(Clock)` defines a value-type struct. The find/replace turned these into Ruby `Struct.new(:Clock)` calls which create a completely different thing (a Ruby Struct class with a single member named `:Clock`).

**Fix:** Convert to regular Ruby classes. Crystal structs are value types with automatic accessors; in Ruby, just use classes with `attr_accessor`.

**Effort:** Low-Medium. A handful of files.

---

### 2.4 `typeof()` and `.class` type arguments

**Used in:** `crash/entity.rb` (`typeof(component)`), `crash/engine.rb` (`Crash::Component.class`)

**Problem:** Crystal's `typeof()` returns the compile-time type. `Crash::Component.class` means "the class object itself." In Ruby, `component.class` gives you the class, and classes are first-class objects.

**Fix:** `typeof(component)` → `component.class`. `Crash::Component.class` → `Crash::Component` (it's already the class object in Ruby).

**Effort:** Low. Mechanical replacement.

---

### 2.5 Crystal Macros (`macro`, `{% %}`, `{{ }}`)

**Used in:** `prism/reference_pool/reference_pool.rb` (`macro create_persistent_pool`), `prism/shader/uniform_struct.rb` (extensive macro iteration)

**Problem:** Crystal macros run at compile time and can introspect types, iterate instance vars, generate code. Ruby has no equivalent.

**Fix for `reference_pool.rb`:** Replace the macro with a class method that uses Ruby metaprogramming:

```ruby
def self.create_persistent_pool(type, &block)
  # Use class-level instance variable to store the pool
  @pool = ReferencePool.new(&block)
  define_method(:pool) { @pool }
  define_singleton_method(:pool) { @pool }
end
```

**Fix for `uniform_struct.rb`:** Complete rewrite using a DSL pattern (see §1.4 above).

**Effort:** Medium-High. These are the most non-trivial parts of the conversion.

---

### 2.6 `def_equals`

**Used in:** `prism/maths/quanternion.rb`

**Fix:** Replace with explicit `==` and `hash` methods (which are already partially present).

**Effort:** Trivial.

---

### 2.7 Pointers and C interop

**Used in:** `prism/model/model.rb`, `prism/shader/loader.rb`, `prism/texture/texture.rb`

**Crystal patterns:**
- `pointerof(var)` → Ruby FFI: `FFI::MemoryPointer`
- `out var` → Ruby FFI: pass a `:pointer` and read back
- `Pointer(Void).new(0)` → `FFI::Pointer::NULL`
- `String.new(ptr)` → `ptr.read_string`
- `text.to_unsafe` → `text` (FFI handles conversion via `to_ptr`)

**Effort:** Medium. Present in ~8-10 files, each needs careful FFI translation.

---

### 2.8 `finalize` methods (GC finalizers)

**Used in:** `prism/model/model.rb`, `prism/shader/compiled_program.rb`, `prism/texture/texture.rb`

**Problem:** Crystal's `finalize` is called by the GC. Ruby's `ObjectSpace.define_finalizer` is the equivalent but has different semantics (can't reference the object being finalized, only its ID).

**Fix:** Use explicit resource management (e.g., `close`/`dispose` methods) or wrap in a `WeakRef` + finalizer proc. For a game engine, explicit cleanup is better anyway.

**Effort:** Medium. Architectural decision about resource lifecycle.

---

## 3. What Has Value (Layer by Layer)

### Layer 1: Crash ECS Framework — HIGH VALUE, LOW EFFORT

The Crash framework (`crash-master/`) is the most portable part:
- 6 files, ~400 lines
- Only external dependency is `event_handler` (easily replaced)
- The ECS pattern (Entity/Component/System/Family) is pure OO logic
- Architecture is clean and well-understood

**Estimated effort to make functional:** ~1-2 hours
- Replace `event_handler` with hand-rolled EventEmitter (~50 lines)
- Fix type annotations in method signatures (~30 min)
- Fix `abstract class` → regular class with `NotImplementedError`
- Fix `typeof()` → `.class`
- Fix `Hash(Crash::Component.class, Crash::Component)` → `Hash`
- Write a Gemfile, fix require paths

**This could be a genuinely useful Ruby ECS gem.** Ruby doesn't have a lot of great ECS libraries. A working `crash` gem would fill a real niche.

### Layer 2: Math Library — HIGH VALUE, LOW EFFORT

`prism/maths/` (Vector2f, Vector3f, Matrix4f, Quaternion, Angle):
- ~12,000 lines of pure math
- Only dependency is Crystal's `Matrix` stdlib (Ruby has equivalent)
- The algorithms (quaternion slerp, matrix transformations, vector ops) are language-agnostic
- Already has operator overloading via `def +`, `def *`, etc. (works in Ruby)

**Estimated effort:** ~1 hour
- Fix `Matrix.new(4,4)` → `Matrix.build(4,4) { ... }`
- Fix `Struct.new(Quaternion)` → regular class
- Fix `Math.max` → `[a, b].max`
- Fix `def_equals` → explicit `==`
- Fix type annotations in signatures

**This is valuable.** A clean 3D math library for Ruby is useful beyond just game engines.

### Layer 3: Shader System — MEDIUM VALUE, HIGH EFFORT

`prism/shader/` (Loader, CompiledProgram, UniformStruct, GLSLStruct):
- The shader loading/parsing logic (regex-based attribute/uniform extraction) is portable
- The `UniformStruct` macro system requires complete rewrite
- Heavy OpenGL dependency via `LibGL`

**Estimated effort:** ~4-6 hours
- Rewrite `UniformStruct` as a DSL
- Port `LibGL` calls to `opengl` gem
- Handle FFI pointer patterns in shader compilation

**Value:** Medium. The shader parsing logic is reusable, but the UniformStruct system is the hardest part and most Crystal-specific.

### Layer 4: Rendering/Model/Texture — LOW VALUE, HIGH EFFORT

`prism/model/`, `prism/texture/`, `prism/adapter/`:
- Deeply tied to OpenGL via FFI
- Finalizer-based resource management needs rethinking
- GLFW adapter needs Ruby equivalent (`glfw` gem or `ffi-opengl`)

**Estimated effort:** ~8+ hours
- Every `LibGL` call needs FFI translation
- Resource lifecycle needs explicit management
- Window creation/input handling needs complete rewrite

**Value:** Low for a port. **High if you use `mittsu`** which already provides model/mesh/texture/material abstractions.

### Layer 5: Stdlib Game Systems — MEDIUM VALUE, MEDIUM EFFORT

`prism/stdlib/` (render system, input system, terrain, skybox, free-look, free-move, etc.):
- These are the actual game logic — they're the "demo" of the engine
- They depend on everything below them (Crash, math, shaders, models, textures)
- The logic itself (movement, camera controls, lighting) is portable in concept

**Estimated effort:** Depends entirely on layers 3-4. If using `mittsu`, many of these become thin wrappers.

---

## 4. Recommended Path Forward

### Option A: "Crash ECS + Math Library" (Pragmatic, ~3-4 hours total)

Port just the two most valuable layers:
1. **Crash ECS** → functional Ruby gem
2. **Prism::Maths** → functional Ruby math library

Leave the rendering layer as a reference/design document. This gives you:
- A working ECS framework for Ruby (rare and useful)
- A 3D math library (vectors, matrices, quaternions)
- The architectural blueprint for the full engine

### Option B: "Full Engine via Mittsu" (Ambitious, ~20-30 hours)

Use `mittsu` as the rendering foundation:
1. Port Crash ECS (same as Option A)
2. Port Prism::Maths (same as Option A) — or use mittsu's built-in math
3. Replace the entire `LibGL`/shader/model/texture layer with mittsu abstractions
4. Port the stdlib game systems as mittsu scenes/objects
5. Rewrite `Prism::Engine` as a mittsu application

This gives you a functional 3D game engine in Ruby, but it's more of a "reimplementation guided by the Crystal architecture" than a port.

### Option C: "Direct Port with FFI" (Faithful, ~40+ hours)

Replace each Crystal dependency with its Ruby FFI equivalent:
1. Port Crash ECS
2. Port Prism::Maths
3. Replace `LibGL` with `opengl` gem (mechanical but tedious)
4. Replace `render_loop` with hand-rolled loop + `glfw` gem
5. Rewrite `UniformStruct` macros as DSL
6. Handle all pointer/FFI patterns
7. Rework finalizers

This is the most work but preserves the original architecture most faithfully.

---

## 5. Summary Table

| Component | Files | LOC (approx) | Crystal Dependencies | Ruby Effort | Value |
|-----------|-------|------|---------------------|-------------|-------|
| Crash ECS | 6 | 400 | event_handler | Low | **High** |
| Prism::Maths | 6 | 12,000 | matrix stdlib | Low | **High** |
| Prism::Shader | 6 | 18,000 | lib_gl, annotation, macros | High | Medium |
| Prism::Model | 4 | 5,000 | lib_gl | Medium | Low |
| Prism::Texture | 8 | 8,000 | lib_gl | Medium | Low |
| Prism::Adapter | 3 | 500 | render_loop, glfw | Medium | Low |
| Prism::Stdlib | 20+ | 15,000 | everything | High | Medium |
| Prism::Engine | 3 | 2,000 | render_loop, crash | Medium | Medium |

---

## 6. Key Syntax Issues in Current Code (from find/replace)

The mechanical find/replace introduced several systematic problems:

1. **`=` instead of `:` in type annotations** — `def foo(x = Int32)` makes `Int32` a default value, not a type. Every method signature is affected.

2. **`Struct.new(ClassName)` misuse** — Crystal's struct definition became Ruby struct creation with a symbol member. Affects `Clock` and `Quaternion`.

3. **`include EventHandler` without the module** — The `event_handler` gem is commented out but `include EventHandler` and `emit`/`on` calls remain.

4. **`typeof(component)` left as-is** — This is valid Ruby syntax but returns `Nil` (typeof isn't a Ruby method). Should be `component.class`.

5. **`abstract` keyword** — `abstract class Component` is two statements in Ruby: `abstract` is a no-op method call, then `class Component`. Needs removal.

6. **`getter`/`setter` macros** — Crystal's `getter name` generates an attr_reader. The find/replace left some as `getter name` (not valid Ruby) and converted others to `attr_reader`. Inconsistent.

7. **`def method = ReturnType`** — Crystal's return type syntax `def foo = Int32` became Ruby's default value syntax. All return type annotations need removal.

8. **Splat with type** — `*components = Crash::Component.class` is not valid Ruby splat syntax. Should be `*components`.

---

## 7. Conclusion

**Yes, there is real value here.** The Crash ECS framework and the Prism math library are the crown jewels — they're clean, well-architected, and highly portable. Ruby lacks good options in both spaces.

The rendering layer is harder to justify porting directly (FFI + OpenGL is painful in any language), but the architecture and shader parsing logic are valuable as reference material.

**Recommended starting point:** Get Crash working as a standalone Ruby gem first. It's the smallest, most self-contained, and most immediately useful piece. Then add the math library. That gives you a functional foundation in ~3-4 hours of work, and you can decide from there whether to tackle the rendering layer.
