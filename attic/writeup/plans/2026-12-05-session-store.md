# The store across sessions: a plan

**Status:** done (2026-12-05): built in julia `next` 3eb54c7e98 and e5cc147d17, measured in E-555. Revision 2, after [the review](../reviews/2026-12-05-session-store.md) by a Fable agent; built by the main session alone (W-178). Not normative. Revision 1 is in git (015d4d4); §8 maps each finding of the review to its change.

The user (2026-12-05): "Build it. Make a detailed plan and have a Fable agent review the plan. Then implement it yourself without further agents." "It" is the cache across sessions ([facts §12](../reference/facts.md#12-package-images), "A store across sessions"; [compiler §9](../reference/compiler.md#9-images-and-the-machine-code-cache)), after E-554: of the 6.6 s that the forks' REPL session compiles under `--compile-by-facts=all` with upstream CSV and DataFrames as they are, 5.8 s is deep-G2 code compiled per type at the session's data types, compiled again in every session.

## 1. What it must do, and the measure of done

- **The goal (G-3):** what a session compiles at run time, and no image holds, is learned, and compiled for later sessions ahead of them; a later session uses it if and only if Julia's validation of loaded code accepts it.
- **What it keeps, honestly:** not the session's machine code (the JIT's, with embedded pointers) but a *list* of the roots it compiled, from which a writer compiles an image ahead of the next session. An image lives as long as the builds of every package image in its packages' closure; the list outlives them, and a later session that finds a list without an image for its builds has the writer compile one.
- **Done** is measured by E-555 (registered before its run, [the registry](../record/experiments.md)), against plain Julia (vanilla v1.13.2) and pandas, with the first run under `all` as a control:
  - the REPL session of E-553 under `all`, run again after the store holds it; **a second run above 4 s, or an empty session's start more than 50 ms above its 0.22–0.23 s, changes the design** (the store does not pay, or costs every session);
  - a different session after it (E-554's frames work after the REPL session) and an empty session with the store filled;
  - per arm: the entries loaded, their load and validation time, the instances refused, what is still compiled by class; the writer's time, the time of exit;
  - the digests equal the product setting's.
- **Correctness:** gates (§4): an entry refused where a winning method, a membership, a deleted method or a redefined binding changes a fact it rests on; a package's image written in a process with the store on names no store module.

## 2. The vehicle

**Images,** because Julia loads machine code only from images, and its loader validates every external CodeInstance of an image against the session's method table before it is inserted (`verify_method`, `insert_backedges`): absence edges, positive memberships (an `invoke` edge at the membership's method), bindings and the policy bit included (the review, section 2). A store independent of the images it calls into needs a linker of its own: not this plan.

**The list is the store; the image is its cache** (the review's finding 10):
- **A list** holds `precompile` statements, one per recorded root, each with the root's compile time. It is named by its *key*: the sorted `PkgId`s of the packages its code names, no build id; plus the setting (the directory), the cache flags and the CPU target.
- **An image** of a list is named by the list's key and the *builds*: the build id of every package of the key and of the system image. Its sidecar records the list's digest it was compiled from and the modules its header requires, with their build ids.
- **An entry is behind** where its list has no image for the session's builds, or the image's digest is not the list's, or its sidecar's requirements are not met by the session. A behind list is written again at exit.

**Why the key's packages suffice** (the review, section 2 and finding 9): the stakeholders of every fact below a deep-G2 root are in the dependency closure of the packages its signature and its method name; only they, and pirates, can change it (facts §2.2). So a writer that loads the key's packages alone compiles what any session would. A pirate or a stakeholder's extension that the root's code selected is a module of a method among its edges: the key is read from the root's record at any depth, so such modules are in it. A key package that another key package requires is dropped: its build is fixed by the other's image.

**What is recorded:** the roots, CodeInstances compiled at run time by `jl_compile_method_internal`. A root is recorded where all of these hold, else its *frontier* is recorded: walking its edges, the first callees below it for which they hold (the review's finding 4):
- of Julia's own owner, valid in the latest world, with machine code, and **in no image** (an instance an image holds with inferred code only is PE-32's class: the writer would mark it and keep nothing; counted);
- **deep G2** (compiler §3.2);
- its policy is the one `precompile` gives it in the writer: under `all` code compiled by facts; a facts method's facts code; a neutral method's plain code in the product setting;
- **`precompile` names it back:** the lookup `precompile` uses (`jl_get_compile_hint_specialization`) returns this instance for its signature; an `invoke`d instance or another method's is not recorded;
- its signature has no free type variable, is no opaque closure's, names no `Main` or anonymous module and no value parameter with identity, and every module it names is a package's in an image or Julia's own.
- Not covered: `cfunction` targets, roots with a constant result, sessions killed before exit.

**When it is used:** after each package load, and never while an image is written: every list whose key's packages are all loaded, whose image for the session's builds exists and whose sidecar's requirements are all loaded at their build ids, is loaded once.

## 3. The parts

### 3.1 Recording (runtime, `src/gf.c`)
- An array owned by Base (`Base.SessionStore.ROOTS`), set by `jl_set_session_roots` while the store records; appended under a lock where `record_precompile_statement` is called; not while an image is written.
- At exit the array is unset first, then read.

### 3.2 Keys and statements (Base, `base/sessionstore.jl`)
- The modules of a root: its method's, those its signature names at any depth, and those of the methods among its edges, recursively through its callees' CodeInstances (memoized). Each reduced to its root module; an extension counts as its parent with its triggers.
- The key: the packages left after dropping Julia's own (`in_sysimage`) and those another key package requires (its image's header names it).
- The statement: `precompile(<signature>)`, printed with `:module => Core`, with the root's own inference and code-generation time for the writer's budget.

### 3.3 At exit
- The session appends its new statements for each key to a file of its own (`<key>.new.<pid>-<random>`, mode 0600) and the key's packages (`<key>.keys`). It merges nothing and waits for nothing.
- If any list it touched or found behind exists, it starts one detached writer (stdin, stdout and stderr to the writer's log), unless a writer of this depot runs (a depot-wide pidfile; the next exit retries, since behind is a state).

### 3.4 The writer
- Under the depot-wide pidfile, then per key a pidfile (`FileWatching.Pidfile`), it folds the append files into `<key>.sigs` (unique; the most costly statements under a budget of 5,000; a statement that brought nothing in two builds is dropped), then for the builds it resolves:
  - writes the entry's source: a `const` binding for every root module the statements name (packages by `Base.require(PkgId)`, extensions by `get_extension`, Julia's standard libraries by `PkgId`), then each statement in a `try` with `precompile`'s result counted;
  - `compilecache`'s sequence: `mktemp` names in the store's directory, `create_expr_cache` with the key's packages as `concrete_deps` and `--compiled-modules=strict`, `Linking.link_image`, the `.so`'s checksum and the file's own appended, the `.so` renamed before the `.ji`;
  - the sidecar: the list's digest and the header's required modules;
  - a report per statement: compiled, `false`, failed; the count in the log.
- The store's size capped (512 MB); the least recently loaded images go first.

### 3.5 Loading
- `run_package_callbacks` calls the store's hook, which does nothing where `generating_output()` holds or the store is off.
- The hook marks an image taken under `require_lock` before it loads it, checks the header's validity, both checksums and the clone targets (`check_clone_targets`), takes its required modules from the loaded ones only (`maybe_loaded_precompile`: a requirement not loaded skips the image), restores it (`jl_restore_package_image_from_file`) and hands its CodeInstances to `insert_backedges_typeinf`. It calls nothing of `register_restored_modules`: the store's module is in no list. Every exception is caught: a failure is a debug message, and the entry is marked behind.

### 3.6 Switches
- `JULIA_SESSION_STORE=1` on, `0` off. Default (mine, in the decision log): on under `all`, off in the product setting. Off with `--pkgimages=no`, `--compile=min`, code coverage and allocation tracking.
- Off in Julia's build (`generate_precompile.jl`'s sessions, `sysimage.mk`), in `env.sh` and the experiments' harnesses; E-555 and the store's gates turn it on with a depot of their own. A number says whether the store was on and what it held (the documents' rule 5).
- `Base.SessionStore.info()`, `clear()`, `wait()` (for a running writer).

## 4. Gates
- `n61_store_roundtrip`: a session under `all` calls a package's parametric function at another package's type; after `wait()`, a second session loads the entry and compiles none of those roots.
- `n62_store_refuses`: the entry of `n61`, then a session with a third package whose method wins at a stored fact: the affected instance is refused and the new method's result computed; the same with a membership, a deleted method, a redefined binding.
- `n63_store_no_leak`: with an entry on disk for a package, a package that depends on it precompiles under `all`; its header names no `__SessionStore_` module.
- `n64_store_off`: with `JULIA_SESSION_STORE=0` nothing is recorded or written.
- The gates in force and the library's suite run with the store off (`env.sh`).

## 5. The references
- Facts §12 and compiler §9 keep the intended design (content keys, across environments). Status: "Implemented, but for F-n / C-n": the store is keyed by the builds of every image in its packages' closure; it stores the deep class; it compiles a learned list again rather than keeping the session's code; it does not record `cfunction` targets or killed sessions.
- Compiler §2.5 (the store's directory per setting), §9 (the parts, the key's argument).
- The decision log (§15: the vehicle, the key, the filter and the default, mine; §18: the user's decision), open issues §3, the alternatives (W-62's vehicle with the key narrowed to the closure and the list kept: what answers its four reasons), goals G-3, TRY.md (what a second session gives; that the lists hold names of the user's data), the build notes, the state.

## 6. Risks
| Risk | Met by |
|---|---|
| A stale entry runs | Julia's validation of every CodeInstance at load, with an image's known gaps: compiler C-51, and state the writer's process holds (one thread, an image being written) that a generated function or a wrong `:foldable` reads; member checks an image carries are validated with it (traits §5.10) |
| An image keeps nothing without a sign | the round trip at recording; images' instances not recorded; the writer's report per statement |
| A writer killed or failed | behind is a state, written again at the next exit |
| Sessions exit together | appends only; one writer per depot; pidfiles; `mktemp` names |
| The store reaches builds, gates, experiments | off there by its switch (§3.6) |
| The store grows | the statement budget and the size cap |

## 7. Not in this plan
- Content keys that survive a rebuild, and images shared across environments with different builds (compiler C-52, a loader of its own).
- Loading an entry at the first compile miss that names its key, instead of at a package's load (a proposal for the open issues).
- Writing a store image's code for an instance an image holds without machine code (PE-32).

## 8. The review's findings and where each went

| Finding | Change |
|---|---|
| 1 entries load where an image is written | §2, §3.5: no load under `generating_output()`; a loader of the store's own; gate `n63` |
| 2 the writer yields no loadable entry | §3.4: `compilecache`'s sequence, `--compiled-modules=strict`; §3.5 checks both checksums |
| 3 the writer runs on an event | §2: behind as a state; the sidecar; §3.3 |
| 4 the G2 bit of the root | §2: the frontier; E-555 measures what is still compiled by class |
| 5 nothing kept without a sign | §2: the round trip, images' instances not recorded; §3.4 the report |
| 6 the measure of done | §1: E-555 with baselines, the numbers that change the design, the arms; `wait()` |
| 7 on by default reaches the build and gates | §3.6 |
| 8 crash safety, concurrency | §3.1, §3.3, §3.4, §3.5 |
| 9 the key | §2: the key's argument, read from the record, the CPU target, the reduction |
| 10 overclaim; a more principled step | §1, §2: the list is the store; §5: the status's deviations |
| 11 "impossible by construction" | §6's wording |
| 12 recording's gaps | §2 "not covered"; §5 |
| 13 the writer's environment | §3.3 the load path; §2 modules in an image; §3.4 bindings for every root module; §3.6 off with no images |
| 14 bounds | §3.4 the budget; §3.3 file modes; TRY.md |
| 15 gates and rows | §4, §5 |
