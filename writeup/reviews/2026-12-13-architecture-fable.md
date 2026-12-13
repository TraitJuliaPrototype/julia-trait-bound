# Review (Fable): the architecture of the implementation (2026-12-13)

**Progress:** §1 to §5 are written (how it was done; the readings of "what does this code call"; the library against the compiler; loads and memberships; the fully typed path). Next: §6 (the complexity budget), §7 (the performance architecture), §8 (the ranked proposals), §9 (the verdict and the top five moves). §10 holds the probes.

**Asked by the user (2026-12-13):** "Send out a Fable agent that looks at the whole implementation and tries to find more principled, cleaner and more performant architectures for the work done and the overall shape of things."

**Status.** Findings for the main session. Nothing here is in force. No reference, decision row or issue was edited. Not a bug hunt: the question is the shape of the implementation, and where it forces the design. Two findings are about rules all the same (§4.1, §4.2), because the next stage builds on them.

## 1. How it was done

- By one Fable agent, in the main checkout, with no further agent.
- On julia `next` 383cadce0e and TraitWorld `unified` 4fc42fa ([the state](../state.md)).
- **Read:** `CLAUDE.md`; [the goals](../goals.md); [the rationale](../design.md); [the state](../state.md); [the design note](../plans/2026-12-09-fully-typed-packages.md) (26 rules, lemma H); [compiler](../reference/compiler.md) §2.7, §3, §4, §5; [traits](../reference/traits.md) §4.5, §5.9, §7.3, §11, §12.1, §14 to §14.4; [facts](../reference/facts.md) §10; [the open issues](../open-issues.md) GT-3, GT-8, GT-9, GT-37 to GT-41, 251, 255, 273 to 284; [the alternatives](../design/alternatives.md) §1, §2, §5, §6; [the inventory](../design/julia-changes.md) §5; [the evidence](../design/evidence.md) G-3 and "Where a session's time goes"; the registry's rows E-577 to E-584; [the Fable review of 2026-12-11](2026-12-11-fully-typed-fable.md); [the Opus review of the load cut](2026-12-13-activation-load-cut.md); `experiments/implementation/ftl/README.md`.
- **Read the code.** TraitWorld: `fullytyped.jl` (`fully_typed_by_type`, `_build_sites`, `_walk`, `_scan!`), `package.jl` (`_check_methods`), `standin.jl` (`_walk_tests`, `_walk_instance`, the readings), `implement.jl` (`_definition_hook`, `_check_membership_calls`, `_infer_new_method`), `strict.jl` (`_winning_fact`), `atbox.jl` (`check_at_box`), `classify.jl`, `ownership.jl` (`_check_membership_owner`). Julia: `Compiler/src/types.jl` (`ClosedCheck`, the interpreters), `typeinfer.jl` (`closed_check`), `abstractinterpretation.jl` (the declared call, `closed_modular_result`, the closed build's tables), `src/gf.c` (the walk's functions, its counters).
- **Counted** with `git diff --numstat` against v1.13.2 and `wc`, `grep` over the two trees (§2.1, §3, §6).
- **Ran three probe scripts** on a compute node (`tools-local/onnode.sh`, QoS standby, each under a minute; node csp14c01 at a load of 95 of 128). The scripts and their output are in §10, which is their only home.
- Each finding is marked **verified** (a line of code, a count, a probe's output) or **reasoned**.
- **Not examined:** the lowering; the kept forms' calling convention; the store's code (`base/sessionstore.jl`); the ports; `subtype.c` line by line; the closed build's flow tables beyond their list.

## 2. The readings of "what does this code call" (question 1)

### 2.1 The count

**Seventeen readers answer that question, over five representations of the code. Verified** (the lines named).

| # | Reader | Where | What it reads | Its inference and cache |
|---|---|---|---|---|
| 1 | the facts inference | `Compiler/src/abstractinterpretation.jl`, `facts.jl` | each call as it is inferred: a fact or a run-time site; the bits `nortsite`, `nodyncall`, G2 | the session's |
| 2 | the closed check of a program | `closed_check`, `typeinfer.jl:2475` | every reachable instance by the closed rules, in up to 16 rounds, optimized | a cache per check object |
| 3 | the closed check of a package | the same, `package = true` | the same engine without the closed rules, with the stop at a declaration | a cache per check, per level of narrowing |
| 4 | the build's verifier | `verifytrim.jl` (551 lines on v1.13.2, 1,199 now) | the optimized code of 2, 3 and a build: unresolved calls, "no method", lifting | none |
| 5 | the boundary pass | `_boundary!`, `package.jl:116` | each call with an open value, from inside 3's inference | the library's state |
| 6 | the stand-in walk | `_walk_tests`, `_walk_instance`, `standin.jl:759` | the typed code as written that 3 kept; a second inference "where nothing is known" (`_general_reading`, `standin.jl:721`); lookups again (`_dispatch_tests`, `standin.jl:1192`); `_may_return_at_bound` (`package.jl:279`) | two more interpreters (`standin.jl:701`) |
| 7 | narrowing | `_walk_and_narrow!`, `package.jl:756` | readers 3 to 6 again per test, at a fresh stand-in, two levels | a cache per level |
| 8 | rule 10's judge | `_judge_results`, `declared.jl:398`; `_infer_new_method`, `implement.jl:619` | each method of a declared function at its declaration | a fresh interpreter per method, nothing kept |
| 9 | the member check | `check.jl`, `checkinstance.jl` | each serving method's result at the member | check instances with edges, under an owner of their own |
| 10 | the box check (`bounded`) | `check_at_box`, `atbox.jl:294` | the optimized instance at the box; chains by further inference (`_reaches_no_method`) | the session's, by facts |
| 11 | the classification | `classify.jl:258` | uses of a trait's value outside the contract, by a hook | `DefinitionCheckInterpreter`, ephemeral |
| 12 | the session walk for root causes | `_walk`, `_scan!`, `fullytyped.jl:327` | `code_ircode_by_type` per signature, up to 400 (100,000 for `verify_main`) | the session's, by facts |
| 13 | strict mode before a definition | `_winning_fact`, `strict.jl:124` | the backedges of the methods a new method would replace, and the table's "no method" edges | none: it reads edges |
| 14 | strict mode after a definition | `_strict_after!`, `strict.jl:284` | Julia's invalidation log | none |
| 15 | the second net | `check_added_behaviour`, `composing.jl:232` | reader 3 again, at the module's own types, per residual | as 3 |
| 16 | the surface's scan | `traitbase.jl`, `surface_uses` | the names and syntax forms a module uses | none |
| 17 | the trimmed build | `juliac --trim` | readers 2 and 4 in another process, with the build's Base (open issue 181) | the build's |

- **The representations:** the call as inference meets it (5, 11); typed code as written (6); IR after the first compaction (12); optimized code (4, 10); edges and backedges (13, 14).
- **Seven flavours of abstract interpretation** run in one session: plain, by facts, `return_type`'s, a program's closed check, a package's closed check, `DefinitionCheckInterpreter` with a hook, and the same without one for the walk (`types.jl:380`, `types.jl:611`; `standin.jl:674`).
- **The project counted this once before.** [The alternatives](../design/alternatives.md) ("The classification, replaced by the instance at the box", 2026-11-15): "Four engines asked one question (the member check, the definition-time check, strict mode at a load, the fully typed check), each an inference with its own interpreter, cache and time." They were merged into the reading at the box. W-192 has added readers 3, 5, 6, 7, 8 and 15 since, and 11 is still called (`ahead.jl:88`).

### 2.2 The same fact computed twice

Each is **verified** at the line named, or carries its experiment.

- **`fully_typed` runs two analyses and joins them by file and line.** The session walk (reader 12) finds sites and root causes; the closed check (2, 4) gives the verdict. `_build_sites` then looks for "the walk's site for it: the same call, or the nearest call above it that the walk reported" by comparing `file` and `line` (`fullytyped.jl:130-141`, `:236-262`). Two inferences of the program; the join is by text.
- **The package check reads each instance at a stand-in and again where nothing is known** (reader 6), then compares. The second reading is a separate inference of the top frame, per instance and method.
- **Narrowing checks the whole entry again per test.** `ODECore` has 152 narrowed branches (E-578). Each level has a cache of its own, so a branch infers again the Base frames its parent inferred: levels 2 and 3 are 97 % and 93 % Base (GT-39 (d), E-581).
- **The boundary pass classifies calls inference has just resolved:** 15 to 22 % of the warm check (E-581, E-582).
- **Rule 10's judge infers a method that the package check also infers as an entry,** at the same signature, with another interpreter and no cache (readers 8 and 3). The Fable review of 2026-12-11 said "one machinery, not two"; rule 10 now runs at the module's end, still as its own pass.
- **Strict mode computes what the insertion computes.** `_winning_fact` walks the backedges an insertion would walk, before it; then the insertion walks them; then `_strict_after!` reads the log of what it ended (13, 14).
- **The stop at a declaration reads Julia's session cache** (`closed_modular_result`, `jl_rettype_inferred`), so a verdict depends on what the session inferred before (open issue 280).
- **"Fully typed in a session" exists as bits on the code** (`nortsite`, `nodyncall`; compiler §2.7), and `fully_typed(…; session = true)` derives it again by reader 12.
- **The verdicts have a second invalidation graph.** The package check and rule 10 keep, in the library, which entry reached which function (`_ENTRY_REACH`, `_REACHED_KEYS`, `_RULE10_REACH`, `_PROPERTY_KEYS`; `package.jl:1037-1041`, `declared.jl:633`), so that a later method "checks the entry again". That is Julia's backedge, built again by hand. The member check does not need it: its verdict is a code instance with edges (reader 9; W-190).

### 2.3 What it costs

- **The package check costs 130 to 390 times the inference of the same methods. Verified** (probe 3, §10). Forty generic entries that iterate, compare, push and take a length: 1,156 ms, 29 ms an entry. Plain inference of the same forty at a concrete type: 2.9 ms. Entries that only index: 3.5 ms each against 0.03 ms. A second check of the same module costs what the first did: nothing is kept.
- **On the ports' cores** (E-584, the heads' predecessor): `ODECore` precompiles in 57.6 s with the check and 6.9 s without; its warm check takes 43 to 46 s for 128 entries, 0.35 s an entry. `TableCore`: 10.8 s against 3.8 s; 0.10 s an entry.
- **The warm check by owner** (E-582): Base, Core and the standard libraries 36 to 43 %, the boundary hook 19 to 22 %, the walk's driver 5 to 15 %.
- So GT-39's factor is the engine's, not the rule's. A check of a body against declarations should cost about what inferring that body costs.

### 2.4 The proposal: one record, one mode parameter

**What it replaces:** readers 4 to 8, 10 to 12 and 15 as separate inferences; the join by file and line; the library's reach tables.

1. **One record per inferred instance, made by inference, read by every check.** Inference already holds, per statement, the call's information (`stmt_info`), the types and the edges. A check asks inference to keep a summary of each call with the code:
   - the callee's type and the argument types as written, before the optimizer;
   - what settled it: a fact, an operation of a set, a declared signature, an owner-only function, a builtin, or nothing (a run-time site, "no method", only raises);
   - whether its result came from a declaration or from the callee's code;
   - whether it is on a path that returns; its line and inlining scope;
   - where a value's wide type comes from (today `_origin`, `fullytyped.jl:647`, derives it again).
   `ClosedCheck(…; unopt = true)` is the first step of this: it keeps the typed code as written (compiler §2.7; GT-39 (a)). The record keeps the answers, not the code to read again.
2. **Every check is a query on the record.** `bounded`: no call with a value at the box that is "no method" or only raises. Fully typed: no run-time site below. Rule 10: the entry's result. Rule 15: the "no method" rows with their scopes. The boundary pass: the "what settled it" column, written where inference resolves the call. Root causes: the last column. The verifier reads the record, not optimized code. Then no verdict depends on the optimizer (open issue 251, compiler C-115), and `IR_FLAG_OPEN_SET` need not survive inlining.
3. **One mode parameter says what is final.** The references already state it: "Fully typed has one definition, with the setting as its parameter" (compiler §2.7; [facts §3](../reference/facts.md#3-fact-signatures)). In the code it is `interp.facts`, `interp.closed`, `.package`, `.modular`, `.plainrt`, and about 25 global tables and switches (`CLOSED_JOINS`, `CLOSED_NO_MEMBER`, `CLOSED_OPERATION_INSTANCES`, …; `abstractinterpretation.jl:578-1612`). One immutable value on the interpreter (session, package, program), with the tables as its fields, makes the three settings three values of one thing.
4. **A verdict is cached code.** The member check's form (W-190) for every check: a code instance under the check's owner, with edges, kept in the image, validated at a load by Julia's own validation, ended by Julia's own invalidation. It replaces the reach tables, gives "checked with these versions" by the image's own rule, and closes open issue 280 (the check's cache is its own).
5. **Strict mode asks the insertion.** The runtime computes what a definition would end, hands the list to a hook, and commits or refuses: one computation in place of readers 13 and 14 and the insertion's own. It is useful without traits (a tool that answers "what would this method invalidate").

- **Why it is more principled:** one fact, one home. The readers disagree today wherever their representations do (251; C-115; the join by line).
- **Expected gain:** the check's cost falls to the entries' inference plus the record (with §5's change, by two orders of magnitude on probe 3's module); about 4,000 lines of the library (§3) become queries; GT-12's cost at an edit falls with it.
- **Risk:** the record's format is a second product of inference to keep stable; a check that reads less than optimized code must be shown to agree with the build. The must-refuse corpus (89 rows) and gate `n74_programs_fully_typed` are that test.
- **Migration:** (a) the record beside the present readers, compared on the corpus and the two cores; (b) `fully_typed`'s root causes from the record, reader 12 removed; (c) the verifier on the record; (d) verdicts as check instances; (e) the mode value.

## 3. Where the library does the compiler's work, or the reverse (question 2)

**The line today. Verified** (counts on the heads).

- The diff of Julia against v1.13.2 over `src`, `Compiler/src` and `base`: 20,006 lines added, 2,277 removed, 100 files. `gf.c` grew from 5,396 to 10,575 lines; `subtype.c` by 1,520; `datatype.c` by 1,862; `abstractinterpretation.jl` by 2,192.
- The library: 14,826 lines. Its checks (`standin`, `package`, `declared`, `fullytyped`, `atbox`, `classify`, `composing`, `surface`, `strict`, `check`, `checkinstance`): 8,369 lines, 56 %.
- **The seam:** 8 hooks from the runtime into the library; 56 distinct runtime functions called from the library at 113 sites; 54 distinct names of the compiler's internals used by the library; 66 global tables and switches in the library; 147 `try` blocks in the checks' files (51 in `standin.jl`), most around a call into the compiler, each turning a failure into "nothing".

**Where each side does the other's work.**

| What | Where it is | Where it belongs | Why |
|---|---|---|---|
| The walk at open values: which methods may take a call, which branch folds, which builtin raises (`standin.jl`, 1,534 lines) | library, after inference | the compiler, in the transfer functions (§5) | it derives again what inference knew when it resolved the call; a default-deny rule belongs where the primitive is modelled |
| The boundary pass (`package.jl:116-262`) | library, called from inference | the compiler: a column of §2.4's record | the classification is a function of the call's resolution, the contract and ownership bits the runtime holds |
| Strict mode's walk of backedges (`strict.jl:124-220`) | library | the runtime: the insertion's own list (§2.4, 5) | it is the insertion's algorithm, written twice |
| The reach tables for verdicts | library | Julia's edges (§2.4, 4) | a second invalidation graph |
| The library's records of memberships and checks, rebuilt at each image's load (`_sync_image_checks!`, `_records_from_entry!`, `implement.jl:440-490`; the image hook, 48 ms of the ODE port's load, open issue 255) | library tables mirrored from the runtime's lists | the runtime's entry, read where needed | two homes of one fact; the mirror is the load's cost |
| The closed build's "members by use" (about 25 global tables in `abstractinterpretation.jl`, the rounds in `closed_check`) | the compiler's per-frame interpreter | a whole-program pass of its own, after inference (§5.4) | a flow analysis over the program is not a property of a frame; as rounds of inference it re-infers (W-191: 38,677 instances in round 1) |
| Messages, reports, proposals, the surface's lists | library | library | policy and words |
| Ownership (who owns a module), the modes' macros, `@trait`, `@implement` | library | library | syntax and policy |

- **The rule for the seam** (a proposal): the compiler and runtime own every question whose answer is a function of code, types and the method table (what a call resolves to, what a definition ends, what a check's verdict rests on). The library owns syntax, policy and words. A hook passes a decision point to the library (refuse or follow); it never asks the library to analyse code.
- **The reverse case:** the closed build's rules live in the compiler as global switches read by every inference (`closed_joins()`, `closed_process()`), where they are one client's policy. They belong in the mode value of §2.4.
- **Expected gain:** fewer lines on both sides, and the 147 `try` blocks go with the calls they guard. **Risk:** more of the design in Julia's compiler, which the upstream series must carry (§6). **Migration:** with §2.4 and §5, reader by reader.

## 4. Loads and memberships (question 3)

### 4.1 Finding: ownership is not closed under supertraits

**Severity: blocks the rule the next stage adopts, and G2's strict tier. Verified** (probe 1, §10).

- **The case.** `PA` owns a trait `OldY` and a function `d` with methods at `OldY` and at `Any`. `PC`, a trait module, has `caller(x::Int) = PA.d(x)`, compiled by facts, in the deep class. `PB` owns only a new trait, `@trait N <: PA.OldY`, and declares `@implement N Int`.
- **What happens.** `Int <: OldY` holds. `caller`'s code ends and is compiled again; `caller(1)` changes from `0` to `:set`. No warning by default. No `PirateError` under strict mode. The direct form, `@implement PA.OldY Int` by `PB`, warns by default and is refused under strict mode, naming `d(::Int64)` in `PC.caller`.
- **Why.** `_check_membership_owner` asks the owner of the trait written and of the member (`ownership.jl:343-347`). [Traits §4.5](../reference/traits.md#45-supertraits): "`@implement B S` … makes `S` a member of `A`." So the pair (`Int`, `OldY`) is made by a package that owns neither. `PB` is no stakeholder of `Tuple{typeof(d), Int}`.
- **What it breaks.**
  - G2's strict tier ([design §2.3](../design.md#23-step-3-the-facts-rule-extends-the-guarantee-to-code-that-is-not-fully-typed)): fully typed code compiled by facts was ended by a package that is neither a stakeholder nor counted a pirate.
  - [Facts §10](../reference/facts.md#10-memberships): "A membership is a stakeholder's declaration" holds for the pair written, not for the pairs it makes.
  - The same holds for a trait as a member ([traits §5.9](../reference/traits.md#59-abstract-types-and-traits-as-members)): the owner of trait `Y` declaring `Y` a member of another package's `X` puts every third package's member of `Y` into `X` (reasoned).
  - Two packages can each put `DataFrame` into `Tables.Table` through a subtrait of their own, each serving its operations differently; §4.5 refuses the second at its load. Two unrelated packages that cannot be loaded together is what an orphan rule exists to prevent.
- **Recommendation.** The ownership rule holds for every pair a declaration makes, not only the pair written. [Traits §12.1](../reference/traits.md#121-who-may-declare-a-membership) should say: *"A declaration makes a pair (member, set) for the set written and for each set it joins. Each pair is declared by the owner of its member or of its set, or holds already; a pair made by neither owner is a pirate's."* It is Rust's rule: `impl Sub for T` requires `T: Super` by an implementation the orphan rule allows; it does not make it. In code: `_check_membership_owner` over `membership_superset_sets`' closure, and over the members of a trait declared a member.

### 4.2 Finding: the rule recorded for (B) is false as worded, in two places

[Open issue 284](../open-issues.md#5-implementation-and-measurements): "a membership whose member or set is new with the image changes no compiled code and no dispatch state; only a membership of an older member into an older set is walked."

- **"Whose set is new": false through a supertrait. Verified** (probe 1): `N` is new, `Int` and `OldY` are older, and code compiled before must end. The implementation knows it (compiler §5.5: a membership is walked "through every set its set joins"); the rule's sentence does not. **The rule must speak of the pairs a membership makes:** a pair whose member and set are both older is walked, whichever declaration made it.
- **"Whose member is new … no dispatch state": false for a cache entry at the set. Verified** that the entry exists and that the walk lowers it at a new member's membership (probe 4); **reasoned** that the rule as worded would leave it. With `g(@nospecialize(x::RX))` and an older `g(@nospecialize(x::AbsOld))`, a call at an older member leaves a cache entry at `Tuple{typeof(g), RX}`. A new `struct M <: AbsOld` then joins `RX`. The walk lowers that entry (Julia's invalidation log names it: `invalidate_mt_cache`), and `g(M())` answers `:abs`. No method is inserted with or after the membership, so (B)'s insertions do not make this change; with "nothing is cleared for them" the entry would answer `:set`. It is R11's mechanism (the Opus review, §5.4) with the more specific method older than the image. A method compiled once at a set is the design's central pattern (the forwarder of a trait that erases by default is `@nospecialize` at the trait), so entries at sets are the normal case.
- **Recommendation.** State the rule on three things, each with its reason:
  1. *Code* compiled before the image is ended only through a pair whose member and set are both older (§4.1's closure makes those rare: §4.3), and through its edges on a set's memberships, which every membership's method meets ([compiler §5.6](../reference/compiler.md#56-the-memberships-method-and-the-edges)).
  2. *Cache entries at a set* are lowered at every membership of the set: an index from a set to the cache entries whose signature names it (the entries of methods compiled once there), read at the membership. No table scan, no replay.
  3. *Dispatch's own state* needs no membership at all: §4.4.

### 4.3 What the walk is for, and what is left of it

- **The walk exists because a membership changes which existing methods apply at existing types.** In Julia subtyping never changes, so every structure dispatch derives from the method table is a function of the table alone. Here it is a function of the table and the memberships in force, and each structure is patched when a membership arrives: code through edges, cache entries, fast paths, interferences. The patches are the replays: 2,000 lines of `gf.c` (`:4021-6104`), ten kinds of replay signature in compiler §5.5, and corpus rows R8 to R11, C-185, C-186.
- **Its cost is set by the number of methods, not by what can change. Verified** (probe 4): one membership of a new type in a trait with no contract and one method makes 186 replays. E-587: 96 % of the library's 15,164 replays are of the 128 methods whose variable another argument binds, each at every set of each walk's closure; none ends code.
- **With ownership closed (§4.1), a pair of an older member and an older set is made only by:** a pirate; a package extension; a joint owner; and one owner spread over several images, which is Julia (a standard library's membership of Base's type in Base's set) and the library's own memberships of Base's types in Base's sets. Each is already a named exception of G2 ([design §2.2](../design.md#22-step-2-refuse-the-pirates-that-would-win-and-fully-typed-code-is-never-invalidated)). Every other pair has a side that is new with its image, since the declarer defines the member or the set.
- **So the load's work has a name per part:** the 1,392 replays left at the library's load (open issue 284) are the last kind. Rule 23 already says where they go: "A trait whose operations are Base's … is Base's: declared in its image." With BaseTraits' memberships of Base's types written into the system image, the library's load walks nothing.

### 4.4 The proposal: dispatch's state does not depend on the memberships in force

**What it replaces:** the walk's updates of fast paths and interferences; the cut's change (C) (clear-only walks: 0.03 to 0.2 s a load, `ftl/README.md` §5); the need for (B)'s order of insertion.

- **The rule.** `METHOD_SIG_LATEST_ONLY` and `Method.interferences` are computed at a method's insertion against what *could* join, not what has joined: a method at a set meets a method at any type that could join the set (`jl_could_join`, [compiler §4.7](../reference/compiler.md#47-three-layers), already the third layer). A lookup asks the exact relation in its world, as §5.2 already says for a pair in which a set occurs.
- **Then a membership changes no state of dispatch.** It changes what a lookup answers, which is world-checked already. What is left to patch at a membership is what was derived from answers: code (through edges and, for an older pair, the walk) and cache entries (§4.2's index).
- **Why it is more principled:** the state returns to being a function of the method table, as in Julia. R8, R9 and R10 (a fast path left set) cannot occur: no order of methods and memberships is special.
- **What it costs:** a method keeps no fast path where its function has a method at a set that one of its types could join. That is bounded by the set-to-methods index ([compiler §5.1](../reference/compiler.md#51-the-method-table)); a function with no method at a set is as on v1.13.2. Fewer edges take `verify_call`'s shortcut at a load; to measure on the forks' load (E-589's harness, `statediff` for the count).
- **(B) is then optional.** It stays the right order (an image's methods meet its memberships at their insertion), but soundness no longer rests on it.

### 4.5 The model after it

| Layer | Depends on | Patched at a membership by |
|---|---|---|
| The entries on a `TypeName` | declarations | themselves, copy-on-write (as now) |
| `<:`, `isa`, intersection | entries, per world | nothing (as now) |
| Fast paths, interferences | the method table and "could join" | nothing (§4.4) |
| Cache entries at a set | lookups at the set | the set's index (§4.2) |
| Cache entries and code at an older member | lookups at the member | the walk, for a pair both older (pirates, extensions, joint owners) |
| Code that folded an answer about a set | edges on `Core.implements` | the membership's method (as now) |

- **Is there a model cheaper still?** Three were considered.
  - *Memberships outside subtyping* (a predicate dispatch asks apart): gives up "a trait is an abstract type" (G-8), and `All{X, Y}`, the three layers and GT-9's cost with it. It is the larger simplification of the runtime (§6), and not what the design is. Not proposed.
  - *A world per image* (an image's code sees only its dependencies' memberships): against Julia's rule that a call sees the latest world; the walk becomes a validation at every later load. Not proposed.
  - *Sealing by ownership* is what §4.1 to §4.3 give, by the design's own rule: once ownership is closed, a new side means no code to end.
- **Keeping the membership's method** ([compiler §5.6](../reference/compiler.md#56-the-memberships-method-and-the-edges)) is right: the edges of folded answers are Julia's own, in a session and in an image. What open issue 180 (a) measures (293 µs a membership with 2,000 negatives folded) is its one cost, with a known fix (a function per set).
- **Expected gain.** A load of a package whose memberships each have a new side costs the entries, their methods and the set indexes: no replay, no scan. On E-589's numbers the walk's share is what separates the library's 0.18 to 0.22 s from Dates' 36 to 40 ms, the ODE port's 0.67 to 0.70 s from PlainODE's (0.27 s on an earlier head, E-536), and NetworkDynamics' 3.5 to 3.7 s. The forks' REPL session is 2.2 to 2.3 s with about 1.3 s of load (E-564, E-589): the load is now its largest part.
- **Risk.** "Could join" must be the upper bound of every later membership, patterns and bounded variables included; the audit's set-folds report (`experiments/implementation/audit/`) and `statediff` are the tools. §4.1's rule refuses declarations that are accepted today: count them in the ports first (a subtrait of another package's trait with a member the declarer does not own).
- **Migration.** (1) §4.1's rule as a warning, counted over the library, the ports and NetworkDynamics. (2) The set's index of cache entries; probe 4 and R11 as its rows. (3) The fast path and interferences by "could join"; `statediff` against the walk in full. (4) The walk only for pairs both older; the per-replay log (`JULIA_MEMBERSHIP_REPLAY_LOG`) must show none at the library's and the ports' loads but the kinds of §4.3. (5) BaseTraits' memberships of Base's types into the system image.

## 5. The fully typed path (question 4)

### 5.1 What the check is today

- **A sample, and repairs.** A `where` variable is checked at a fresh concrete type, `Opaque{k}` ([traits §14.1](../reference/traits.md#141-the-opaque-stand-in)). Julia's inference at a concrete type answers "what happens at this type". The claim is "at every type". So each way Julia can tell types apart is found and repaired after the inference: dispatch, builtins, folded branches, layout, tests by methods, generated functions. The must-refuse corpus holds 89 rows, "one row per way a type can be told apart" (lemma H's evidence).
- **Three kinds of archetype** for one idea: the box `Dynamic{X}` for a variable bounded by a trait; `Opaque{k}` for an unbounded one; a fresh `mutable struct <: S` for one bounded by an abstract type. A fourth is being added for T-199 (a stand-in the compiler takes as a member of its bound).
- **Narrowing is the entry checked again,** per test, at a fresh stand-in, to two levels; a test past them is a fault (§14.1).
- **The engine is the closed build's** (`closed_check`): inference of everything reachable, the optimizer, the build's verifier over optimized code. A package's check switches the closed rules off (`closed_program`), which leaves a whole-program engine doing a modular job.
- **Its traces** (the Deviations): T-194 (556 method instances at stand-ins stay in `ODECore`'s image; "Julia has no way to take an instance back"), T-181 and T-183 (an internal callee and an abstract value read at the abstract type, not a stand-in), T-193 (Base's undeclared functions not narrowed), T-180 (a verdict's reach is in no image), T-199 (a same-type operation between two values of one variable refused, because the box is an existential and the variable is not).

### 5.2 The verdict on the foundation

**The rules are Rust's and are right. The engine is not the rules' engine.**

- Rules 5, 7, 10, 13, 22, 23 and 26 say: every call at an open value goes to an operation, a declared function or an owner-only function; a declaration types the call; a method is held to its declaration where it is defined; the check stops at a declaration. That is checking a body against bounds. Lemma H is the parametricity it needs.
- The engine reaches the same verdicts the long way: it infers the callees it need not read, at a type it must then prove was not looked at.
- **What the stand-in gets right:** Julia's lattice cannot say "a value of exactly the unknown `T`". Inference at `Vector{T} where T` types `v[1]` as `Any` and loses that it may be pushed back. A fresh type per variable keeps it. Rust's checker does the same with a placeholder type. So a stand-in type stays.
- **What it gets wrong:** the stand-in is an ordinary concrete type, so inference treats it as known. A placeholder must be opaque to the checker by construction. Here opacity is restored by a second reading and a comparison (§2.1, reader 6), case by case.

### 5.3 The proposal: a bounds check

**What it replaces:** the package half of the closed check, the boundary pass, the stand-in walk, narrowing by levels, rule 10's separate judge (readers 3, 5, 6, 7, 8, 15 of §2.1).

**The check of one method is one typing pass of its body in an environment.**

1. **The environment.** A stand-in type per `where` variable, and for each bound an *assumed membership*: the stand-in is taken as a member of its trait, with the trait's parameters at stand-ins of their own. The check's input, no declaration (`ClosedCheck.assumed` is this mechanism today). One kind of archetype: T-199's fix is the general rule, not the numeric tier's case. An argument typed by a trait with no variable stays at the box, which is the code that runs.
2. **Four ways a call that takes an open value is typed, and no fifth:**
   - *an operation* of a trait the stand-in is assumed in: the contract's entry with `Self` the stand-in. Two values of one variable have one type, so `+(a::Self, b::Self)::Self` types `x + y` (T-199);
   - *a declared function:* the declaration's result, its variables bound by the call's types. The callee is not read;
   - *the module's own function without a declaration:* its body is the module's to check. Every method that may take the call for some type the variable may be is typed, each with the stand-in narrowed to what its signature asks, and the results are joined. This is inference's own split over matches; it is uniform dispatch (lemma H) as the rule of the lookup, not a comparison after it. Each (method, narrowed types) is typed once per package check;
   - *a builtin,* by a table: uniform at every type (`===`, `typeof`, `tuple`, a field of a struct that holds the stand-in), a type test, or refused (a field of the stand-in itself, layout, `sizeof`).
   - Anything else is a fault: default deny, as FT-S1 made it.
3. **Opacity is the transfer functions'.** Where an argument's type holds a stand-in: the lookup asks which methods may take the call for some type under the bound (`_generalize`'s question, asked once, in the lookup); nothing is evaluated at compile time or folded from the stand-in's layout; a generated function is refused. Then no branch folds "at the stand-in only", and reader 6's comparison has nothing to find.
4. **A type test narrows in the same pass.** In the branch of `x isa S`, `x` is a new stand-in under `S`. Inference's `Conditional` does this for types today; [compiler §4.8](../reference/compiler.md#48-negatives-fold-with-an-edge-positives-through-entries) already says "a test proves its own positive". Any depth, one pass, no second check.
5. **No other owner's body is read.** A call into another owner's undeclared function at an open value is a fault under the surface, or rule 14's residual. At concrete types it is an *obligation on that owner's code*: the call's signature is recorded, and its verdict is a check instance of its own (§2.4, 4), kept in the store across sessions under the owner's build. Base's code at `sortperm(::Vector{Float64})` is the same for every package: its verdict is computed once per build of Julia, not in every package's precompile.
6. **The check makes no method instance in a method's table.** Its frames are instances of its own, in no table; T-194 goes.
7. **A closure passed to a declared function** is checked against the `Callable{A, S}` bound of that argument: its body typed at `A`, its result within `S`. The callee is not read "because the argument carries the module's code" (`carries_module_code`, `abstractinterpretation.jl:360`); the bound says what the callee may do with it.

- **Why it is more principled.** The claim is "for every type"; the pass computes with "some type under the bound". Soundness is the pass's construction, where today it is 89 rows of evidence. Lemma H becomes a property of three transfer functions (the lookup, the builtin table, no folding).
- **Evidence that the cost is the engine's.** Probe 3: 29 ms an entry against 0.07 ms of inference. E-582: Base's code 36 to 43 % of the warm check, the boundary hook 19 to 22 %; with the stop at a declaration built, the check is 12 % shorter (E-582) and 21 to 23 % with `convert`'s tier (E-584): the tiers cut what each declaration covers, one at a time.
- **Expected gain.** GT-39's factor (×2.8 and ×8.3 on the two cores, E-584) to near 1: the check costs the entries' own typing plus the lookups. Narrowing without a level bound. T-181, T-183, T-194, T-199 and the two-level fault go by construction; T-193 becomes a fault or a recorded obligation. About 2,500 lines of `standin.jl` and `package.jl`, and the package branch of `ClosedCheck`, are replaced by an interpreter of the compiler's with three overridden transfer functions.
- **What it would take.**
  - An interpreter type in the compiler for the check (the third, in place of `DefinitionCheckInterpreter` and the package mode of `ClosedCheck`): the declared call and the operation's call are built (`abstractinterpretation.jl:296-330`; rule 16); to add: the lookup under the bound, the builtin table, no evaluation at a stand-in, the assumed memberships read by subtyping for the stand-in's type only.
  - Summaries of the module's own functions per check.
  - Verdicts as check instances (W-190's form), with the obligations on other owners' code as their edges.
  - §2.4's record as what the pass leaves.
- **What stays hard,** and is hard today:
  - idioms that are tests by dispatch (`_f(x)` beside `_f(x::AbstractArray)`) are split, and each arm must type: more faults reported than a sample finds, each true for some type;
  - code the lowering makes (iteration, keyword sorters, broadcasting) needs its functions declared or owned; broadcasting over an open element type has no declaration and is a fault;
  - Base's trait functions and `Val`-style dispatch on a type's properties are case analyses that must be declared (FT-T1 did the first).
- **Risk.** A second checker beside inference can drift from what the build does. The gate is agreement: on the must-refuse corpus (every row refused), on `TableCore` and `ODECore` (the same verdict per entry, or a difference explained), and FT-8's programs (a package that passes builds). The first design choice to settle by a probe, not by argument: the stand-in as a concrete type with opacity in the transfer functions (the smallest step from today), or as a fresh trait under its bound whose one unknown member all its values share (the type system's own "members may come later": lookups that keep what could join, tests that do not fold and `All{…}` for a narrowed branch are built for sets).
- **Migration.** (1) The lookup under the bound and the builtin table inside the present check's inference, with reader 6 kept as a comparison: it must find nothing. (2) Assumed memberships for every bounded variable (T-199's fix, general). (3) Narrowing in the pass; the levels removed. (4) The stop at every other owner's function, with obligations as check instances in the store. (5) The check's own frames; the optimizer and the verifier out of a package's check. Each step is measured on E-584's harness and the corpus.

### 5.4 The closed build: infer once, count, generate

**What it replaces:** the rounds of `closed_check` and of a build (up to 16), and about 25 global tables in `abstractinterpretation.jl` that note which types reach which places while frames are inferred.

- **Why the rounds exist:** a split over a set's members is inferred, so a new member found in a round changes inferred results, and callers are inferred again. W-191: `Column`'s members 16, 220, 516; 38,677 instances in round 1; the city report's build past an hour (E-567).
- **In fully typed code the rounds have nothing to compute** (the design note §3 says so and builds nothing yet): a call at a set's value is typed by its declaration (rules 13, 22), so no inferred result depends on which members exist.
- **The shape:** (1) infer the program once, operations at sets typed by their declarations; (2) one pass over the result finds the member types the program can make (the types constructed in reachable code, met with the memberships), to a fixed point over reachable code, with no inference; (3) code generation emits each split or table over those members. It is how Rust's and Swift's builds are staged: type checking, then collection of what to instantiate, then code.
- **The set by use at a place** (a value typed `Any` that the build follows) is the same pass over the same record, for code that is not fully typed (Base's printing). It is a flow analysis of the program; as tables filled during per-frame inference it is order-dependent and needs the rounds to settle.
- **Expected gain:** W-191's build from past an hour toward the object step's time (13 s for the ODE program, E-519); the closed check in a session from 10.9 s at the first call (E-562) toward one inference of the program; the 25 tables become one pass's local state.
- **Risk:** code that is not fully typed still wants inferred splits for speed. Keep the inferred split there as an optimization after the count, never as what decides the members.
- **Migration:** after §2.4's record (the pass reads it) and FT-7 (a port's core fully typed), on `csvdf` and the city report (E-573's programs).
