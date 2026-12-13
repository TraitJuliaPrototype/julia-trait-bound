# Review (Fable): the architecture of the implementation (2026-12-13)

**Progress:** complete: §1 to §10 are written.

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
| 8 | rule 10's judge | `_judge_results`, `declared.jl:398`; `_infer_new_method`, `implement.jl:622` | each method of a declared function at its declaration | a fresh interpreter per method, nothing kept; reader 3's rows, or a package check of its own, where the result names a variable |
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
- **Rule 10's judge infers methods the package check also infers as entries** (readers 8 and 3). Where the declared result names no variable, the common case (`::String`, `::Int`, `::Nothing`), it infers the method with a fresh interpreter and keeps nothing (`_judge_free`, `declared.jl:488`). Where it names one, it reads the package check's rows for an entry at the same check signature, and runs a package check of its own for the rest (`declared.jl:423-446`). The Fable review of 2026-12-11 said "one machinery, not two"; it is one for the second case and two for the first.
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
- **Expected gain:** the check's cost falls to the entries' inference plus the record (with §5's change, by two orders of magnitude on probe 3's module); by my estimate about 4,000 of the library's 8,369 lines of checks (§3) become queries; GT-12's cost at an edit falls with it.
- **Risk:** the record's format is a second product of inference to keep stable; a check that reads less than optimized code must be shown to agree with the build. The must-refuse corpus (89 rows) and gate `n74_programs_fully_typed` are that test.
- **Migration:** (a) the record beside the present readers, compared on the corpus and the two cores; (b) `fully_typed`'s root causes from the record, reader 12 removed; (c) the verifier on the record; (d) verdicts as check instances; (e) the mode value.

## 3. Where the library does the compiler's work, or the reverse (question 2)

**The line today. Verified** (counts on the heads).

- The diff of Julia against v1.13.2 over `src`, `Compiler/src` and `base`: 20,006 lines added, 2,277 removed, 100 files. `gf.c` grew from 5,396 to 10,575 lines; `subtype.c` by 1,520; `datatype.c` by 1,862; `abstractinterpretation.jl` by 2,192.
- The library: 14,826 lines. Its checks (`standin`, `package`, `declared`, `fullytyped`, `atbox`, `classify`, `composing`, `surface`, `strict`, `check`, `checkinstance`): 8,369 lines, 56 %.
- **The seam:** 8 hooks from the runtime into the library; 56 distinct runtime functions called from the library at 113 sites; 54 distinct names of the compiler's internals used by the library; 66 global tables and switches in the library; 150 `try` blocks in the checks' files (51 in `standin.jl`), most around a call into the compiler, each turning a failure into "nothing".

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
- **Expected gain:** fewer lines on both sides, and the `try` blocks go with the calls they guard. **Risk:** more of the design in Julia's compiler, which the upstream series must carry (§6). **Migration:** with §2.4 and §5, reader by reader.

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
- **"Whose member is new … no dispatch state": false, as dispatch is built, for a cache entry at the set. Verified** that the entry exists and that the walk lowers it at a new member's membership (probe 4); **reasoned** that the rule as worded would leave it. With `g(@nospecialize(x::RX))` and an older `g(@nospecialize(x::AbsOld))`, a call at an older member leaves a cache entry at `Tuple{typeof(g), RX}`. A new `struct M <: AbsOld` then joins `RX`. The walk lowers that entry (Julia's invalidation log names it: `invalidate_mt_cache`), and `g(M())` answers `:abs`. No method is inserted with or after the membership, so (B)'s insertions do not make this change; with "nothing is cleared for them" the entry would answer `:set`. It is R11's mechanism (the Opus review, §5.4) with the more specific method older than the image. A method compiled once at a set is the design's central pattern (the forwarder of a trait that erases by default is `@nospecialize` at the trait), so entries at sets are the normal case.
- **Recommendation.** State the rule on three things, each with its reason:
  1. *Code* compiled before the image is ended only through a pair whose member and set are both older (§4.1's closure makes those rare: §4.3), and through its edges on a set's memberships, which every membership's method meets ([compiler §5.6](../reference/compiler.md#56-the-memberships-method-and-the-edges)).
  2. *A cache entry at a signature wider than its call* (a method compiled once at a set, or at an abstract type) is made with a guard for every method that could meet it, not only those that meet it in that world: §4.4. Then a later membership finds the guard in place, and nothing is lowered. The entry of probe 4 has no guard for `g(::AbsOld)` because the lookup that made it dropped that method as met only at an intersection no type was in (`cache_method`, `gf.c:2005-2056`: the guards are the other matches of `ml_matches` at the entry's signature; reasoned from the code and from the lowering probe 4 shows). An entry at an older abstract supertype of the new member is of the same kind (`k(@nospecialize(a::AbsOld), b)` cached at `(AbsOld, Int)` beside `k(::RX, ::Int)`: ambiguous at the new member; reasoned).
  3. *Dispatch's own state* needs no membership at all: §4.4.

### 4.3 What the walk is for, and what is left of it

- **The walk exists because a membership changes which existing methods apply at existing types.** In Julia subtyping never changes, so every structure dispatch derives from the method table is a function of the table alone. Here it is a function of the table and the memberships in force, and each structure is patched when a membership arrives: code through edges, cache entries, fast paths, interferences. The patches are the replays: 2,000 lines of `gf.c` (`:4021-6104`), about ten kinds of replay signature in compiler §5.5, and corpus rows R8 to R11, C-185, C-186.
- **Its cost is set by the number of methods, not by what can change. Verified** (probe 4): one membership of a new type in a trait with no contract and one method makes 186 replays. E-587: 96 % of the library's 15,164 replays are of the 128 methods whose variable another argument binds, each at every set of each walk's closure; none ends code.
- **With ownership closed (§4.1), a pair of an older member and an older set is made only by:** a pirate; a package extension; a joint owner; and one owner spread over several images, which is Julia (a standard library's membership of Base's type in Base's set; open issue 19 asks the same of its methods, §7.2) and the library's own memberships of Base's types in Base's sets. Each is already a named exception of G2 ([design §2.2](../design.md#22-step-2-refuse-the-pirates-that-would-win-and-fully-typed-code-is-never-invalidated)). Every other pair has a side that is new with its image, since the declarer defines the member or the set.
- **So the load's work has a name per part:** the 1,392 replays left at the library's load (open issue 284) are the last kind. Rule 23 already says where they go: "A trait whose operations are Base's … is Base's: declared in its image." With BaseTraits' memberships of Base's types written into the system image, the library's load walks nothing.

### 4.4 The proposal: dispatch's state does not depend on the memberships in force

**What it replaces:** the walk's updates of fast paths and interferences, and its lowering of cache entries at a set; the cut's change (C) (clear-only walks: 0.03 to 0.2 s a load, `ftl/README.md` §5) and C-186's lowering at a member left out; the need for (B)'s order of insertion.

- **The rule.** Everything dispatch derives and keeps is computed against what *could* join, not what has joined: `METHOD_SIG_LATEST_ONLY` and `Method.interferences` at a method's insertion, the guards of a cache entry at a widened signature, and an insertion's search for the cache entries it meets. A method at a set meets a method at any type that could join the set (`jl_could_join`, [compiler §4.7](../reference/compiler.md#47-three-layers), already the third layer). Only a lookup asks the exact relation in its world, as §5.2 already says for a pair in which a set occurs.
- **Then a membership changes no state of dispatch.** It changes what a lookup answers, which is world-checked already. What is left to patch at a membership is what was derived from an answer at the member's own types: code (through edges and, for an older pair, the walk) and the cache entries at an older member's concrete signatures (the same walk).
- **Why it is more principled:** the state returns to being a function of the method table, as in Julia. R8, R9 and R10 (a fast path left set) and R11 (an entry at a set with no guard) cannot occur: no order of methods and memberships is special.
- **What it costs:** a method keeps no fast path where its function has a method at a set that one of its types could join, and an entry at a widened signature carries more guards (past `MAX_UNSPECIALIZED_CONFLICTS` it is kept at the call's own types, as in Julia). That is bounded by the set-to-methods index ([compiler §5.1](../reference/compiler.md#51-the-method-table)); a function with no method at a set is as on v1.13.2. Fewer edges take `verify_call`'s shortcut at a load; to measure on the forks' load (E-589's harness, `statediff` for the count).
- **(B) is then optional.** It stays the right order (an image's methods meet its memberships at their insertion), but soundness no longer rests on it.

### 4.5 The model after it

| Layer | Depends on | Patched at a membership by |
|---|---|---|
| The entries on a `TypeName` | declarations | themselves, copy-on-write (as now) |
| `<:`, `isa`, intersection | entries, per world | nothing (as now) |
| Fast paths, interferences | the method table and "could join" | nothing (§4.4) |
| Cache entries at a widened signature (a set, an abstract type) | the lookup that made them, with guards by "could join" | nothing (§4.4) |
| Cache entries and code at an older member's own types | lookups at the member | the walk, for a pair both older (pirates, extensions, joint owners) |
| Code that folded an answer about a set | edges on `Core.implements` | the membership's method (as now) |

- **Is there a model cheaper still?** Three were considered.
  - *Memberships outside subtyping* (a predicate dispatch asks apart): gives up "a trait is an abstract type" (G-8), and `All{X, Y}`, the three layers and GT-9's cost with it. It is the larger simplification of the runtime (§6), and not what the design is. Not proposed.
  - *A world per image* (an image's code sees only its dependencies' memberships): against Julia's rule that a call sees the latest world; the walk becomes a validation at every later load. Not proposed.
  - *Sealing by ownership* is what §4.1 to §4.3 give, by the design's own rule: once ownership is closed, a new side means no code to end.
- **Keeping the membership's method** ([compiler §5.6](../reference/compiler.md#56-the-memberships-method-and-the-edges)) is right: the edges of folded answers are Julia's own, in a session and in an image. What open issue 180 (a) measures (293 µs a membership with 2,000 negatives folded) is its one cost, with a known fix (a function per set).
- **Expected gain.** A load of a package whose memberships each have a new side costs the entries and their methods: no replay, no scan. On E-589's numbers the walk's share is what separates the library's 0.18 to 0.22 s from Dates' 36 to 40 ms, the ODE port's 0.67 to 0.70 s from PlainODE's (0.27 s on an earlier head, E-536), and NetworkDynamics' 3.5 to 3.7 s. The forks' load is 1.34 to 1.39 s on the heads, against upstream's 0.63 to 0.65 s on vanilla (E-589, E-516). **The forks' REPL session is not measured on the heads:** its 2.2 to 2.3 s (E-564) is of julia 7334021510 (2026-12-06), before the replays of e996deb31f (2026-12-08), with imports of 0.76 to 0.78 s. If the two harnesses agree, the session on the heads is about 0.6 s longer, and the load is its largest part.
- **Risk.** "Could join" must be the upper bound of every later membership, patterns and bounded variables included; the audit's set-folds report (`experiments/implementation/audit/`) and `statediff` are the tools. §4.1's rule refuses declarations that are accepted today: count them in the ports first (a subtrait of another package's trait with a member the declarer does not own).
- **Migration.** (1) §4.1's rule as a warning, counted over the library, the ports and NetworkDynamics. (2) Cache guards by "could join"; probe 4 and R11 as its rows, with `tools/cachecheck` over the corpus. (3) The fast path and interferences by "could join"; `statediff` against the walk in full. (4) The walk only for pairs both older; the per-replay log (`JULIA_MEMBERSHIP_REPLAY_LOG`) must show none at the library's and the ports' loads but the kinds of §4.3. (5) BaseTraits' memberships of Base's types into the system image.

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
- **What the stand-in gets right:** Julia's lattice cannot say "a value of exactly the unknown `T`". Inference at `Vector{T} where T` types `v[1]` as `Any` and loses that it may be pushed back (Julia's behaviour; not probed here). A fresh type per variable keeps it. Rust's checker does the same with a placeholder type. So a stand-in type stays.
- **What it gets wrong:** the stand-in is an ordinary concrete type, so inference treats it as known. A placeholder must be opaque to the checker by construction. Here opacity is restored by a second reading and a comparison (§2.1, reader 6), case by case.

### 5.3 The proposal: a bounds check

**What it replaces:** the package half of the closed check, the boundary pass, the stand-in walk, narrowing by levels, rule 10's separate judge (readers 3, 5, 6, 7, 8, 15 of §2.1).

**The check of one method is one typing pass of its body in an environment.**

1. **The environment.** A stand-in type per `where` variable, and for each bound an *assumed membership*: the stand-in is taken as a member of its trait, with the trait's parameters at stand-ins of their own. The check's input, no declaration (`ClosedCheck.assumed`, the members given to the check at a place, is its precedent). One kind of archetype: T-199's fix is the general rule, not the numeric tier's case. An argument typed by a trait with no variable stays at the box, which is the code that runs.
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
- **Evidence that the cost is the engine's.** Probe 3: 29 ms an entry against 0.07 ms of inference. E-582: Base's code 36 to 43 % of the warm check, the boundary hook 19 to 22 %; with the stop at a declaration built, `ODECore`'s precompile is 12 % shorter and its warm check no shorter (E-582); with `convert`'s tier both are 21 to 23 % shorter (E-584). The tiers cut what each declaration covers, one at a time.
- **Expected gain.** GT-39's factor (×2.8 and ×8.3 on the two cores, E-584) to near 1: the check costs the entries' own typing plus the lookups. Narrowing without a level bound. T-181, T-183, T-194, T-199 and the two-level fault go by construction; T-193 becomes a fault or a recorded obligation. Most of `standin.jl` and `package.jl` (2,699 lines), and the package branch of `ClosedCheck`, are replaced by an interpreter of the compiler's with three overridden transfer functions.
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
- **The shape:** (1) infer the program once, operations at sets typed by their declarations; (2) a worklist finds the member types the program can make (the types constructed in reachable code, met with the memberships): a member's method at the member is inferred once, when it becomes reachable, and no caller is inferred again, since its types did not rest on the members; (3) code generation emits each split or table over those members. It is how Rust's and Swift's builds are staged: type checking, then collection of what to instantiate, then code.
- **The set by use at a place** (a value typed `Any` that the build follows) is the same pass over the same record, for code that is not fully typed (Base's printing). It is a flow analysis of the program; as tables filled during per-frame inference it is order-dependent and needs the rounds to settle.
- **Expected gain:** W-191's build from past an hour toward the object step's time (13 s for the ODE program, E-519); the closed check in a session from 10.9 s at the first call (E-562) toward one inference of the program; the tables become one pass's local state.
- **Risk:** code that is not fully typed still wants inferred splits for speed. Keep the inferred split there as an optimization after the count, never as what decides the members.
- **Migration:** after §2.4's record (the pass reads it) and FT-7 (a port's core fully typed), on `csvdf` and the city report (E-573's programs).

## 6. The complexity budget (question 5; the goals' G-8)

### 6.1 What a user meets

**Verified** (counts on TraitWorld 4fc42fa and the glossary).

- **87 exported names:** 12 macros, 11 error types, 21 names of checks and reports (`check_definitions`, `classify`, `check_at_box`, `fully_typed`, `verify_main`, `check_declared`, `check_fully_typed`, `check_method`, `check_signature`, `check_added_behaviour`, `method_ambiguities`, …). The glossary has 56 terms.
- **Twelve switches:** the policy per module; the setting (product, `all`); strict mode; `no_pirates`; `bounded`; fully typed mode (enforce, warn; per module, per method); concrete parts (enforce, warn; per trait, module, method); `surface`; `owner_only`; erasing by default; `strict_base`; the store.
- **Three senses of "fully typed":** in a session, when closed, and of a package. **Three archetypes** in the check (§5.1). **Three ways to give a function a type:** an operation of a trait, `@declare`, a written result.
- **What the ports use** (non-test source of the seven package repositories, counted by `grep`):

| Name | TraitDifferentialEquations | TraitMakie | TraitTables | TraitCSV | TraitReport | forks | ndport |
|---|---|---|---|---|---|---|---|
| `@trait` | 25 | 7 | 1 | 1 | 2 | 9 | 10 |
| `@implement` | 77 | 38 | 1 | 6 | 3 | 22 | 18 |
| `@trait_module` | 11 | 2 | 1 | 1 | 1 | 10 | 20 |
| `Dynamic{` | 90 | 25 | 0 | 0 | 0 | 5 | 0 |
| `compiled_for(` | 6 | 0 | 4 | 1 | 0 | 18 | 51 |
| `@unbounded` | 8 | 0 | 0 | 0 | 0 | 4 | 0 |
| `@joint_owners` | 0 | 1 | 0 | 0 | 0 | 0 | 2 |
| `no_pirates` | 0 | 0 | 0 | 0 | 0 | 2 | 0 |
| `@default_dynamic` | 1 | 0 | 0 | 0 | 0 | 0 | 0 |
| `@bounded`, `@enforce_concrete_only`, `@warn_on_abstract`, `@owner_only`, `@declare`, `@enforce_fully_typed`, `@warn_not_fully_typed` | 0 | 0 | 0 | 0 | 0 | 0 | 0 |

- **So the design as used is five names:** `@trait`, `@implement`, `@trait_module`, `Dynamic{X}`, `compiled_for`. That part is teachable, and G-8's claim holds for it.
- **No package in the workspace is in a fully typed mode or declares a signature.** The 26 rules, the surface and the package check have gates and a corpus, and no user yet (FT-7 is the first). Their teaching cost is unknown, and their design is still free to change shape.

### 6.2 What a core developer maintains

**Verified** (§3's counts; [the inventory](../design/julia-changes.md) §5).

- 20,006 lines added to Julia over 100 files; 308 rows in the inventory; `gf.c` doubled.
- Seven flavours of inference (§2.1); about 25 global tables for the closed build; 8 hooks; about ten kinds of replay signature; three layers of questions about a set; two policies with code of each per method; two system images.
- **The asymmetry.** The facts series is 1,555 lines in 32 files, and alone it keeps upstream CSV and DataFrames through nine loads: 14 of 3,461 instances lost against 424 of 4,662, the work after the loads 1.36 to 1.46 s against 5.18 to 5.29 s (E-534). The whole stack as patches was 14,791 lines in 86 files at its last count, tests included, and the diff of `src`, `Compiler/src` and `base` is 20,006 lines now. So G-1's headline on packages as they are costs about a tenth of the change. Traits buy G-5, G-6, erasure (the forks' first work 0.20 s against 1.77 s by facts, E-536) and a cheap facts rule. That is a fair price only if the traits' part is kept as small as its rules.

### 6.3 What could go

| What | Why it can go | What replaces it |
|---|---|---|
| 21 names of checks and reports, 11 error types | they are readings of one question (§2) | `check(M)` and `check(f, types)` with one report; a fault has a kind, a place and an owner; one error type per time it is raised (a definition, a module's end, a load, a build) |
| `@bounded` and the `bounded` option; `classify` (492 lines), `check_at_box` | in a fully typed module `bounded` is the package check already (traits §7.3, last bullet); outside it is T-172's sample. No port writes `@bounded`. | the check's warn level for a trait module; `@unbounded` stays as the one mark |
| `@enforce_concrete_only`, `@warn_on_abstract` | no use in any port; rules 6 and 8 say it for a fully typed module | the optional extensions, beside keys |
| The stand-in walk, narrowing by levels, the boundary pass, rule 10's judge, the reach tables | §5.3, §2.4 | the bounds check and the record |
| The walk's updates of dispatch's state; (C); the cut's four parts | §4.4 | state and cache guards by "could join" |
| The closed build's tables and rounds | §5.4 | one pass after inference |
| The product setting as a setting users choose | §7.2 | one setting; the product setting kept as the regression control |
| Five of the eight hooks | the library decides, it does not analyse (§3) | three decision points: a definition (follow or refuse), a membership (check), a load (report) |
| "Fully typed in a session" as a user's term | it is a bit on code (§2.2), and differs from "when closed" only where a build splits over members | one term for users: fully typed; the difference stays in the compiler reference |

- **What must stay:** the trait as an abstract type with a contract and late membership; `All{X, Y}` (two bounds on one argument need it); the box and the wrapper; ownership with pirates named; declared signatures; the membership's method and its edges.
- **A rule for the budget** (a proposal): a concept enters the references when a port uses it, and a mechanism enters Julia when a rule needs it and no existing mechanism of Julia answers. By that rule the readers of §2.1 and the patches of §4.3 would have been questions before they were code.

## 7. The performance architecture (question 6)

### 7.1 What the evidence says about where time goes

- **Code generation, not inference, is a session's compile time.** A plain session: 7.31 s of code generation, 1.66 s of inference (E-536). NetworkDynamics' workload: 27.0 s and 6.6 s; of 37.5 s of compiling, 30.3 s is compositions of packages. E-548: code generation is 74 % of a workload of new code.
- **So inference by declarations does not shorten sessions.** It shortens the check (GT-39: precompile ×2.8 and ×8.3) and the build (W-191). The design note §3 should say which of the two it expects to win; the evidence says the check and the build.
- **What shortens sessions is native code not generated, or kept:**
  - erasing at a package's boundary: the forks' first work 0.20 s, upstream by facts 1.77 s, plain 4.42 s (E-536);
  - the store: upstream as it is, 2.74 to 2.93 s with the store filled, 7.26 to 7.50 s without, 12.09 to 12.14 s plain, pandas 0.70 to 0.73 s (E-564).
- **What lengthens them is the design's own:** the load (§4: the forks 1.34 to 1.39 s against upstream's 0.63 to 0.65 s), and code lost after unrelated loads: the forks' work after nine loads takes 1.91 to 2.03 s against 0.13 to 0.15 s before them (GT-8, E-564). In any session that loads other packages, that second number is the one a user sees, and it is larger than upstream's by facts (1.30 to 1.32 s). It has two causes, which need two answers (open issues 19, 218; E-536): a standard library's method that wins at a fact (SparseArrays' `vcat`, loaded by StatsBase, ends 122 of the 145 instances; `CSV._parse` is compiled again, 0.39 to 0.64 s), and plain callees at abstract types (PrettyTables' printing compiled again, 0.92 s; Distributions through `Base.reduce_first(+, ::Any)`).

### 7.2 The shape I expect to win

1. **Everything on a path is in the deep class: one policy.** The second cause above is facts code resting on plain code, Base's and a plain package's. Under `all` every instance a workload makes is deep (E-547), and upstream's session is 8.2 s against 13.8 s with equal digests (E-553). One policy does not touch the first cause: SparseArrays' method wins at a fact, and under any policy the code that holds the fact ends. That one is ownership's (item 2). The product setting is what makes "calls between policies", code of each policy per method, two system images, package images kept apart, GT-3 and GT-8. **Proposal:** the setting users get is `all` with the store on; the compiler stays compiled plainly (GT-3's measured ×1.55 to ×3 is the reason); the product setting stays as the regression control and the first step of the porting path.
   - **It touches Base, so it is flagged before it is built** (`CLAUDE.md`). The guarantee it touches: plain code "keeps all of Julia's behaviour" ([facts §13.1](../reference/facts.md#131-the-product-setting)), values decided by inference among it. **What is not measured on this implementation:** the tails of code that is not fully typed, over a broad suite ([the evidence](../design/evidence.md), G-4, "Not shown"; E-163 is of October's library). That measurement comes first; with it bad, the fallback is GT-8's proposal (b), the boundary flag on the Base methods the census names.
2. **Validity is a statement about owners, not a walk; and an owner is one image with its extensions.** Julia as one owner spread over images that load late is the common root of two residues: the pairs of an older member and an older set that are no pirate's (§4.3), and SparseArrays' `vcat`, a stakeholder's change by the letter that no user would call one. Open issue 19's measurement already says which way to decide ("only late-loaded libraries win … each library its own owner"). Then that method is a pirate's, named at its load and refused under strict mode, and its principled fix is upstream's (a `vcat` that takes no call without a sparse argument stands without traits). With ownership closed (§4.1) and strict mode or `no_pirates`, deep code is valid while its stakeholders' images are the builds it was made with. Then a load validates an image's deep code by build ids, the edges only for the code outside the class, and a membership with a new side walks nothing (§4.5). Today deep code is 68 % of a load's instances and 18 % of its calls by signature (E-480); under one policy the second share rises with the first.
3. **A stored instance rests on declarations where it can.** The store is keyed by the builds of every image in the closure (facts F-27), so any update compiles it again. Fully typed code that calls a declared function without inlining it rests on the declaration and the callee's address, not its body (the design note §4). Keyed so, an update that keeps its declarations keeps its callers' code, as Swift's module interfaces do. This is where declared signatures pay in sessions.
4. **A session generates little code:** a port's API erases by default (the forks' way), kernels are compiled per element type in their own image, and a caller asks for more with `compiled_for`. The rule exists ([traits §7.8](../reference/traits.md#78-erasing-by-default-the-forwarder)); one trait in the ports uses it (§6.1). The porting guide should say it first.
5. **Checks and builds cost their own code:** §5.3 and §5.4.

- **Expected, on today's numbers:** the forks' session at its load's floor (Julia's start 0.54 s and upstream's imports 0.65 to 0.9 s) plus 0.6 to 0.9 s of steps; the work after unrelated loads back at the first work's 0.13 to 0.2 s only with both causes answered (one policy for the 0.92 s, the owner's rule and SparseArrays' fix for the 0.39 to 0.64 s); a fully typed package's precompile within a small factor of its plain precompile. Pandas' 0.7 s stays out of reach by Julia's start and imports alone ([design §4](../design.md#4-what-is-not-claimed)).
- **What I would not expect to win:** more tiers of declarations as the way to cut the check's time (each cuts its own share, E-582, E-584); more parts of the activation's cut (each needs a review, and two of four were unsound as built).

## 8. The proposals, ranked

Ranked by what each protects or gains, then by what later work rests on it.

| # | Move | Replaces | Evidence | Expected gain | Risk | Where |
|---|---|---|---|---|---|---|
| 1 | **Ownership over every pair a declaration makes; the load's rule stated on pairs; dispatch's state and its caches' guards by what could join** | the supertrait channel; the rule recorded for (B); the walk's updates of fast paths and interferences; (C) | probes 1 and 4; E-587 (15,164 replays, none ends code); R8 to R11 | G2's strict tier sound; a load with no replay where each pair has a new side (the library 0.2 s toward Dates' 0.04 s; the forks' 1.35 s toward upstream's 0.65 s); about 2,000 lines of `gf.c` shrink to the walk for older pairs | "could join" must bound every later membership; declarations accepted today are refused | §4 |
| 2 | **The bounds check:** one typing pass per method in an environment of stand-ins and assumed memberships; opacity in the transfer functions; narrowing in the pass; no other owner's body read | the package half of the closed check, the boundary pass, the stand-in walk, narrowing by levels, rule 10's judge | probe 3 (×130 to ×390 of inference); E-581, E-582, E-584; T-181, T-183, T-193, T-194, T-199 | GT-39 from ×2.8 and ×8.3 to near 1; soundness by construction; most of 2,699 library lines | a second checker must agree with the build; more true faults at tests by dispatch | §5.3 |
| 3 | **One record of each inferred call, one mode value, verdicts as check instances** | readers 4 to 8, 10 to 12, 15; the join by file and line; the reach tables; about 25 global switches and tables as loose state | §2.1, §2.2; open issues 251, 280; T-180; C-115 | no verdict depends on the optimizer or the session's history; verdicts survive in images and end by Julia's invalidation; GT-12 smaller | a second product of inference to keep stable | §2.4 |
| 4 | **One setting for users:** everything by facts but the compiler, the store on; ports erase at their API; **an owner is one image:** each late-loaded standard library its own owner (open issue 19) | the product setting as a choice; calls between policies; two images; GT-8's two causes | E-547, E-553, E-536, E-564 (1.91 to 2.03 s after loads against 0.13 to 0.15 s); W-176's `whoends` (122 of 145 by SparseArrays' `vcat`) | code lost through plain callees kept (0.92 s of the work after the loads); the standard library's winning method named as a pirate's; one cache; fewer terms | the tails of code that is not fully typed are not measured: measure first; touches Base's guarantee for plain code | §7.2 |
| 5 | **The closed build as infer once, count the members, generate** | the rounds; the per-frame tables of members by use | W-191 (38,677 instances in round 1; past an hour); the design note §3 | the city report's build toward the object step's time; the session's closed check toward one inference | code that is not fully typed still wants inferred splits | §5.4 |
| 6 | Strict mode asks the insertion what it would end | `_winning_fact`, the log's reading | `strict.jl:124-296` | one computation in place of three; a tool without traits | a two-phase insertion under the world's lock | §2.4 |
| 7 | One `check`, one report; the marks no port uses to the extensions | 21 names, 11 errors, `@bounded`, the concrete-parts macros | §6.1 | a surface a page can teach | none to the design; ports' four `bounded` options change | §6.3 |
| 8 | BaseTraits' memberships of Base's types written into the system image | the 1,392 replays left at the library's load | open issue 284; rule 23 | the library's load walks nothing | Base's build knows the library's traits | §4.3 |

**The order to do them in** differs from the rank:
- Move 1's first half (the ownership rule, the rule on pairs) before (B) is built: the next stage would build on a sentence that probe 1 refutes.
- Move 3's record next: moves 2, 5 and 7 read it.
- Move 2 before FT-7: a port's first contact with the check should be with the engine that stays, at a cost a precompile can carry.
- Move 4's measurement (the tails under `all`) can run beside all of it.
- Move 5 after FT-7, on `csvdf` and the city report.

## 9. The verdict

**The design's two rules are sound and small; the implementation has grown two machines beside them that enumerate what the rules could state.** The facts rule with ownership is the part with the best ratio in the project: 1,555 lines of Julia keep a package's code through unrelated loads, and nothing in this review asks to change it. A trait as an abstract type with a contract and late membership is teachable as the ports use it: five names. What has grown is the cost of two choices of mechanism. First, a membership changes subtyping in time, and every structure dispatch derives is patched when one arrives: the walk, its kinds of replay, a cut reviewed twice, and a load that is the design's largest visible cost; the patching is avoidable for dispatch's state (compute it against what could join) and, once ownership holds for every pair a declaration makes, for all code but a pirate's and an extension's. Second, the fully typed check is the closed build's whole-program inference run at sample types, with parametricity restored afterwards by a second reading, levels of narrowing and 89 rows of counterexamples; the rules it enforces are Rust's, and a typing pass in an environment of stand-ins and assumed memberships enforces them directly, at the cost of the code it reads. Both machines share a habit: a question the compiler could answer once is answered by several readers of the code after the fact, seventeen of them for "what does this code call". The stages since 2026-12-09 show the price: each was built, reviewed, found unsound in a new place and repaired at that place (the reviews of FT-S1, FT-S2, FT-S3, FT-T1, GT-42's rule and the load's cut each name a hole that blocks). I would stop adding rows and parts, state the two invariants (dispatch's state does not depend on memberships; a stand-in is never observed), and let the corpus test them. The verified findings (§4.1, §4.2) are not accidents of this stage: they are what a rule stated on the declaration written, and not on the pairs it makes, lets through.

**The top five moves.**
1. **Close ownership over every pair a declaration makes, state the load's rule on pairs, and make dispatch's state a function of the method table and "could join".** Gain: G2's strict tier sound again; loads without replays for every package whose pairs have a new side; the walk left for pirates and extensions.
2. **Replace the package check's engine by a bounds check.** Gain: GT-39 from ×2.8 and ×8.3 toward 1; soundness by construction; five deviation rows gone.
3. **One record per inferred call, one mode value, verdicts as cached code.** Gain: seventeen readers toward a handful; verdicts that survive images and end by Julia's own invalidation.
4. **One setting for users (`all` with the store), measured first on the tails; and an owner is one image, each late-loaded standard library its own.** Gain: of a port's 1.9 to 2.0 s after unrelated loads, the 0.92 s lost through plain callees kept, and the 0.4 to 0.6 s lost to SparseArrays' `vcat` named as a pirate's; one cache and one policy to explain.
5. **The closed build as infer once, count, generate.** Gain: W-191's build from past an hour toward seconds; the rounds and their tables gone.

## 10. The probes

All on julia `next` 383cadce0e with TraitWorld `unified` 4fc42fa, `julia --startup-file=no --project=TraitWorld`, on node csp14c01 (load 95 of 128), each in a fresh process (`tools-local/onnode.sh -c 4`, QoS standby). The absolute times of probe 3 are of a loaded node; its ratios are within one process.

**Probe 1 (§4.1, §4.2), output:**
```
=== mode default, through the new subtrait
before: caller(1) = 0   Int <: OldY: false
  before: CI owner=native worlds 40608:inf facts=true deepG2=true
declared by PB: @implement N Int   (N <: PA.OldY, N is PB's)
  error: none
  warnings: none
after:  caller(1) = set   Int <: OldY: true
  after: CI owner=native worlds 40626:inf facts=true deepG2=true
  after: CI owner=native worlds 40608:40625 facts=true deepG2=true
=== mode default, the direct membership (control)
declared by PB: @implement PA.OldY Int
  error: none
  warnings: @implement Main.PA.OldY Int64 in Main.PB: Main.PB owns neither the trait (owned by Main.PA) nor the type (owned by Julia): a pirate's membership. It is followed; […] | a pirate ended code compiled by facts that only a stakeholder's change or a pirate can end: the membership of `Int64` in `OldY`, declared by Main.PB, […]
after:  caller(1) = set   Int <: OldY: true
=== mode strict, through the new subtrait
declared by PB: @implement N Int   (N <: PA.OldY, N is PB's)
  error: none
  warnings: none
after:  caller(1) = set   Int <: OldY: true
  after: CI owner=native worlds 40626:inf facts=true deepG2=true
  after: CI owner=native worlds 40608:40625 facts=true deepG2=true
=== mode strict, the direct membership (control)
declared by PB: @implement PA.OldY Int
  error: PirateError: strict mode refuses the membership of `Int64` in `OldY`, declared by Main.PB.
  It would change the call `d(::Int64)`, which code compiled by facts relies on (in `Main.PC.caller`). […]
after:  caller(1) = 0   Int <: OldY: false
  after: CI owner=native worlds 40608:inf facts=true deepG2=true
```
The source:
```julia
using TraitWorld, Logging, Test
mode = get(ARGS, 1, "default"); direct = get(ARGS, 2, "") == "direct"
cis(f, tt) = (mi = Base.method_instance(f, tt); out = Any[]; mi === nothing && return out;
              isdefined(mi, :cache) || return out; ci = mi.cache;
              while true; push!(out, ci); isdefined(ci, :next) || break; ci = ci.next; end; out)
show_cis(tag) = for ci in cis(Main.PC.caller, (Int,))
    println("  ", tag, ": CI owner=", ci.owner === nothing ? "native" : "other", " worlds ", Int(ci.min_world), ":",
            ci.max_world == typemax(UInt) ? "inf" : string(Int(ci.max_world)),
            " facts=", (ci.flags & 0x20) != 0, " deepG2=", (ci.flags & 0x10) != 0)
end
@eval Main module PA            # owns the older set OldY and the function d
using TraitWorld
@trait OldY
d(::OldY) = :set
d(::Any) = 0
end
@eval Main module PC            # code compiled by facts, fully typed: d at Int
using TraitWorld
import ..PA
@trait_module
caller(x::Int) = PA.d(x)
end
println("before: caller(1) = ", Base.invokelatest(Main.PC.caller, 1), "   Int <: OldY: ", Base.invokelatest(() -> Int <: Main.PA.OldY))
show_cis("before")
@eval Main module PB            # owns N only: neither OldY (PA's) nor Int (Julia's)
using TraitWorld
import ..PA
@trait N <: PA.OldY
end
mode == "strict" && TraitWorld.strict!(true)
lg = Test.TestLogger(); err = nothing
with_logger(lg) do
    try
        Core.eval(Main.PB, direct ? :(@implement PA.OldY Int) : :(@implement N Int))
    catch e
        while e isa LoadError; e = e.error; end
        global err = e
    end
end
println("  error: ", err === nothing ? "none" : first(sprint(showerror, err), 300))
println("  warnings: ", isempty(lg.logs) ? "none" : join((first(string(l.message), 200) for l in lg.logs), " | "))
println("after:  caller(1) = ", Base.invokelatest(Main.PC.caller, 1), "   Int <: OldY: ", Base.invokelatest(() -> Int <: Main.PA.OldY))
show_cis("after")
```

**Probe 3 (§2.3, §5.3), output:**
```
=== entries: trivial (getindex, setindex!)
  K=10: package check 112.2 ms (11.22 ms/entry), again 96.9 ms; plain inference at a concrete type 0.4 ms (0.043 ms/entry); ratio 262.5; fully typed: true
  K=40: package check 140.7 ms (3.52 ms/entry), again 137.5 ms; plain inference at a concrete type 1.1 ms (0.027 ms/entry); ratio 128.5; fully typed: true
=== entries: typical (iterate, isequal, push!, length)
  K=10: package check 457.5 ms (45.75 ms/entry), again 452.0 ms; plain inference at a concrete type 1.7 ms (0.174 ms/entry); ratio 263.4; fully typed: true
  K=40: package check 1155.8 ms (28.89 ms/entry), again 1133.3 ms; plain inference at a concrete type 2.9 ms (0.074 ms/entry); ratio 391.8; fully typed: true
```
The source (after a warm-up of both kinds, which compiles the check's machinery; `check_fully_typed(M; own = true)` is the package check; "plain inference" is `Base.return_types` of the same methods in a fresh module at `Vector{Float64}`):
```julia
using TraitWorld
triv(i) = "function f$i(v::Vector{T}, i::Int)::T where {T}; x = v[i]; v[i] = x; return x; end"
typi(i) = """function g$i(v::Vector{T}, x::T)::Int where {T}
    n = 0
    for y in v
        isequal(y, x) && (n += 1)
    end
    push!(v, x)
    return n + length(v)
end"""
function mk(name, K, gen, pre)
    src = string("module ", name, "\nusing TraitWorld\n@trait_module\nexport ", join((string(pre, i) for i in 1:K), ", "), "\n",
                 join((gen(i) for i in 1:K), "\n"), "\nend\n")
    return include_string(Main, src)
end
function plain(M, K, pre, tt)
    t = @elapsed for i in 1:K
        f = Base.invokelatest(getglobal, M, Symbol(pre, i))
        Base.invokelatest(Base.return_types, f, tt)
    end
    return t
end
check(M) = (t = @elapsed (r = Base.invokelatest(TraitWorld.check_fully_typed, M; own = true)); (t, r))
for (nm, gen, pre) in ((:W0a, triv, "f"), (:W0b, typi, "g"))
    M = mk(nm, 4, gen, pre); check(M); plain(M, 4, pre, (Vector{Int}, Int))
end
for (label, gen, pre, tt) in (("trivial", triv, "f", (Vector{Float64}, Int)), ("typical", typi, "g", (Vector{Float64}, Float64)))
    for K in (10, 40)
        M = mk(Symbol("M", pre, K), K, gen, pre)
        tc, r = check(M); tc2, _ = check(M)
        P = mk(Symbol("P", pre, K), K, gen, pre)
        tp = plain(P, K, pre, tt)
        println(label, " K=", K, ": ", tc, " ", tc2, " ", tp, " ", TraitWorld.isfullytyped(r))
    end
end
```
What it does not model: entries of a port's size, whose callees in Base are larger (E-584's 0.10 and 0.35 s an entry); a first run's compilation.

**Probe 4 (§4.2, §4.3), output:**
```
cache entry at Tuple{typeof(g), RX} before: Tuple{typeof(g), RX} worlds 40596:inf
Julia's invalidation log at the membership: 2 entries, 1 instances
    instance Tuple{typeof(g), RX}
    tags: invalidate_mt_cache
the membership of the new type M in the older set RX: replays +186, instances counted as replaced +30, cache entries lowered +1, fast paths cleared +0, set entries replaced +10
g(M()) = :abs   (a closed type is more specific than an open set: :abs)
which(g, (M,)) = Tuple{typeof(g), AbsOld}
```
The source (the counters are `jl_membership_stat` 1, 4, 5, 6 and 15):
```julia
using TraitWorld
stat(w) = Int(ccall(:jl_membership_stat, Csize_t, (Cint,), w))
abstract type AbsOld end
@trait RX
struct S0 end
@implement RX S0
g(@nospecialize(x::RX)) = :set          # compiled once at the set: its cache entry is at Tuple{typeof(g), RX}
g(@nospecialize(x::AbsOld)) = :abs      # an older method at an older closed abstract type
for i in 1:3; Base.invokelatest(g, Base.inferencebarrier(S0())); end
entry = ccall(:jl_mt_find_cache_entry, Any, (Any, Any, UInt), Core.methodtable.cache, Tuple{typeof(g), RX}, Base.get_world_counter())
@eval struct M <: AbsOld end            # a new type: no code and no cache entry names it
before = [stat(k) for k in (1, 4, 5, 6, 15)]
log = ccall(:jl_debug_method_invalidation, Any, (Cint,), 1)
@eval @implement RX M
ccall(:jl_debug_method_invalidation, Any, (Cint,), 0)
after = [stat(k) for k in (1, 4, 5, 6, 15)]
println(entry.sig, " ", after .- before, " ", log)
println(Base.invokelatest(g, Base.inferencebarrier(Base.invokelatest(M))))
```
What it does not show: the rule of open issue 284 is not built, so the stale answer it would give is reasoned from the entry that exists and from R11 (the Opus review of the load cut, §5.4). A declaration in a session is not an image's activation; the entry and the lowering are the same objects in both.
