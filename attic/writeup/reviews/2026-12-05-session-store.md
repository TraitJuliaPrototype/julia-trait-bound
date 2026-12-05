# Review: the plan for the store across sessions (2026-12-05)

**Asked by the main session,** for the user's (2026-12-05) "Build it. Make a detailed plan and have a Fable agent review the plan. Then implement it yourself without further agents." The plan: [`plans/2026-12-05-session-store.md`](../plans/2026-12-05-session-store.md).

**How it was done.** One Fable agent, no subagent. By reading, and by five small probes (one Julia process at a time, one thread, niced, load 4–5 of 128 cores, seconds each).
- **Read:** the plan; [facts](../reference/facts.md) §2.2, §12, §13.2; [compiler](../reference/compiler.md) §2.3–§2.5, §3.1–§3.3, §4.8, §9 and the rows C-49, C-51, C-52; [alternatives](../design/alternatives.md) §7; the registry rows E-551, E-553, E-554 and [`w169/README.md`](../../experiments/implementation/w169/README.md).
- **Code read,** in `julia-next` at 6555e72160 with its uncommitted diff of `src/gf.c` and `src/init.c` (the recording of §3.1, begun while this review ran): `base/loading.jl`, `src/staticdata.c`, `src/staticdata_utils.c`, `src/gf.c`, `src/toplevel.c`, `src/runtime_ccall.cpp`, `Compiler/src/{reinfer,precompile,typeinfer,typeutils,bindinginvalidations,cicache}.jl`, `contrib/generate_precompile.jl`, `sysimage.mk`, and TraitWorld's `src/report.jl`. Line numbers are the working tree's.
- **Probes** (appendix A): on the head's binary as built at 18:08 (the diff is not in it), `--compile-by-facts=all`, system image `sysfacts`. **Log analyses** (appendix B): E-554's trace and census, `w169/logs/e554/repl-all-H-trace-2.*`.
- **Sections.** A bare § is the plan's (§3.4), or a reference's where the reference is named. This review's own parts are "section n", "finding n" and the appendices.
- **Marks.** *Verified (code)*: read at the lines named. *Verified (probe)*: run. *Measured (E-554's logs)*: computed from the committed logs. *Reasoned*: follows from the code, not run.

**Status.** Findings for the main session. Nothing here is in force.

## 1. In brief

**The vehicle is sound and it works.** A synthetic module of `precompile` statements, written by Julia's image writer and loaded with `_include_from_serialized`, serves a later session: the first `sort!` at a new type takes 0.03 ms where it took 150 ms (probe A1). Every CodeInstance of such an image is validated edge by edge before it is used, memberships and bindings included (section 2). I found no path by which the store's own mechanism runs a stale entry.

**The plan as written is not ready to build.** One finding breaks package images under `all`. Nine are major: two make the store produce nothing, or stop producing, without a sign; the others concern the filter, the measure of done, hidden state in the build and the gates, crash safety, the key, and what the references may claim.

| | Grade | Finding |
|---|---|---|
| 1 | **blocking** | Entries load in every process that loads a package, the precompile workers included. An image written there requires the entry: the package's image is then rejected at every load. |
| 2 | major | The writer's step as written yields no loadable entry: `create_expr_cache` writes an object archive; the link, the checksums and unique temporary names are `compilecache`'s. |
| 3 | major | The writer runs when "the list grew", an event. A killed or failed writer, or an image whose header differs from the key, leaves an entry dead for good. |
| 4 | major | The G2 bit of the root drops the calls a user types (`sort`, `show`, `DataFrame(CSV.File)`, `innerjoin`): 23 roots, 1.14 of 6.3 s. Its reason is not measured. |
| 5 | major | Three ways to keep nothing without a sign: an instance an image already holds without machine code (66 roots, 0.25 s), a `precompile` that returns `false`, a root `precompile` cannot name. |
| 6 | major | The measure of done is the best case by construction (the same session twice), has no number, no plain baseline, and its bound of 2.5 s is nearer 3.1 s. |
| 7 | major | On by default under `all`, the store reaches the system image's build, the gates and every experiment under `all`: their results then depend on the depot's history. |
| 8 | major | Crash safety: fixed temporary names with a lock broken after an hour; an entry restored twice in one process; the list merged at exit; a Julia array pushed from C while read. |
| 9 | major | The key: no CPU target; a pirate or an extension the code selected is not in it; the argument why the signature's packages suffice is missing, and holds only for the deep class. |
| 10 | major | "Implemented, but for a deviation" overclaims. The plan is W-62's vehicle with a narrower key; an entry lives as long as every image in its packages' closure. A more principled step is in reach. |
| 11 | minor | "A stale entry runs: impossible by construction" is too strong: three inherited gaps. |
| 12 | minor | Recording: `cfunction` targets, `invoke`d instances, constant results, sessions that are killed, the cost at exit. |
| 13 | minor | The writer's environment: the load path at exit, packages outside an image, the system image's modules by name. |
| 14 | minor | Bounds: the writer's time is the whole list at every growth; 40 keys for one session; names from the user's data on disk. |
| 15 | minor | Gates missing; the references' and the record's rows the plan does not name. |

## 2. What holds

These were checked and need no change. The plan should keep them, and say the last but one.

- **Validation covers every CodeInstance the image brings.** *Verified (code).* The writer marks each CodeInstance valid in the latest world for revalidation (`staticdata.c:1786–1791`). The loader hands them to `insert_backedges` (`staticdata.c:4283–4288`, `loading.jl:1345`), and `verify_method` checks each record (`reinfer.jl:162–330`). One whose record holds is inserted in its instance's cache only then (`reinfer.jl:333–336`).
- **The design's edges are Julia's edge kinds.** *Verified (code).*
  - An absence edge is a lookup that found no method (`typeutils.jl:99–106`): validated by a lookup with zero expected matches (`reinfer.jl:235–241`, `verify_call`).
  - A positive membership is an `invoke` edge at its membership's method (`typeutils.jl:174–200`): validated by `verify_invokesig` (`reinfer.jl:269`, `:630`). A membership refused or left inactive in the session fails it.
  - A final negative records its cells as absence edges (`typeutils.jl:70–81`).
  - A binding: the explicit edge (`reinfer.jl:242–254`), and for the method's own module the flag the method keeps once a binding it reads was replaced (`bindinginvalidations.jl:64–66`, `reinfer.jl:205–216`). A session that replaced a binding before the entry loads refuses the entry's code for that method.
- **The policy.** *Verified (code).* A CodeInstance keeps its facts bit and its G2 bit in an image (`staticdata.c:1800–1801`). `precompile` in the writer compiles under the runtime's reach (`gf.c:6311–6322`, `mi_policy_facts_at(mi, JL_REACH_RUNTIME)`): by facts under `all`. The plan's rule (a root is recorded only where its policy is that one) is the right one.
- **The image's own list of required modules is checked exactly.** *Verified (code).* `read_verify_mod_list` (`staticdata_utils.c`) compares name, UUID and build id, in order, against the modules the loader passes. So the load order of the session does not matter, and the system image's checksum is checked through `Core` and `Base`.
- **A method defined outside every image** (by an `__init__`, by `eval`) is a different object in the writer and in the session. An edge at it fails (`verify_call`'s deleted-method test, `reinfer.jl:474–490`). *Reasoned.*
- **A `precompile` statement can name the session's roots.** *Measured (probe A4).* Of E-554's 451 traced roots, 410 do not name `Main` or the harness. All 410 parse and resolve, and the lookup `precompile` uses returns an instance at the same signature: 354 dispatch tuples, 56 not. In a session with every package loaded, which is more than the writer loads.
- **The writer's minimal environment is right for deep-G2 code.** *Reasoned.* The stakeholders of every fact below a root are in the dependency closure of the packages its signature and its method name. Only they, and pirates, can change such code (facts §2.2; its exception, an extension that an unrelated package activates, is in finding 9). So the writer, which loads those packages alone, compiles what any session would. This is the plan's one use of the facts rule, and it answers W-62's "nothing in it rests on the facts rule". The plan does not say it (finding 9).
- **A small entry is cheap to load.** *Verified (probe A2).* 1.0 ms for an entry of 2 roots (281 KB) on a key of the system image alone (3 runs, 1.02–1.04 ms).

## 3. Findings

### 1. Blocking: entries load where an image is written

- **What.** §3.4 loads entries "after each package load". §3.1 excludes recording while an image is written; nothing excludes loading. Under `all` the store is on by default (§3.6), and a precompile worker is started under the session's setting.
- **Evidence.**
  - `_include_from_serialized` calls `register_restored_modules` whatever `register` is (`loading.jl:1347`). It pushes the entry's module onto `loaded_modules_order` and `loaded_precompiles` (`loading.jl:1445–1446`). `register` guards only `register_root_module` (`loading.jl:1352`).
  - An image's list of required modules is every module of `Base.loaded_modules_array()` that is in an image (`toplevel.c:98–106`, `staticdata.c:3428, 3439`, `staticdata_utils.c:663–682`).
  - *Verified (probe A3):* a process that loaded an entry with `register = false` and then wrote an image wrote `__SessionStore_probe` into that image's required modules. `Base.loaded_modules_array()` holds the entry's module; `Base.loaded_modules` does not.
  - *Reasoned:* such a package image is rejected at its next load. `stale_cachefile` finds no source for the entry's `PkgId` (`loading.jl:4326–4330`, "dependency source file not found"). The package precompiles again, in a worker that loads the entry again.
  - The writer's own child is such a process too. An entry of a key within the child's packages would load there, and the new entry would require it by build id.
  - What a worker's image holds changes as well: code an entry brought is not newly inferred, so the image leaves it out.
- **Fix.**
  - No entry loads where `generating_output()` holds. State it in §3.4 and §3.6.
  - A loader of the store's own: the restore and `ReinferUtils.insert_backedges_typeinf`, and nothing of `register_restored_modules`. The entry's module is in no list.
  - A gate: with an entry on disk for a key package, precompile a package that depends on it under `all`; its header names no `__SessionStore_` module, and it loads in a session with the store off.

### 2. Major: the writer's step as written yields no loadable entry

- **What.** §3.3: "it calls `Base.create_expr_cache` … to `<key>.ji.tmp` and `<key>.so.tmp`, and renames both into place."
- **Evidence.** *Verified (code, probe A1).*
  - `create_expr_cache`'s fourth argument is `--output-o` (`loading.jl:3287`): an object archive. The probe's file begins `!<arch>`.
  - `compilecache` does the rest: three `mktemp` names (`loading.jl:3405–3409`), `Linking.link_image` (`:3425`, 0.05 s in the probe), the `.so`'s checksum and the file's own appended to the `.ji` (`:3436–3449`), the `.so` renamed before the `.ji`.
  - `_include_from_serialized` checks no checksum. `_tryrequire_from_serialized` does (`loading.jl:2069–2078`).
  - A failed load is "a debug message" by §3.4, so a store that loads nothing looks like a store that works. Only gate `n61` would tell.
- **Fix.** The writer follows `compilecache`'s sequence, with `mktemp` names in the store's directory. The loader checks both checksums before the restore.
- **And:** the child runs with `--compiled-modules=strict`. Without it a package that is not pinned (an extension whose image is stale) is precompiled inside the writer (`loading.jl:2785–2830`: `generating_output(false)` is false in an incremental process). A pinned package whose image is gone already fails fast (`loading.jl:2771–2779`).

### 3. Major: the writer runs on an event, and an entry has two keys

- **What.** §3.3 starts the writer "where the list grew". §3.2's key is the packages the root's signature names; §3.4 decides loading from `<key>.deps`, then from the header.
- **Evidence.** *Reasoned from the code.*
  - **A writer that does not finish leaves no second chance.** The list is written before the writer starts. A writer killed at a batch job's end or by a memory guard, a child that exits 125 (`loading.jl:2777`), a failed link: at the next exit the list has not grown, so no writer starts. The session compiles the same roots in every session from then on.
  - **The image requires more than the key names.** Its header lists every module the child loaded (finding 1's evidence): the key's packages, their dependencies, and the extensions their loads trigger. E-554's session loads two, `ParsersExt` and `CSVInlineStringsExt` (probe A5). An extension's image built again alone gives a header the session cannot meet, while `<key>.deps` still matches. The entry is skipped at every load, and by the rule above never written again.
- **Fix.**
  - The writer writes a sidecar after it succeeds: a digest of the list it built from, and the required modules as the image's header has them.
  - "Behind" is a state: the digest differs from the list's, or the last load failed on the header. At exit, and at a load that skipped the entry, a behind entry starts the writer.
  - The loader's quick check reads the sidecar's modules, not the key's.
  - A writer that gets the lock checks the state again and leaves where nothing is behind (this also settles several sessions exiting at once, finding 8).

### 4. Major: the G2 bit of the root drops the calls a user types

- **What.** §2 records a root only where it carries the G2 bit: "code outside the class would be refused at the next load as often as not".
- **Evidence.**
  - **The bit is upward closed.** An instance carries it only if every callee among its edges does (compiler §3.2). A root is the top of a static call graph. So the roots are the instances most likely to lack it.
  - *Measured (E-554's logs, appendix B1).* 23 roots of the session lack the bit. Their compiles take 1,139 ms, inclusive: 18 % of the 6,319 ms of roots the matching could class. The census counts 812 ms of own time outside the class; the plan's bound counts that figure.
  - Which roots: `sort(::DataFrame, ::Vector{Symbol})` and its keyword call, `show(::IOContext, ::DataFrame)`, `DataFrame(::Tables.CopiedColumns{CSV.File})`, `innerjoin`'s keyword call, `describe`'s closure (154 ms), CSV's `_prepareindexed` (269 ms), `getindex(::Vector{T}, ::Vector{Int})` at five element types.
  - A root that is not recorded loses everything compiled below it that no other root reaches. At least 327 ms of deep-G2 code sits below these 23.
  - **The filter is not needed for soundness.** The plan's own argument is that validation refuses what does not hold (§2, "Why images").
  - **Its reason is not measured.** No row of the registry says how often an instance outside the class, written in the writer's environment, is refused in the session it was recorded in. The writer's environment is a subset of that session's, so the answer is per environment, the same at every load, not "as often as not".
- **Fix.**
  - **Record the frontier.** For a root that cannot be recorded (no G2 bit, or a name of `Main`, finding 12), walk its CodeInstance edges and record the first instances below it that can. The stored class stays the deep class, and the key argument of finding 9 stays whole. The next session compiles the root alone and finds its callees.
  - **Measure the filter.** A switch that records roots without the bit as they are; E-555 reports, for both arms, the roots kept and refused at the second run. The stake is 1.1 s.
  - Until then the plan's reason reads "not measured (E-555)".

### 5. Major: three ways to keep nothing without a sign

- **What.** §3.3 puts each statement in a `try` and counts "skipped statements". §6: "a statement whose root is not kept is a miss, not a fault".
- **Evidence.**
  - **An instance an image holds without machine code.** *Verified (probe A1).* `precompile` finds the image's inferred instance and only marks it (`gf.c:6311–6322`). The image writer keeps what is newly inferred (`cicache.jl:17–25`, `staticdata_utils.c:521`, `precompile.jl:384`). The probe's three statements of this kind returned `true`, and the image holds no instance for them. `sysfacts` holds 25,211 such facts instances.
    - *Measured (E-554's logs):* 66 of the session's roots have their instance in an image (the census's `image` rows: the session generated code for an instance an image held), 253 ms. 58 of them are by facts and carry the bit (215 ms): they pass every condition of §2, are replayed at each rewrite, and are compiled in every session all the same. This is PE-32's class (E-551).
  - **`precompile` returns `false`; it does not throw** (`loading.jl:4494–4500`). The `try` counts nothing for it.
  - **A root `precompile` cannot name.** An instance reached by `invoke` belongs to a method that dispatch does not select: `precompile(sig)` compiles another method's instance. A signature that is no dispatch tuple can select another method than the session's (`gf.c:6250–6308`). Probe A4 found none on this session; the trace cannot show the method.
- **Fix.**
  - **One more round trip at recording:** `jl_get_compile_hint_specialization(mi.specTypes, world, 0) === mi`. A root that fails it is not recorded, or is recorded with its method for `precompile(sig, m)` (`loading.jl:4517`).
  - **A root whose CodeInstance is in an image is not recorded.** `Base.SessionStore.info()` and E-555 count the class, and the open issue of PE-32 gets the number. Making the writer emit code for it needs a copy of the instance in the writer: a proposal, not this plan.
  - **The writer reports per statement:** resolved, `precompile`'s result, and whether an instance at that signature is among the image's external CodeInstances (the restore with `completeinfo` lists them, appendix A). A statement that brought nothing in two builds leaves the list.

### 6. Major: the measure of done is the best case, and has no number

- **What.** §1: the session of E-553 "runs a second time … in markedly less than its first run's 8.2 s: the bound is about 2.5 s".
- **Evidence.**
  - **The same session twice is the best case by construction.** The second run needs exactly what the first stored. An entry is loaded whole: its cost grows with everything any session stored under the key, its gain with what this session uses. The key of the system image alone grows in every session and loads in every session (appendix B2: 188 of 410 roots).
  - **"Markedly less" passes at any result.** The registry's rule asks for the result that would change the design.
  - **The baseline is a control.** The first run of the same build is the predecessor, not plain Julia or Python (CLAUDE.md, "A baseline is plain Julia or Python"): 13.84 s and 0.59 s in E-553.
  - **The bound leaves out** the deep-G2 code below roots without the bit (at least 0.33 s, finding 4), the roots an image holds without machine code (0.25 s, finding 5), and the entries' loads. About 3.1 s, not 2.5 s. *Measured and reasoned; the traced run is slower than the timed one.*
  - **The harness must wait for the writer.** It is detached. A second run started at once measures a store half written.
  - **A detached writer that inherits the session's stdout keeps a pipe open.** A harness that reads the session's output (`out=$(julia …)`) then waits for the writer.
- **Fix.** E-555's row, before the run:
  - baselines plain Julia (vanilla v1.13.2) and pandas; the first run under `all` as a control beside them;
  - a number that would change the design (for instance: the second run above 4 s, or an empty session's start above its 0.22–0.23 s by more than 50 ms);
  - arms: the same session again; a different session after it (E-554's `frames` after the REPL session, and the reverse); an empty session and `using CSV, DataFrames` alone with the store filled; the store after both sessions;
  - per arm: the entries loaded, their load and validation time, the instances refused, what is still compiled by class (roots without the bit, `Main`, an image's instances without code);
  - the writer's time and CPU, per key; the time of exit;
  - the writer's three standard streams go to its log; `Base.SessionStore` gets a call that waits for a running writer.

### 7. Major: on by default under `all`, the store reaches the build and the gates

- **What.** §3.6: "the default: on under the setting `all`".
- **Evidence.** *Verified (code).*
  - The build of `sysfacts` runs its traced sessions under `--compile-by-facts=all` (`contrib/generate_precompile.jl:235`) with `JULIA_DEPOT_PATH=':'` (`:284`, `sysimage.mk:170`): the builder's own depot first. Those sessions are not writing an image, so finding 1's fix does not cover them. They would load the builder's entries, and at exit record and start writers with the tree's binary.
  - A root an entry serves is not compiled, so not traced. The list `sysfacts` is built from would depend on the builder's store.
  - The same holds for every gate and experiment under `all`, for `--trace-compile`, the census and the compile counter. `env.sh` and `experiments/tools/jl` set nothing for the store. Each of the gates' processes under `all` would start a writer at exit; the machine's load rule counts those.
- **Fix.**
  - `JULIA_SESSION_STORE=0` in `generate_precompile.jl`'s `procenv`, in `sysimage.mk`, in `env.sh` and the harnesses. E-555 and the store's gates turn it on, with a depot of their own.
  - Rule 5 of the documents ("a number says what it measures") gains the store: on or off, and what it held.
  - Consider the default "on under `all` in an interactive session" until E-555 is in. *A choice for the decision log.*

### 8. Major: crash safety and concurrency

- **Fixed temporary names, and a lock broken after an hour.** §3.3 writes `<key>.ji.tmp` and `<key>.so.tmp` under a lock "older than an hour is broken". A writer slower than that (10,000 statements), or two hosts on one depot with clocks apart, gives two writers on one path. The second truncates a file the first then renames into place: a session reads a `.ji`, or maps a `.so`, that is still being written. *Reasoned; for the `.so` it depends on how the linker writes its output.* **Fix:** `mktemp` names; the lock is `maybe_cachefile_lock`'s pidfile (`loading.jl:4048–4088`), which knows the host and the process.
- **An entry restored twice in one process is restored in place twice.** `_include_from_serialized` releases `require_lock` around the restore (`loading.jl:1323–1337`). A second task that loads a package in that window reaches the hook. The restore relocates the mapped image where it lies (`staticdata.c:4634–4665`, `needs_permalloc` 0). Julia's own loader prevents this with `start_loading`; the store bypasses it. *Verified (code) for the window; the damage reasoned.* **Fix:** the entry is marked taken under `require_lock` before the call.
- **The list is merged at exit.** §3.3 has the session merge and write `<key>.sigs`; §6 says "the list merged under the lock". Under the writer's lock the exit waits for a build. Without it two sessions lose each other's statements. **Fix:** a session only appends: a file of its own per key (`<key>.new.<pid>-<random>`), or one `write` per line with `O_APPEND`. The writer folds them into the list under its lock.
- **Many sessions exit at once** (workers, a test suite's processes). Each starts a writer. **Fix:** one writer per depot at a time (a depot-wide pidfile, not waited for); finding 3's state check makes the others leave.
- **The roots' array.** The diff pushes onto a Julia array from any thread under a C mutex (`gf.c:5694–5702`). Julia code that reads it at exit holds no such mutex. **Fix:** `jl_set_session_roots(nothing)` first, then read.
- **The restore throws.** `jl_restore_package_image_from_file` raises where `dlopen` fails or no CPU target fits (`staticdata.c:4636–4648`, `processor.cpp:926–928`). `_include_from_serialized` has no `catch`. **Fix:** the hook catches everything; the plan's "never an error" then holds.

### 9. Major: the key

- **No CPU target.** A package image's cache name carries the target (`loading.jl:3351–3355`), and `stale_cachefile` rejects an image whose clone targets do not fit (`loading.jl:4257`). The store's key has neither, and `_include_from_serialized` does not ask. One depot serving machines of different CPUs is the normal case on a cluster. **Fix:** the target in the key; `check_clone_targets` on the header before the restore.
- **A pirate or an extension the code selected is not in the key.** *Reasoned.* The writer loads the key's packages alone. A session with a winning pirate, or with a stakeholder's extension that an unrelated package activates (facts §2.2's exception), refuses the affected code at every load. It compiles and records the same roots again; the list does not grow; the writer never learns. With the library loaded, each such load is also reported as a pirate's ending (`reinfer.jl:279–283`, `gf.c:2862`, TraitWorld `report.jl:110–116`): a warning in every session that a session without the store does not print.
  - **Fix:** the key is read from the root's record at any depth: the modules of the methods its edges name, with the signature's. For deep-G2 code that is the signature's key, plus exactly the pirates and extensions selected. An entry then exists per environment that differs in them.
- **The argument for the key is missing.** §2 says "the set of package images its code names"; §3.2 computes the packages the root's *signature* names. They are equal only by the argument of this review's section 2 (stakeholders are in the closure), which holds for the deep class and not outside it. **Fix:** state it in the plan and in compiler §9. It is also the reason finding 4's frontier is the principled fix and "record every root" is only a measurement.
- **"In the system image" is a property, not a list.** A package built into a custom system image is neither a standard library nor from a package image. **Fix:** `Base.in_sysimage`, or the module's build id against the system image's.
- **One reduction is free.** A key package that another key package requires adds nothing: its build is fixed by the other's image. E-554's session gives 40 keys by the signature's packages, 25 with those dropped (probe A5).

### 10. Major: what the references may claim, and a more principled step

- **"Implemented, but for a deviation" overclaims.** Facts §12 defines the store by its content key and its reach "across sessions and environments". The plan builds neither the content key nor the reach across environments.
  - **An entry lives as long as every image in the closure of its packages.** A package image's build id changes when any image it requires is built again. CSV and DataFrames stand on 38 packages (E-553). An update of any of them empties every entry that names CSV or DataFrames. The plan says "a dependency's rebuild empties it"; the reader takes that for the named packages.
  - **"Across environments" holds only between environments that resolve the same builds of that whole closure.** The third condition of "done" (a package added that the code does not name) holds only where adding it moves no version in the closure.
  - **The store does not keep what the session compiled.** A session's machine code is the JIT's, with embedded pointers. The store keeps the roots' signatures and compiles them a second time, in another process. Each rewrite compiles the key's whole list again (finding 14).
  - **The filter and `Main`** narrow it further: facts §12 says "code compiled by facts", not the deep class.
- **This is W-62's vehicle.** Alternatives §7: W-62 "kept the code a session compiled … in generated packages … split by dependency set, validated by Julia at load". It was retired for four reasons. The plan answers the bound in full, the key in part (a change outside the closure no longer empties it), the parts not at all (40 for one session), and "nothing rests on the facts rule" by the argument of this review's section 2. The alternatives' entry should say so.
- **Fix, the documents.**
  - Facts §12 and compiler §9 keep the intended design. Their status: "Implemented, but for F-n / C-n", the rows naming code and a gate, with the text: keyed by the builds of the images its code names and of every image those require; the deep class; a learned workload compiled again.
  - A decision row marked "mine" for the vehicle, the key, the filter and the default, with the user's words; the same in open issues §3. The change touches Base: the row names the guarantees for plain code (CLAUDE.md, "flagged before it is built").
  - Goals G-3 and TRY.md state the lifetime in the words above.
- **A more principled step in reach: the list is the store, the image its cache.**
  - Name the list by the key's `PkgId`s, the setting and the flags, with no build id. Name the image by the list and the builds.
  - After an update the list is still there. The first session that finds a list and no image for its builds starts the writer, at load. The next session has the code back, without the user repeating the work that recorded it.
  - The lists are shared across environments; the images per set of builds, under the size cap.
  - A statement that no longer resolves is skipped, as now. Soundness is unchanged: every image is validated.
  - It moves toward facts §12 ("across sessions and environments") with file names alone, and it makes finding 3's "behind" the natural state.
- **A second, as a proposal for the open issues:** load an entry at the first compile miss that names its key, not at the package's load. The miss is `jl_compile_method_internal`, where the root is recorded. A session then pays for the entries it uses. It needs care with locks and re-entry; not for this plan.

### 11. Minor: "impossible by construction" is too strong

§6: "A stale entry runs: impossible by construction". The store inherits a package image's guarantees, and their gaps:
- **C-51.** The optimizer answers some questions through a membership entry without recording it. Code compiled in the writer can rest on a membership with no edge.
- **The writer's process state.** One thread (`loading.jl:3305–3306`), no terminal, an image being written. A generated function's body, or a function wrongly declared foldable, that reads such state is stored as the writer saw it. A package's author chooses a workload that is safe for this; the store replays whatever a user ran.
- **Member checks.** An image carries the checks that passed in its process (`staticdata.c:3512–3521`, `gf.c:7289`), and the session marks them passed (`gf.c:7264–7277`). A replay in the writer can run checks. Decide whether an entry may carry them; the simplest rule is that it carries none.
- **Wording:** "as sound as a package image's code for another package's methods: Julia's validation, with C-51 and the writer's process state as the known gaps".

### 12. Minor: where roots are recorded

- **`cfunction` targets** are compiled through `jl_type_infer` in `runtime_ccall.cpp:423, 538`, not through `jl_compile_method_internal`. Not recorded. Name it as not covered.
- **A root whose result is a constant** returns before the recording (`gf.c:5979–5983`, "Already compiled - e.g. constabi"). Its inference is repeated in every session.
- **A root that names `Main`** is not recorded (§2), and all it compiled below goes with it: a user's function or closure around package code (`filter(row -> …, df)`). Finding 4's frontier serves it.
- **Only at exit.** A session that is killed records nothing: a notebook's kernel, an editor's terminal, a job at its time limit. **Fix:** with finding 8's append-only files, append every N roots as well.
- **The time of exit.** Per root a `show`, a parse, an evaluation and a lookup. The store's own code must be in both system images, or each session compiles it at exit and at its first load. E-555 times the exit.
- **Lazily compiled callees** (`jl_fptr_wait_for_compiled`, `gf.c:6065–6085`) are below a root: the replay reaches them through `collectinvokes!`. No finding.

### 13. Minor: the writer's environment

- **The load path at exit** may no longer resolve the packages: `Pkg.activate(temp = true)`, a test's sandbox, a project changed in the session. `__require_prelocked` fails before it searches the cache (`loading.jl:2745–2751`). **Fix:** the session passes its `Base.load_path()`; the writer counts a key it cannot load and leaves its list.
- **A package that is in no image** (`__precompile__(false)`, `--compiled-modules=no`) cannot be named by an image. **Fix:** a root is recorded only where every module it names is in an image (`jl_object_in_image`). The store is off with `--pkgimages=no`, `--compile=min`, code coverage and allocation tracking.
- **The system image's modules by name.** A printed signature names `LinearAlgebra.Adjoint` or `Random.Xoshiro`. These are not in the key (§3.2), so §3.3 binds no name for them, and the statement fails to resolve. **Fix:** the entry's source binds every root module the list's signatures name.
- **Two builds of one package loaded** (a standard library through `require_stdlib`, `loading.jl:2973`, beside the environment's). The key takes the build id of the module the type belongs to, not of `Base.loaded_modules[id]`.

### 14. Minor: bounds

- **The writer's time has no bound but the cap.** Each growth of a list replays the whole list: 10,000 statements are minutes of CPU after every session that compiled one new root. **Fix:** keep each statement's compile time (the CodeInstance has it), keep the most costly under a budget of writer time, drop statements under a threshold.
- **40 keys for one session** (appendix B2; 23 of them hold one or two roots; 25 keys with finding 9's reduction). The load is not the cost (1 ms each). The writer is: one child per key, each starts Julia and loads its packages. And each entry holds its own copy of the callees it shares with others.
- **Names from the user's data.** A signature holds `NamedTuple` field names (a table's columns), `Val` symbols, keyword names. The lists are plain text in the depot. **Fix:** files of mode 0600; one sentence in TRY.md; `clear()` exists.
- **"Least recently loaded"** needs a write per entry per session (`touch`, as `loading.jl:2189`). Say so; a depot that is read-only must fail silently.

### 15. Minor: gates and rows

- **Gates to add:** finding 1's; an entry whose header names a module at another build is skipped and written again (finding 3); a writer killed between the list and the image; two sessions exiting at once; `n62` in both orders (the changing package before the entry loads, and after), and with a membership, a binding redefined and a method deleted; a root that names `Main` with a package callee below it.
- **Rows:** E-555 before its run; the deviation rows; the decision row; a line in the work queue; the store in the registry's "what a number says" (finding 7).

## 4. The seven questions

1. **Is the vehicle sound, and does the loader validate every external CodeInstance?** Yes (section 2), memberships, absences, bindings and the policy bit included. Not "impossible by construction" (finding 11).
2. **Will the replay keep the session's roots?** For a root whose instance is new in the writer: yes, in the right policy, with its callees (probe A1; section 2). It keeps nothing, silently, in the three cases of finding 5, and nothing at all until the link step is there (finding 2).
3. **Is `jl_compile_method_internal` the right place, and the G2 bit the right filter?** The place is right; what it misses is in finding 12. The filter on the root is not (finding 4).
4. **Is the key complete and correct?** It is correct: the image checks its own requirements exactly. It is not complete: the CPU target, pirates and extensions, the system image's modules by name (findings 9, 13), and the image requires more than the key says (finding 3).
5. **Does `_include_from_serialized` with `register = false` behave?** It loads and validates, runs no callback and registers no root module. It does enter the module in `loaded_modules_order` (finding 1). No deadlock with `require_lock`; a window for a second restore (finding 8). The entry declares no membership; its code is validated against those in force, and later ones end it through backedges.
6. **Concurrency, bounds, failure modes, cost, the measure of done:** findings 3, 6, 7, 8, 14.
7. **Is the deviation stated honestly, and is a more principled step in reach?** In part; and yes (finding 10).

## 5. What was not checked

- An entry with package keys end to end: `Base.require` in the child, extensions, the pin. The probes use the key of the system image alone.
- Any concurrency case, by running it.
- The plan's code beyond the diff of `src/gf.c` and `src/init.c`: none existed.
- macOS and Windows (the rename over an open library, `dsymutil`).
- Strict mode with the store on.

## Appendix A: the probes

The head's binary (`julia-next/usr/bin/julia`, 6555e72160, built 18:08), `--compile-by-facts=all --startup-file=no -t1`, niced, a depot of the agent's own before the workspace's, load 4.3–5.2. Each number is one run unless said. The scripts were in the agent's scratchpad, which is not kept; the code below is what they ran.

**A1. The vehicle.** A writer process:

```julia
name = "__SessionStore_probe"; pkg = Base.PkgId(nothing, name)
write(src, """
module $name
const kept = Bool[]
push!(kept, try precompile(Tuple{typeof(Base.sort!), Base.Vector{Tuple{Float16, Int8}}}) catch; false end)
push!(kept, try precompile(Tuple{typeof(Base.unique), Base.Vector{Complex{Float16}}}) catch; false end)
push!(kept, try precompile(Tuple{Type{Bool}, UInt64}) catch; false end)   # and Int64, Int32
end
""")
p = Base.create_expr_cache(pkg, src, ji, o, empty(Base._concrete_dependencies), ``, Base.CacheFlags(), stderr, stdout)
success(p) || error()
Base.Linking.link_image(o, so)
crc = open(Base._crc32c, so, "r")
open(ji, "r+") do f; seekend(f); write(f, crc); seekstart(f); write(f, Base._crc32c(f)); end
```

- The three `Bool` signatures were chosen by a walk of the method table: instances in an image, of the runtime's policy, valid, with inferred code and no machine code.
- `create_expr_cache` 0.68–0.69 s; the object file 346 KB, first bytes `!<arch>\n`; the link 0.05–0.07 s; the `.so` 298 KB.
- A fresh session that restores the image with `completeinfo` (`jl_restore_package_image_from_file(so, depmods, true, name, false)`, element 5): 50 external CodeInstances, flags 63 (facts, G2, cache-valid). `sort!` and its callees are among them. None of the three `Bool` signatures is, and `kept` is `[1, 1, 1, 1, 1]`.
- The image's header requires 12 modules: `Core Base Main FileWatching Libdl Artifacts SHA Sockets LinearAlgebra OpenBLAS_jll libblastrampoline_jll Random`.

A loading session:

```julia
depmodnames = open(io -> (Base.isvalid_cache_header(io); Base.parse_cache_header(io, ji)[3]), ji)
m = @lock Base.require_lock begin
    depmods = Any[something(Base.maybe_loaded_precompile(k, b)) for (k, b) in depmodnames]
    Base._include_from_serialized(pkg, ji, so, depmods; register = false)
end
```

- Without the entry: first `sort!` 150.0 ms, first `unique` 93.4 ms. With it: 0.03 ms each, and `--trace-compile` shows neither.
- After the load: the module is in `Base.loaded_modules_array()`, not in `Base.loaded_modules`.
- For scale: `sysfacts` holds 25,211 facts and 31,131 plain instances with inferred code and no machine code.

**A2. An entry's load.** A second entry of two other roots (281 KB), both loaded in one session, the second timed after the loader's code has run once: 1.02, 1.03, 1.04 ms (3 runs). The first: 1.85–1.91 ms.

**A3. The leak.** A module whose body loads the first entry as above, then defines `f(x) = x + 1`, written with A1's sequence. Its header requires the 12 modules and `__SessionStore_probe`.

**A4. Can `precompile` name the roots?** In `forks/env_upstream` with E-554's depots, `--compiled-modules=existing`, after `using CSV, DataFrames, Statistics, Dates, InlineStrings` (nothing precompiled; 2.2 s in all). A module with a `const` per loaded root module. Per traced root: `Core.eval` of the parsed signature, then `ccall(:jl_get_compile_hint_specialization, Any, (Any, UInt, Cint), T, world, 0)`.

| | roots | ms (the trace's) |
|---|---|---|
| the same signature, a dispatch tuple | 354 | 6,341 |
| the same signature, not a dispatch tuple | 56 | 380 |
| names `Main` or the harness (not tried) | 41 | 777 |
| does not parse or resolve; no instance; another signature | 0 | 0 |

**A5. The session's modules.** The same session: 66 root modules loaded, 54 from a cache file, 12 in the system image; two extensions, `CSVInlineStringsExt` and `ParsersExt`. Keys of the traced roots by the signature's packages: 40. With each package dropped that another package of the key requires (its image's header names it): 25.

## Appendix B: E-554's logs

`experiments/implementation/w169/logs/e554/repl-all-H-trace-2.trace` (451 roots with inclusive times) and `.census` (3,033 instances with own times and the G2 bit). The traced run is slower than the timed runs; shares carry over, absolute times less so.

**B1. Roots by the G2 bit.** Each traced signature was brought to the census's printing (`Array{T, 1}` to `Vector{T}`, `NamedTuple{(…), Tuple{…}}` to `@NamedTuple{…}`, `Core.kwcall`, operators, `BitArray{1}`) and matched by text.

| the root's instance | roots | ms, inclusive |
|---|---|---|
| in the session, by facts, G2 | 268 | 4,927 |
| in the session, by facts, no G2 | 23 | 1,139 |
| in an image, G2 (facts 58, plain 6) | 64 | 231 |
| in an image, no G2 | 2 | 23 |
| not matched: names `Main` or the harness | 41 | 777 |
| not matched: printing differs | 53 | 401 |

- The census's own times: 812 ms outside the class, 5,796 ms in it (`tools/g2share.py`).
- The largest roots without the bit: CSV's `_prepareindexed` body 269 ms, `describe`'s closure at `Vector{Date}` 154, `DataFrames.ordering` 104 and 25, `Aggregate{typeof(length)}` 84 and 63, `show`'s body at a `DataFrame` 82, `getindex(::Vector{T}, ::Vector{Int64})` at five `T` 26–30 each, `DataFrame(::Tables.CopiedColumns{CSV.File})` 30, `sort(::DataFrame, ::Vector{Symbol})` 14.

**B2. Keys.** The root modules each traced signature names, without `Base` and `Core`; 410 roots (those naming `Main` or the harness left out): 40 keys.

| key | roots | ms |
|---|---|---|
| the system image alone | 188 | 1,299 |
| CSV | 18 | 1,220 |
| DataFrames | 58 | 1,138 |
| DataFrames, DataStrings, SortingAlgorithms | 2 | 855 |
| DataFrames, DataStrings | 14 | 371 |
| DataStrings | 21 | 266 |
| 34 more | 109 | 1,573 |

23 of the 40 keys hold one or two roots; 18 hold under 25 ms.

## Addendum (2026-12-05, the main session): what was done with each finding

Built in julia `next` 3eb54c7e98 and e5cc147d17 from [the plan's revision 2](../plans/2026-12-05-session-store.md), whose §8 maps each finding to its change; measured in E-555.

| Finding | Where it went |
|---|---|
| 1 entries load where an image is written | `after_load` returns under `generating_output()`; the store's own loader (restore, `insert_backedges_typeinf`, no `register_restored_modules`); gate `n63_store_no_leak` |
| 2 the writer's step | `write_list` follows `compilecache`'s sequence (`mktemp`, link, both checksums), `--compiled-modules=strict`; `load_list` checks both checksums and the clone targets |
| 3 the event | behind is a state (no image for the builds, a changed list, a failed load), written again at exit; the sidecar `.built` |
| 4 the G2 filter | the frontier (`collect!`); what the filter leaves is measured in E-555: 0.63 s of the session outside the class |
| 5 nothing kept without a sign | the round trip through `jl_get_compile_hint_specialization`; an image's instances not recorded (0.23 s in E-555, PE-32); the writer counts compiled, refused and failed |
| 6 the measure of done | E-555's row before its run: baselines plain Julia and pandas, the threshold (not reached: 2.89–3.07 s), the arms; `SessionStore.wait()` |
| 7 the store reaches the build and gates | off in `generate_precompile.jl`, `sysimage.mk`, `env.sh`; the harness's switch `W169_STORE` |
| 8 crash safety | `mktemp` names; `FileWatching.Pidfile` locks, one writer per depot; sessions only append; the roots unset before they are read; the image taken under the lock before its restore; every exception caught |
| 9 the key | read from the record at any depth (`record_modules`); the CPU target and the system image in the image's name; the reduction (`image_requires`); `in_sysimage` |
| 10 the claim | facts §12 status "Implemented, but for F-27"; the alternatives' entry against W-62; the list is the store, the image its cache |
| 11 the wording | the plan's §6; compiler §9 |
| 12 recording's gaps | named in F-27 (`cfunction` targets, constant results, killed sessions, `Main`) |
| 13 the writer's environment | the session's load path; modules in an image (`in_image`); a binding for every root module the statements name; off with no images, `--compile=min`, coverage, allocation tracking |
| 14 bounds | the budget of 5,000 statements by cost, the size cap, files of mode 0600; TRY.md says the lists hold names of the user's data |
| 15 gates and rows | gates `n61`–`n64`; E-555; F-27; the decision rows (§15, §18) |

Two faults found while building, not in the review: the store's state, decided while Julia's own image was written (where the store is off), was kept in the image (reset in `init`); `Main` counts as a system-image module, so a prompt's closure passed the test for the session's own code (e5cc147d17; `n61` checks it).
