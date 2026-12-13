# Review (Opus): the activation's load cut (open issue 284; compiler §5.5; julia `ftl-load` 74a0275593) (2026-12-13)

**Progress:** complete: §1 to §8 are written.

**Asked by the main session (2026-12-13):** before the cut is merged, four questions.
1. What did e996deb31f (with 125ce672a5) buy? Can a replay at an activation change an answer? If none does at the loads measured, by which rule of compiler §5, or is it the workload's luck?
2. Parts 1 and 3 (a variable replay of a (member, set), and a walk of a (member, set instance), once per activation): are they sound? Is "idempotent within one world" true of every replay, the updates of dispatch's own state included?
3. Parts 2 and 4 (no variable replay at the image's own sets; no walk of a member whose outermost type the image defines): what goes wrong when the replays' updates of dispatch's state are skipped? Are the 2 kept TraitIndexing instances a hole? Can "no earlier code names the image's types" fail?
4. A verdict per part, what compiler §5.5 should say, and a sound form of parts 2 and 4 if they are unsound as built.

**Status.** Findings for the main session. Nothing here is in force. No reference, decision row or evidence row was edited. The probes and a tool are on the experiments branch `ftl-load-review` (`experiments/implementation/ftl-load-review/`).

## 1. How it was done

- **By one Opus agent,** in worktrees (`wt/ftl-load-review-exp`, `wt/ftl-load-review-root`, branch `ftl-load-review`), with no further agent.
- **Read:**
  - the plan, open issue 284, compiler §5.5 (and §4.8, §5.2, §5.6 where they bear), the review of GT-42's rule;
  - `experiments/implementation/ftl/` (README, the logs of E-587 and E-588, `why_read*`, the probes P1 to P6);
  - the four julia commits, with Julia change 255, the decision row on the bound-variable replays and probe P4 (gate n76's case across an image).
- **Read the code** (julia `ftl-load`):
  - `membership_dispatch_walk_one`, `invalidate_intersecting`, `get_intersect_visitor`, `ml_matches_visitor`, `jl_method_table_activate`, the missing-edge table (`_typename_invalidate_backedges`), `jl_method_invalidate_core` (all `src/gf.c`);
  - the activation's order in `src/staticdata.c` and `jl_activate_methods` (`src/staticdata_utils.c`);
  - `verify_call` (`Compiler/src/reinfer.jl`).
- **Ran** on compute nodes (`tools-local/onnode.sh -c 4`, QoS standby; node csp14c01, load 65 to 80 of 128), each job a few minutes:
  - probes R1 to R12 (§8), each in fresh processes under the cut's masks (`FTL_CUT`: 0 the walk in full, 5 parts 1 and 3, 15 all four, 2 part 2 alone, 8 part 4 alone), the packages loaded as images, and once declared in the session as the reference;
  - a tool, `statediff`: every method's dispatch state after a load, under each mask, against the walk in full.
- Each finding is marked **verified** (a probe's output, a line of code) or **reasoned**.

## 2. The verdict

| Part | Verdict | In one line |
|---|---|---|
| 1, a variable replay of a (member, set) once | **take** | exact: the same replay in the same world, its effects idempotent (§4) |
| 3, a walk of a (member, set instance) once | **take** | exact, for the same reason (§4) |
| 2, no variable replay at the image's own sets | **reject as built; take with a change** | it leaves a fast path set that dispatch reads: a call selects the wrong method (R9, verified) |
| 4, no walk of a member whose type the image defines | **reject as built; take with a change** | the same: a wrong method (R8) and a missed ambiguity (R10), verified |

- **The change** (§6): a membership, or a variable replay, that the activation leaves out still clears the fast path of each method its walk would replay. The code side of parts 2 and 4 holds (§5.3).
- **A hole of the walk itself, older than the cut** (§5.4, R11, verified): a cache entry at a set, made before a type joins it with a method of its own, keeps answering the set's method. It is stale under every mask and at a declaration in a session.
- At the loads measured, part 4 leaves 61 fast paths set at the ODE port's load, none wrong there; the library's load has no difference in state (§5.1, verified). The holes take small code of a shape a port can have.

## 3. Question 1: what e996deb31f bought

- **The property:** an answer does not depend on what was compiled before a membership (G-1; facts §2).
  - A method whose type variable another argument binds (`_setindex!(::Array{T}, ::T, ::Int) where T`, `convert(::Type{T}, ::T)`) names no set.
  - Bound to a set by the other argument, the variable takes the set's members.
  - So a store of `S` into a `Vector{X}`, or a conversion to `X`, compiled before `S` joins `X`, found no method (or a less specific one). It must end at the membership.
- **The case that motivated it** (the decision row): a store compiled in the same package's precompile process, before the package's later membership. That is a declaration in a session, which the cut does not touch.
- **Across images** (verified, the plan's P4): a store into a `Vector{X4}` of an earlier image's set, and a generic method bound by the array, compiled before an image whose set joins `X4`, take the membership with the cut on (0 stale).
  - These are replays at an older set with older members. All four parts keep them.
  - So the replays can change answers at an activation (reasoned from P4's design: the store threw before the load).
- **Why none changed code at the loads measured**, by kind:
  - *Repeats* (parts 1 and 3): by a rule, idempotence in one world (§4).
  - *At the image's own sets and types* (parts 2 and 4): for code, by a rule, F2 (§5.3). For dispatch's own state, not at all: those replays clear fast paths that dispatch reads (§5.1). The profile counted ended code and lowered cache entries; it did not see the state.
  - *At older sets with older members* (the 1,392 replays left at the library's load): by the workload's luck. No code compiled before the library stores an `Int` into a `Vector{Equatable}`. P4 shows the kind can change answers.
- **The rule "a membership adds no method" needs a precise reading** (verified, R1, R2, `diag.jl`).
  - A membership adds no method. But it makes a method at the member's own type apply under a signature that names the set: `g(::MA)` now matches a call at `RX`.
  - Code at the set is ended through an edge, not through the walk: code compiled at a call at a set holds an edge on the set's memberships (`Tuple{typeof(Core.implements), Type{X}, Type{S}} where {X<:RX, S}`, with no match). The membership's method (§5.6) is a method's insertion and ends it.
  - R1 (RB compiled without RA, loaded after it) and R2 (loaded before it) answer right under every mask, by that edge.
  - Dispatch caches have no such edge: §5.4.

## 4. Question 2: parts 1 and 3

**Sound.** Verified by reading and by every probe; nothing found against them.

- **One world** (verified, `staticdata.c`):
  - the world counter's lock is held from the methods' insertion to the counter's publication;
  - the image's entries are all in force (`jl_activate_memberships`) before the first walk (`jl_memberships_activated`);
  - no method is inserted in between, and no declaration in a session runs (it takes the same lock).
- **A replay is a function of its method, its signature and the world** (verified, `membership_dispatch_walk_one`).
  - A variable replay's signature is `bound_variable_sig(method, variable, set, member)`.
  - Its effects read nothing else of the walk: not the walk's sets, nor its set instance. Its `max_world` is the entries' world less one, the same for every walk of the activation.
  - A walk of a (member, set instance) builds its sets, its methods and its patterns from the entries in force at that world. So it is the same each time.
- **Every effect of a replay is idempotent in that world:**
  - code ended (`invalidate_code_instance` lowers a `max_world` once);
  - cache entries lowered, and the leaf cache dropped;
  - the fast path cleared (a bit cleared);
  - interferences recorded (a set);
  - the deep ending's attribution (compiler §10.2): an instance ends once, at the first walk that meets it, with the cut or without.
- **Nothing can become valid in the newest world while the lock is held** (verified, `cache_method`, `jl_promote_mi_to_current`):
  - a cache entry's `max_world` is restored to the newest world only under the lock with the counter unchanged;
  - an instance is promoted only under the lock in the same way.
  - So a second replay meets nothing the first did not, even with other threads compiling.
- **Keys are compared by identity:** a member equal to another but not the same object is walked again. That is conservative.
- **The context is a static global,** set and cleared under the lock. A session's declaration, under the same lock, sees it cleared.
- **Measured:**
  - `statediff` under mask 5: no fast path and no interference entry differs from the walk in full, at the library's load (27,929 methods) and the ODE port's (32,361);
  - the plan's comparison: the same ended instances at every load;
  - every probe here answers as with the cut off.
- **A note for later:** the pairs are kept in lists searched linearly. At the ports' sizes (a few hundred pairs) that is cheap; a hash set if an activation ever holds thousands.

## 5. Question 3: parts 2 and 4

### 5.1 The fast path is read by dispatch, and the cut leaves it set

- **Where `METHOD_SIG_LATEST_ONLY` is read** (verified, the code). The plan names a later insertion's search. It is also read by:
  - **dispatch** (`ml_matches_visitor`, `gf.c`): a method with the fast path, whose signature the query is under, ends the search, and the matches found so far are replaced by it alone. This is the lookup behind a call at run time, `which` and inference.
  - **an image's validation** (`verify_call`): an edge with one expected method that has the fast path is accepted with no lookup.
- **Why only the walk clears it here** (verified, `staticdata.c`, `jl_activate_methods`):
  - an image's methods are inserted before its memberships are in force;
  - a meeting that only a membership makes is not seen by the insertion. Such a meeting is a concrete type joining a set, where before the membership the type and the set do not meet;
  - the walk's replay clears the replayed method's fast path after each replay (`membership_dispatch_walk_one`, unconditionally).
- **What parts 2 and 4 leave** (verified):
  - **R8** (part 4). RA8's own `M8{T}` joins RD's `RX8`. RA8 gives `g8` two methods, at `M8` and at `M8{Int}`, so `g8(::M8)` has no fast path. Under masks 15 and 8, `g8(::RX8)` keeps its fast path (status 3; 1 with the walk). Then `g8(M8{Float64}())` answers `:rx8`, the set's method, not `:m8`: at run time, in `which`, and in a caller compiled after the load. The session's declaration and masks 0, 5 and 2 answer `:m8`.
  - **R9** (part 2). RA9's own set `AX9` takes the older member `Int`. RA9 gives `vb9` methods at `(Vector{AX9}, Union{Int,Int8})` and `(Vector{AX9}, Int8)`. They name `AX9` only in an invariant place, so the walk of `Int in AX9` does not replay them, and only the variable replay of RD's `vb9(::Vector{T}, ::T)` at `AX9` records that they meet. Under masks 2 and 15, `vb9(AX9[1], 2)` answers `:vb`, the generic method, not `:u`.
  - **R10** (part 4), a missed ambiguity. RAa's own `Ma` joins RD's `RXa`. RAa's `ga(::Ma, ::Any)` and RD's `ga(::RXa, ::Int)` are ambiguous at `(Ma, Int)`. The session's declaration and masks 0, 5 and 2 raise the ambiguity. Masks 15 and 8 answer `:set` without a word.
- **Why the plan's probes and R1 to R7 did not show it** (verified):
  - the member's own method had the fast path itself and was met first, so the search stopped at the right answer (R4, R6, R7, P6 with a fallback);
  - or the meeting was through an abstract type or another set, which an insertion already makes, because an open set meets an abstract type or another set (R12; R9's first form, at `Signed`);
  - or the code at the set was protected by its edge on the set's memberships (R1, R2).
- **At the loads measured** (verified, `statediff`, `harm.jl`):
  - `using TraitWorld`: no difference in state under any mask.
  - The ODE port: masks 15 and 8 leave 61 fast paths set (methods of ODECore, TraitIndexing, ForwardDiff at the ports' sets and types). None is wrong at that load: each method is still the only match at its own signature, so the full walk's clear was conservative there.
  - Masks 5 and 2: none. No interference entry differs under any mask.
  - Whether a set's method carries a fast path at load depends on its own image's precompile process. A membership walked there clears it before the image is written (`METHOD_SIG_PRECOMPILE_MANY`). The library's precompile does walk memberships, which is why its load is clean.
  - So today's workloads are safe by accident. A port whose type joins a set with a method, and gives the function two methods at the type, has R8's shape.
- **Interferences** (verified and reasoned): no entry differs in any dump.
  - A pair in which a set occurs is asked again in the query's world (`method_in_interferences`, compiler §5.2).
  - Julia's copy in `Compiler/src/reinfer.jl` reads the lists as they are, in `verify_call`'s path for several expected methods. No case was found where that differs, but it does not follow §5.2. It is worth a note in open issue 255.

### 5.2 The 2 TraitIndexing instances part 4 keeps: benign

- **What ends them with the walk** (reasoned from the plan's logs and the code):
  - the invalidation log gives them no cause, and the per-replay log flags no replay;
  - that is the walk's conservative path, `jl_method_invalidate_core`, taken where no one signature says what the membership adds. It ends every instance of the replayed method, and its result is not counted in the replay's `invalidated`;
  - `_read` is a method at a set (its argument `All{SeriesProvider, ValueProvider}`), replayed in a later image's walk of a member of its own.
- **Kept, they are right** (the plan's `why_read2-b3.txt`): each edge selects the same method in the loaded world.
- The walk's ending was over-conservative. This is not a hole.

### 5.3 Can "no earlier code names the image's types" fail?

**For code, no case found** (reasoned, and probes):
- another image that names the type depends on the image, loads after it, and its code is validated with the memberships in force;
- a generated function's output is compiled when it is called, in the world of that call;
- `Base.@invokelatest` looks up at run time;
- an extension loads after the packages that trigger it;
- a `Type{T}` value in a global or a closure cannot exist before the type does;
- the image's own code compiled before its own membership is ended in its precompile process, by the declaration's walk (P5);
- a redefinition in the session (Revise) takes the declaration's path (R4, R5: 0 stale under every mask, with the stale fast path present).

**It fails for state that is not code:**
- dispatch's fast path (§5.1);
- a cache entry at a wider signature (§5.4, a hole of the walk itself).

### 5.4 A hole of the walk itself: a cache entry at the set (R11; every mask, and in a session)

- **The case** (verified):
  - RD gives `gn` a method `gn(@nospecialize(x::RXn))` and a fallback. RDn puts RD's `OldN` into `RXn`.
  - A call `gn(OldN())` makes a cache entry at `Tuple{typeof(gn), RXn}` (`jl_mt_find_cache_entry` shows it).
  - Then RAn's own `Mn` joins `RXn` with its own `gn(::Mn)`.
  - `gn(Mn())` answers `:rxn`, not `:mn`, under masks 0, 5, 15 and 8, and with everything declared in a session.
- **The rule that produces it.**
  - The replay treats the set's method as the new method. It skips that method's own instances, and it passes over a more specific method that meets the member (`morespec`, then `continue`).
  - But here the change is the other way: the member's own method now applies under the set's signature.
  - Code at the set is ended by its edge on the set's memberships (§3). A cache entry at the set has no such edge.
  - The caches are lowered only when some instance's dispatch was replaced, and none was.
  - The same reach holds for the instance-level fast path of the set's method's instance at the set (`mi->dispatch_status`), which `verify_call` also reads (reasoned).
- **Proposal** (at the rule):
  - In a replay, where a method more specific than the replayed one meets the member's signature, treat the replayed method's instances that meet that signature as replaced: lower their cache entries and clear their instance-level fast path. An insertion of that method after the membership would do the same.
  - Record it as a compiler deviation row of §5.5 until it is built.
  - A tool for the pattern: after each membership in the corpus, compare every cache entry's answer with `which` at the member.

## 6. Question 4: the sound forms

- **(C) The minimal change, recommended now.** At an activation:
  - a membership that part 4 leaves out still clears the fast path of each method its walk would replay: the methods at each set of the member's closure, and the methods whose variable another argument binds, at those sets;
  - a variable replay that part 2 leaves out clears the replayed method's fast path.
  - No scan of a method table is needed: the list is the walk's own preparation (`targets`, `bound_variable_targets`).
  - That is exactly the state the skipped replays would set. The interference lists need nothing (§5.1).
  - An image's own methods that meet an older method through the image's own membership already lack the fast path: the image's precompile process walked the membership, so the method is written with `METHOD_SIG_PRECOMPILE_MANY` (R10's `ga(::Ma, ::Any)`, status 1 under every mask; reasoned in general).
  - Expected: most of mask 15's gain, since the plan's profile puts the time in the scans. To be measured with `ftl/cmp.sh`.
- **(B) The principled form, for the open issue.**
  - Insert an image's methods after its memberships are in force, in the activation's world.
  - Then each insertion makes the meetings that the image's memberships create with its methods: the fast paths and interferences, and the older code and cache entries those meetings change. That would also close R11 at an activation, though not at a declaration.
  - Parts 2 and 4 would then rest on a rule: the walks they leave out meet only meetings the insertions made, and code that no earlier code can name.
  - To check first:
    - the membership's method (§5.6) is among the image's methods;
    - the insertion asks its questions about memberships in the query world, which the activation sets.
- **Gates:** R8, R9 and R10 as corpus rows, as images and in a session; R11 as an expected failure until §5.4's fix.

**What compiler §5.5 should say** (a proposal; the main session words it):
- *Parts 1 and 3* (after the bullet "At an image's activation"): "In the walks of one activation, a replay of a method at a signature already replayed in the activation, and a walk of a member at a set instance already walked, are left out. All the activation's walks run in one world, under the world counter's lock, and a replay's effects are idempotent: the code it ends, the cache entries it lowers, the fast paths it clears."
- *Parts 2 and 4, with (C):* "At an image's activation, a membership whose member's outermost type the image defines, and the replay of a method whose variable another argument binds at a set the image defines, are not walked for code. No code or cache entry made before the image is at a signature that names such a type. The fast path of each method such a walk would replay is cleared all the same: the membership can make a method at the member's own type meet it."
- *The reading of "a membership adds no method"*: "A membership adds no method, but it makes a method at the member's own types apply under a signature that names the set. Code at such a signature holds an edge on the set's memberships (§4.8) and ends with the membership's method (§5.6). The walk lowers the cache entries there (§5.4 of the review: not yet built)."

## 7. Other notes

- **The bit is read in more places than open issue 255 says.** Its (a) ("skip only the search for code after the scan") assumes the scan's state is read only by a later insertion. It is read by every lookup. A cut that skips the scan must keep the state some other way, as (C) does.
- **The precompile process decides the fast path at load** (§5.1). A clean `statediff` at one load says little about another package's. A gate with a set whose image declares no membership of its own is the case to keep.

## 8. The probes

Branch `ftl-load-review` of the experiments repository, `experiments/implementation/ftl-load-review/` (README, `run_all.sh`, the probe scripts, packages under `pkgs/`, `statediff/`). The final run on the final packages: `logs/summary-fin2.txt` (julia `ftl-load` 74a0275593; csp14c01, load 65 to 73 of 128; 4 cores). "Stale" counts wrong answers; the session is the reference.

| Probe | What | mask 0 | 5 | 15 | 2 | 8 | session |
|---|---|---|---|---|---|---|---|
| R1 | RB compiled without RA, loaded after it; calls at RD's set | 0 | 0 | 0 | 0 | 0 | — |
| R2 | the same, loaded before RA | 0 | 0 | 0 | 0 | 0 | 0 |
| R4 | the session redefines RA's `g(::MA)` | 0 | 0 | 0 | 0 | 0 | 0 |
| R5 | the session redefines RA2's `vb(::Vector{AX}, ::Int)` | 0 | 0 | 0 | 0 | 0 | 0 |
| R6 | P6 with the set's method the only one of its function | 0 | 0 | 0 | 0 | 0 | 0 |
| R7 | R6, then RC (compiled without the session's method) validated | 0 | 0 | 0 | 0 | 0 | 0 |
| R8 | part 4: the member's own method has no fast path; call at `M8{Float64}` | 0 | 0 | **2** | 0 | **2** | 0 |
| R9 | part 2: methods at the image's set met through `vb9`'s variable | 0 | 0 | **2** | **2** | 0 | 0 |
| R10 | part 4: an ambiguity the membership makes | ambiguous | ambiguous | **`:set`** | ambiguous | **`:set`** | ambiguous |
| R11 | a cache entry at the set, then a type joins with its own method | **1** | **1** | **1** | — | **1** | **1** |
| R12 | two older sets met through the image's type; the image's set joins an older set | right | right | right | — | right | right |

- The fast path of the set's method after the image's membership: 1 with the walk, 3 under masks 15 and 8 (R1 to R8, R10), and under mask 2 for `vb` and `vb9` (R5, R9).
- `diag.jl` (`logs/diag-r2.txt`): RB's code at `Vector{RX}` holds the edge `Tuple{typeof(Core.implements), Type{X}, Type{S}} where {X<:RX, S}` with no match. Loaded after RA, it is rejected at validation under every mask (`max_world` 0).
- `statediff` (`logs/statediff-s1.txt`; the self-test `logs/statediff-st1.txt` finds `g8(::RX8)`):

  | Load | methods | mask 5 | 15 | 2 | 8 |
  |---|---|---|---|---|---|
  | `using TraitWorld` | 27,929 | 0 | 0 | 0 | 0 |
  | the ODE port | 32,361 | 0 | 61 (none wrong at that load) | 0 | 61 |

- Earlier runs, kept: `probes-r1.txt`, `probes-r2.txt`, `probes7-r7a.txt`, `probes8-r8a.txt`, `probes8-r8b.txt`, `probes11-r11a.txt`, `probes12-r12a.txt`. `summary-fin.txt` is a run in which RD declared R11's membership itself; that walk, in RD's precompile process, cleared `vb9`'s fast path, so R9 held there (§7).

## Addendum (2026-12-13, W-192 FT-L): what was done with each finding

- **Parts 1 and 3** (§4): taken as built. [Compiler §5.5](../reference/compiler.md#55-a-membership-invalidates-as-a-method-does), Julia change 305, the decision row.
- **Parts 2 and 4** (§5.1, §6): taken with change (C). A membership part 4 leaves out walks in a clear-only mode (the walk's targets found as for a walk; each one's fast path cleared; no scan), and a variable replay part 2 leaves out clears its methods' fast paths. R8 and R9 0 stale and R10 ambiguous under every mask; `statediff` 0 differences at the library's and the ODE port's loads under masks 5 and 15 (julia `ftl-load` 8bff51f9dd; `experiments/implementation/ftl-load-review/logs/summary-b5.txt`, `statediff-b5.txt`). The loads with it: E-589 (the ODE port 0.67 to 0.70 s against 0.43 s without (C) and 4.3 s with every membership walked).
- **(B)** (§6): recorded as the principled form in open issue 284.
- **The premise that the fast path is read only by a later insertion** (§5.1, §7): corrected in open issue 255 and in the plan.
- **R11** (§5.4): C-186 recorded, then fixed at the replay as proposed, read in the membership's world: at an activation the image's own methods are inserted in the entries' world, which the replay at the world before does not see, so they are passed in and asked by name; a membership part 4 leaves out lowers its targets' instances at the member's signature (conservative). R11 0 stale under every mask and in a session. C-186 retired; Julia change 306. The tool for the pattern: `experiments/tools/cachecheck` (on the heads before the fix: R11's entry only, none in E-515's late session or after the ODE program and a later load).
- **§5.2** (the 2 TraitIndexing instances): left as the review judged (benign); listed in open issue 284.
- **The gates** (§6): R8, R9, R10, R11 are corpus rows (as images and in a session), all passing.
