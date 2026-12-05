# The store across sessions: a plan

**Status:** proposal (2026-12-05, the main session), for review by a Fable agent before it is built. Not normative.

The user (2026-12-05): "Build it. Make a detailed plan and have a Fable agent review the plan. Then implement it yourself without further agents." "It" is the cache across sessions ([facts §12](../reference/facts.md#12-package-images), "A store across sessions", Optional; [compiler §9](../reference/compiler.md#9-images-and-the-machine-code-cache)), after E-554 showed what it would serve: of the 6.6 s that the forks' REPL session compiles under `--compile-by-facts=all` with upstream CSV and DataFrames as they are, 5.8 s is deep-G2 code compiled per type at the session's data types, compiled again in every session.

## 1. What it must do, and the measure of done

- **The goal (G-3):** what a session compiles, and no image holds, is kept for the next session, where it is used if and only if it is still right. Right means facts §12's rule: its edges verify in the new session by Julia's own validation of loaded code, and its content is the content it was compiled from.
- **Done when:**
  - the REPL session of E-553 under `all` (upstream CSV and DataFrames as they are) runs a second time, after the store has been written, in markedly less than its first run's 8.2 s: the bound is about 2.5 s (start, imports, 0.8 s of code outside the deep class, the work);
  - its digests equal the product setting's (the check of E-553 (3));
  - an unrelated change to the environment (a package added that the stored code does not name) leaves the store in use;
  - a change that matters (a stakeholder's new method at a stored fact; a dependency rebuilt) makes the affected code compile again and never run stale: the validation refuses it, and a gate shows it;
  - the gates (97 and 9), the library's suite, and the product setting with the store off are unchanged.

## 2. The vehicle: images the session writes, keyed by the images they depend on

**Why images.** Julia loads machine code only from images. An image refers to the code and types of the images it depends on by those images' identity (a build id each) and offsets into them, and its loader validates every external CodeInstance's edges against the session's method table (`verify_method_graph`, compiler §9). A store built on Julia's image writer and loader inherits the relocation of machine code, the insertion with backedges, the world ranges from validation, and the refusal of anything stale, with no new mechanism for any of them. A store of machine code independent of the images it calls into would need a new linker (embedded pointers, the GOT slots of imaging mode, relocation by stable name): a project of its own, not a step.

**The key.** A store entry is an image of one synthetic module whose only content is a workload of `precompile` calls. Its key is the set of package images its code names, each by its `PkgId` and build id, plus the Julia build (the system image's checksum) and the cache flags. So:
- it is not keyed by the environment or the load order: two sessions whose environments differ in packages the entry does not name share it (the environment-keyed cache W-62 was retired for this, alternatives §7);
- it is keyed by the images, which change when a package is precompiled again, even with the same source. Surviving a rebuild needs the content digests of compiler C-52 and a loader not tied to build ids; that stays the reference's refinement, recorded as a deviation (§5);
- whether its code is still right in a session is decided by the validation at load, as for any image's external code (facts §12): a new method that wins at a fact the code rests on, a pirate, a membership, or a method deleted ends the affected CodeInstances at load, and the session compiles them again.

**What is stored.** A *root* is a CodeInstance the session compiled at run time (a dispatch found no machine code; `jl_compile_method_internal` compiled it). The store records roots, not every callee: replaying a root's `precompile` in the writer infers and compiles everything below it, as the session did. A root is recorded when, at the session's exit:
- it is still valid (`max_world` is the latest), of Julia's own owner (`owner === nothing`), and has machine code;
- it carries the G2 bit (deep G2, compiler §3.2): only code no unrelated load can end is worth keeping across sessions (facts §2.2); code outside the class would be refused at the next load as often as not;
- its signature names no type or function of `Main` or of an anonymous module, has no free type variables, and is no opaque closure's: such code cannot be named in another process;
- its policy is the one `precompile` gives it in the writer (§3.3): under `all` code compiled by facts; in the product setting a facts method's facts code or a neutral method's plain code. A root of a method that takes its caller's policy, compiled by facts in the product setting, is not recorded (counted);
- its signature prints and parses back (`sprint(show, sig)` with `:module => Core`), and every module it names is a package's (an extension counts as its parent with its triggers, §3.2).

**When it is used.** After a package load, every entry whose key's images are all loaded, with the build ids the key names, is loaded. Loading it inserts its external CodeInstances after validation, as any image's; the next dispatch finds machine code.

## 3. The parts

### 3.1 Recording the roots (runtime, `src/gf.c`)

- A list `jl_session_roots` (a `jl_array_t` of CodeInstances, rooted for the GC beside `jl_newly_inferred`), on when the store is on (§3.6), off otherwise: no cost in a session without the store but one branch.
- Appended in `jl_compile_method_internal`, where `record_precompile_statement` is called after a compile (`did_compile && codeinst->owner == jl_nothing`), under its lock. Not while an image is written (`jl_generating_output()`).
- `jl_session_roots_get()` returns the list to Julia; it is read at exit.

### 3.2 The key of a root (Base, `base/sessionstore.jl`, a new file)

- The modules a root names: the module of its method, and of every type and function in its signature at any depth (parameters, `Type{T}`'s `T`, a value parameter's type), each reduced to its root module (`moduleroot`).
- Julia's own modules (Core, Base, and the standard libraries in the system image) are the system image; a standard library loaded from a package image is a package.
- An extension module counts as its parent with its triggers (`EXT_PRIMED`), so that loading them brings it.
- The key: the sorted set of `PkgId => build id` of the packages, the system image's checksum, the cache flags and the setting. Its name: a hash of it. A root whose modules include `Main`, an anonymous module, or a module that is no package is not recorded.
- The roots are grouped by key: one entry per key.

### 3.3 Writing an entry (Base, at exit, in a detached process)

- **At exit** (`atexit`), if roots were recorded: the session groups them, merges each group's statements with the entry's existing list (`<key>.sigs`, one `precompile` statement a line), and, where the list grew, writes it and starts one detached writer process (niced, its own log) for the keys that grew. The session's exit waits for nothing but writing the lists.
- **The writer** (`julia --startup-file=no -e 'Base.SessionStore.write_entries(...)'`, with the session's setting, depot path and load path) runs, per key, under a lock file (`O_EXCL`, removed at the end; a stale lock older than an hour is broken):
  - it writes the entry's source, `<key>.jl`: `module __SessionStore_<key>`, a `const` binding per package of the key (`Base.require(PkgId(...))`), then each statement in a `try`, so that a statement that no longer parses or resolves is skipped;
  - it calls `Base.create_expr_cache` with the key's packages as `concrete_deps` (their exact builds), to `<key>.ji.tmp` and `<key>.so.tmp`, and renames both into place. The child runs the module under the session's setting (`julia_cmd` passes `--compile-by-facts`), so `precompile` compiles each root in the policy the session compiled it in (§2), and the image keeps every external CodeInstance a `precompile` call marked (`JL_MI_FLAGS_MASK_PRECOMPILED`, `queue_external_cis`).
- **Where:** `DEPOT_PATH[1]/compiled/v1.13[-facts]/sessionstore/`: the setting's own directory, as its package images (compiler §2.5). Per key: `<key>.sigs`, `<key>.jl`, `<key>.deps` (the key in text, to decide loading without opening the image), `<key>.ji`, `<key>.so`.
- **Bounded:** at most 10,000 statements a key (the oldest dropped), and the store's size capped (512 MB by default); the least recently loaded entries go first.

### 3.4 Loading an entry (Base, `run_package_callbacks`)

- After each package load, and once at the first package load for the key of the system image alone: every entry whose `<key>.deps` names only loaded packages with matching build ids, and that was not loaded yet, is loaded.
- Loading checks the header's required modules against the loaded ones (a check that loads nothing: an entry whose requirement is not loaded with its build id is skipped, never the cause of a load) and calls `_include_from_serialized(pkg, path, ocachepath, depmods; register = false)`: the store's module is no package, triggers no callback and no extension.
- A failure to load an entry is a debug message, never an error: the session compiles as without the store.

### 3.5 What changes for code that does not use the store

- With the store off: one branch at each run-time compile; nothing at load or exit.
- With it on: the roots' list, the check after each load (a directory read once per session, then a lookup per load), the entries' loads, the lists written at exit, a detached writer.

### 3.6 Switches

- `JULIA_SESSION_STORE=1` on, `0` off; the default: on under the setting `all`, off in the product setting, whose package images hold the facts code of trait packages and whose plain code is mostly outside the deep class. A command-line spelling is not added now.
- `Base.SessionStore.clear()` removes the store of the current setting; `Base.SessionStore.info()` lists its entries.

## 4. Checks

- **Gates** (`experiments/implementation/gates/`), each one process:
  - `n61_store_roundtrip`: a package with a parametric function, a session under `all` calling it at a type of a second package; after the writer, a second session loads the entry and compiles none of those roots (the trace is empty for them).
  - `n62_store_refuses_stale`: as above, then a third package that adds a winning method at a stored fact; the session loads the entry, the validation ends the affected CodeInstance, the call computes the new method's result.
  - `n63_store_unrelated`: an environment with one more package the entry does not name still loads it.
  - `n64_store_off`: with `JULIA_SESSION_STORE=0` nothing is recorded or written.
- **E-555** (registered before the run): the REPL session of E-553 under `all`, first and second run with the store, and with it off; its digests against the product setting's; what the second run still compiles, by class (the census of E-554); the store's size and the writer's time.
- The gates and the library's suite on the head; the product setting with the store off within its spread on the forks' session.

## 5. The references

- [facts §12](../reference/facts.md#12-package-images), "A store across sessions": Implemented, but for a deviation: an entry is keyed by the images it names (a dependency's rebuild empties it) where the reference keys it by content.
- [compiler §9](../reference/compiler.md#9-images-and-the-machine-code-cache): the store as images of the session's roots, its key, recording, writing, loading; the record's stable identities (C-52) stay the refinement.
- [the goals](../goals.md), G-3; [the state](../state.md); the decision log (§15 or §18); the alternatives (the content-keyed loader not built now, with the reason); the build notes; TRY.md (what a second session gives).

## 6. Risks and how each is met

| Risk | Met by |
|---|---|
| A statement prints in a form that does not parse or resolve in the writer (generated names, types of a module the key misses) | each statement in a `try`; the count of skipped statements in the writer's log; a root naming a module outside the key is not recorded |
| The writer's replay compiles a different instance than the session did (another policy, inference at another world, a pirate loaded only in the session) | the policy is checked when recorded (§2); the validation at load refuses an instance whose edges do not hold; a statement whose root is not kept is a miss, not a fault |
| Two sessions write the same key at once | the lock; the atomic rename of the image pair; the list merged under the lock |
| A loaded entry makes the session slower (validation cost, many small entries) | one entry per key; the load's time measured in E-555; entries loaded only when every package of the key is loaded |
| The store grows without bound | the caps of §3.3 |
| A stale entry runs | impossible by construction: the build ids in the key, and the validation of every external CodeInstance at load; gate `n62` |
| Code outside the deep class is stored and ended at the next load | not recorded (the G2 bit) |

## 7. Not in this plan

- Content keys that survive a dependency's rebuild, and reuse across environments whose package images differ (compiler C-52 and a loader of its own).
- The session's own code (`Main`): it has no stable name across sessions.
- Recording in the product setting by default.
