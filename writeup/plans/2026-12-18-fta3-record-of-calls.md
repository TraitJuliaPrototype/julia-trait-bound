# Move 3: one record of each inferred call, one mode value, verdicts as check instances (FT-A3's design)

**Status:** proposal, revised after the review (2026-12-18). Not normative: the references are, as each step lands. Stage FT-A3 of [the architecture moves](2026-12-13-architecture-moves.md) (W-192, move 3). Nothing is built.

**Asked by the user (2026-12-13):** "Go ahead with all of these as you and the reviewer suggested.", after [the Fable review of the architecture](../reviews/2026-12-13-architecture-fable.md) (§2.4, the record; §8, the order); and "Also adopt your suggestion for how to structure the work." (a reviewed design and a probe before a big build).

**The review:** [the Opus review of this design](../reviews/2026-12-18-fta3-design.md), "build after changes". This revision takes the main session's decisions on it (B1 to B11, F1 to F5). **The probes:** E-596 and E-597 ([the registry](../record/experiments.md#9-g-8-simplicity)), `experiments/implementation/fta3/` (README); the review's own, `experiments/implementation/fta3-review/`.

## 1. What move 3 is

- **One product of inference, the record,** that every check reads instead of reading the code again; the readers moved onto it one by one in shadow; one immutable mode value; a package check's verdict kept as a check instance.
- **Not the bounds check** (move 2): the stand-in walk, narrowing by levels and rule 10's judge (readers 6, 7, 8 of the Fable review's §2.1) stay until move 2 replaces them.
- **What it changes in the references** (Appendix A, for the main session at the merge): the checks read the code as written, at inference, not the optimized code; the optimizer's rules on a call as written are stated where the fault is (§2.2); a call read at its constant's frame is inlined in a check, a build and fully typed session code (§2.3).

## 2. The record

### 2.1 The schema

One row per call the code as written makes. A statement can make more than one (a splat's call, a keyword call's body, `invoke`'s method, a closed build's `invokelatest`); its rows share its index.

| Column | What | Kept for |
|---|---|---|
| `pc` | the statement's index in the method's lowered code (a generated function's code is per instance: its record keeps the line per row) | every row |
| `kind` | what settled the call (below) | every row |
| `flags` | on a returning path; only raises; result from a declaration; left to the program's members (a package's check); an owner-only callee; marked to be inlined (§2.3); a call into its own recursion cycle (rule 11); an asserted or a disjoint result (an operation's split in a closed build, open issue 287); written while a target had no code (a check decides it again, §2.3) | every row |
| `below` | what lies below in the code the call invokes: a run-time site, a call left to dispatch (the target's `nortsite`, `nodyncall`) | every row |
| `targets` | the callee code the build compiles through the call: a range of the code's own edges (a split, a split splat and an `invoke` with a constant have several) | every row |
| `callee`, `argtypes` | as inference met them at the call (after the conditions' narrowing; a constant where inference has one) | rows not settled; rows at an open value in a package's check; rows that only raise; calls of a callee that is no constant |
| `origin` | per argument, its reaching definition in the code as written: the method's argument, the row that made the value, a field read with its declaring type, an element of a container type, a global, or a variable joined from paths of different types | rows not settled |

**The kinds.** Settled: *a fact* (matches the build can invoke, §2.2), *a split* (inference's union split, every part settled), *an operation*, *a declared function* (the stop at a declaration is one), *a `Callable`'s call*, *a builtin*, *a constant* (inference evaluated the call to a constant the inliner puts in its place: `is_inlineable_constant`, effect-free, no exception). Not settled: *a run-time site* (no fact signature, code compiled by facts), *left to dispatch*, *no method* (no method applies at the types the statement knows).

- **The origin** is computed where the record is written, from the code as written: within the statement's block the last assignment of a variable before it, across blocks every assignment. A value from `iterate` is followed through its tuple to its container, which is the place a build counts (§2.2, rule 9).
- **The writer** is inference, at three points it already has: each known call (`abstract_call_known`, where the hooks are asked), each call of a callee that is no constant (`abstract_call_unknown`; B4), and the call's result (the continuation that sets `stmt_info`). The last evaluation of a statement wins: the converged one, which the optimizer reads. E-597 runs the writer with B4's change (julia `fta3` 15e592fb49): row Z1's session part, which failed on E-596's writer, passes, and the walk's site kind "callee" is compared (§8).

### 2.2 The optimizer's rules on a call as written

The build resolves or leaves a call by rules the optimizer applies to the call itself. The record states each; the shadow run confirms the list instead of discovering it. Each with its place in the code (julia `next` fbf12a7546):

1. **A splat** is settled only where every splatted argument has a length inference knows: a tuple type without a vararg, a constant tuple, or a completed iteration (`inline_apply!`). Else it is left to dispatch.
2. **Special forms** are builtins: `!==` and `>:` at two arguments, `TypeVar` at two to four arguments with a `Symbol` first, `UnionAll` at a `TypeVar` first, a folded `return_type` (`late_inline_special_case!`).
3. **A constant** is the constant where the inliner puts it in the call's place (rule above), and the call reaches nothing.
4. **A lookup's cases** (`compute_inlining_cases`): every match with known static parameters whose signature lies within its method's is a case the inliner tests, where the code can run it without dispatch: the callee's constant in the call's place, or an instance it invokes (`compileable_specialization`), which in a session is the match's compileable signature (`get_compileable_sig`: none at an abstract type or a set, but at a `@nospecialize` argument) and in a closed build the call's own types. A match the session inlines needs neither, but only the optimizer decides that, so the record counts such a match at an abstract signature left to dispatch (the safe direction). One covering match with unknown static parameters is the fallback the inliner revisits. Any other match leaves the rest of the call to dispatch, and only the cases at dispatch tuples stay; a covering lookup with one such match is the dynamic call. Where the cases are tested by `isa` (a lookup that does not cover the call, or more than one case), a case's signature is a type of the call's length without a vararg tail and its method takes the call's arguments (`analyze_method!`, `handle_cases!`).
5. **A lookup that does not cover the call** is settled for its cases where every match, of every split of a union, is a case (rule 4): the inliner tests the cases and puts Julia's `MethodError` in the rest (`Core.throw_methoderror`; `ir_inline_unionsplit!`, `!fully_covered`), and the edge inference keeps at the signature the lookup does not cover ends the code when a method that meets it is defined (`_add_edges_impl`); a split no method takes is part of the rest (Base's `memoryref` at a union of a `MemoryRef` and a `Vector`). Where a match is no case, the rest is left to dispatch; a lookup at a vararg signature (a splat of unknown length) is never split. One predicate states rules 4 and 5 for the record and for inference's half of `nodyncall` (`lookup_cases_settle(info, interp)`, beside `compute_inlining_cases`); inference's half reads it at a lookup that does not cover, and at a covering one leaves the bit to the optimizer's half, which clears it where the call stays dynamic. (Closed [open issue 294](../../attic/writeup/record/issues-closed.md); E-604, E-605, the review's E-607.)
6. **A lookup flagged ambiguous** is left to dispatch: the inliner has no case for it, and the code's `nodyncall` is cleared (open issue 282: at a value known by a set the member's own method may take it when it runs); at a dispatch tuple it is also rule 15's "no method" (compiler §2.7). Checked (E-609, gate n115): at a value known by a set, the record's row is left to dispatch, flagged ambiguous, the bit cleared, the session's code keeps the call, and a member the ambiguity does not meet takes it when it runs; at the member it meets, "no method" in the record and in Julia. Rows U1 and U9's cleared bits, which E-597 left unexplained, are no ambiguous lookup on the build that has open issue 294's rule: an operation's or a declared function's call whose dynamic call past its cases the bit counts and compiler §2.7 does not (2), and a fault reached only on a path that raises (3); both [open issue 288](../open-issues.md#5-implementation-and-measurements)'s classes. B5 is done.
7. **A match whose static parameters are unknown** is revisited where it is the one covering match (rule 4) and compiled only where the inliner can (`compileable_specialization`); else the call is left to dispatch. What a closed build compiles there is open issue 286's (211 of `ODECore`'s faults the record names alone lie past such rows).
8. **A call left to dispatch reaches only what the build compiles through it:** in a session, the cases of rule 4; in a check and a build, the closed build's own resolution (compiler §7.6: a call compiled at its own argument types, splits at sets and at abstract types), which compiles more. The second is not yet stated as the record's: [open issue 286](../open-issues.md#5-implementation-and-measurements) (§2.4).
9. **A set by use** (a program's build branches a call at a value read from a closed place over the types counted there, compiler §7.6) is the program's, made after inference: the row says *left to dispatch*, and in the program's mode the query settles it where the row's origin is a closed place whose counted types each have a method. Reasoned, not measured: no probe ran this query (review F5).
10. **A `@nospecializeinfer` method in a closed build** is invoked at its widened signature where that code leaves nothing to dispatch, else at the call's types (`closed_nospecializeinfer_call`): the row's target is the instance inference chose, whose edge the call holds.
11. **A recursion cycle's members share their faults** (compiler §2.7), in every cycle: a plain cycle shares `nodyncall` after its passes, as one with a method in the mode does ([open issue 296](../../attic/writeup/record/issues-closed.md), its proposal (a)). The record states the same: a call into a member of its frame's own cycle is flagged, takes no bits from code not finished, is read at its instance (§2.3), and has below it the answer the cycle shares, written where the cycle is finished (each member's own answer, its record's or its code's bits, joined; `record_share_cycle!`). Built (julia `fc1`; E-608, gate n114). B6's bits attributed (E-608): of the corpus' session code instances of Base's `==(::T, ::WeakRef)` and `hash` at a `WeakRef`, 85 of 106 have the bit cleared; the 73 with a record each name the call (`isequal` at `(T, Any)`, rule 4, a call into the member's own cycle), the 12 of the system image keep a dynamic call in their own code (`isequal`, `hash` at `Any`). The cost: 89 of the session's 90,593 code instances lose the bit, each a member of a cycle whose other member's code dispatches (as `isequal(::K, ::Any)` with `==(::K, ::WeakRef)`), or a caller of one; fully typed mode's checks 11 before and after. What the share does not yet do: [open issues 298 and 300](../open-issues.md#5-implementation-and-measurements) (a member without a record joins by the merged bits; a check's second reading leaves the share as written).
12. **A call the record marks to be inlined** (§2.3) and the optimizer cannot inline is a line of the shadow log in I1's direction.

### 2.3 Constant frames (B2)

- **The rule:** a call into which inference propagated constants is read at its constant's frame where that frame is settled below and the instance is not; exactly those calls are marked to be inlined, and a check, a build and fully typed code in a session inline every marked call. A callee that cannot be inlined (declared `@noinline`, a generated function, static parameters unknown, a member of a recursion cycle) is read at its instance.
- **Where neither is settled,** the record reads both: the build may inline the frame or invoke the instance, and their faults lie in different places. E-597 found the case on `ODECore` (run q10): `setproperty!` at a constant name, whose instance leaves `convert` at the union of the struct's field types to dispatch and whose constant's frame calls a `convert` whose code leaves a call to dispatch (`some.jl:35`); the build inlined the frame, and the verifier named the fault in `convert`, which the record, reading the instance, did not (2 faults in I1's direction). *(mine; the review's wording read the instance there.)* With both read (run q11): none in I1's direction on `ODECore`.
- **Why:** a call not inlined runs the instance's code, every branch of it; a call inlined runs the constant's frame. The record compares two answers inference already has and decides the reading where it changes a verdict, and the build follows the record. "Settled below" is the record's own rows down the reach, and for a callee compiled without a record its code's bits.
- **Checked** (E-597): CP1 (a user's `@inline` helper at a constant flag) and CP2 (Base's `@inline ntuple(f, n)` at a constant `n`), which the earlier rule for functions that force constant propagation did not cover, agree in the package's and the program's check; so do CP3 and CP4 and the cases that rule was made for (Base's `getproperty`, `setproperty!` at a name). 10 calls read at their constant's frame in the four rows' checks (run q11). The corpus, `TableCore` and `ODECore`: §8.
- **Not yet measured:** how many calls a build marks, and whether the optimizer inlines every one (the shadow log, rule 12).

### 2.4 B3: `ODECore`'s faults the record names alone

- **The case** (review B3): `ODEFunction(::Any)` calls `_mass_matrix(f)` at `Any` (`frontend.jl:25`); two methods cover it, `_mass_matrix(::HasMassMatrix)` and `_mass_matrix(x)` (`core.jl:374-375`), both at signatures that are no dispatch tuple. The record took the lookup as settled and read both instances at `Any`, then Base's code at abstract types below them: 654 of the 682 statements of the first check's 202 faults the record alone named.
- **The review's first candidate** (a covering lookup with two matches at signatures that are no dispatch tuple is left to dispatch, as an older Julia's inliner did) **does not hold in this Julia** (E-597 run q2): its inliner splits such a lookup (`compute_inlining_cases` tests `validate_sparams` and `spec_types <: sig`, not dispatch tuples), and the closed build compiles both instances: read so, the record missed 402 of the verifier's faults. The first reading of B3 is refuted.
- **What E-597 found instead** (run q6, the design's rules, `ODECore`'s first check): the build compiles or inlines 1,465 instances, the record reaches 4,005. Of the 655 faults the record names alone, 634 lie in frames the build has not, each past a row the record itself classes as not settled: a splat of an argument of unknown length (374), a lookup with unknown static parameters (211), another lookup left to dispatch (49). With B2's completion (run q11) the same: 643 of 673 past such rows. So the record follows the targets inference noted at a call it leaves to dispatch, and the build compiles nothing past such a call but what its own rules resolve.
- **Rule 8 in the terms of Julia's inliner** (a call left to dispatch reaches only the cases at dispatch tuples with known static parameters; run q7) cuts the faults named alone from 1,332 to 372, and loses 134 of the verifier's: the closed build resolves some of those calls by its own rules (compiler §7.6: each call compiled at its own argument types; splits at sets and abstract types), `diagind(::IndexStyle, …)` reaching `diagind(::IndexCartesian, ::Integer, ::Integer, ::Int64)` among them.
- **Not named in this revision:** the closed build's own resolution of a call as the record's targets in a check's mode. [Open issue 286](../open-issues.md#5-implementation-and-measurements): it blocks reader 4's switch on `ODECore`, not step (a).

### 2.5 Where it is kept

- **In the code instance's `analysis_results`,** Julia's place for a second product of inference (the escape analysis' `ArgEscapeCache` rides there). Its owner, lifetime and invalidation are the code's; every target is one of the code's edges, so the record states nothing the edges do not. `staticdata.c` writes the field as any field: an image keeps it where it keeps the code (read, not tested; a test before step (d): an image of a small package, a record on an instance whose trees are discarded, loaded and read).
- **When:** a check (program or package) writes it for every frame it infers; the session for code compiled by facts in a fully typed mode; elsewhere on demand, along chains whose `below` says a fault lies there. **An on-demand record is checked** against the code instance it is for (result type and effects equal) and refused as a source where they differ: inference of an instance depends on where it is inferred (inside a cycle, limited, the stop's reading of the cache; review B10).
- **One record per code instance,** so per policy: the design does not depend on whether a method keeps two policies or one (open issue 285, E-595).

## 3. The readers as queries

| # | Reader (the Fable review's §2.1) | On the record | Step |
|---|---|---|---|
| 1 | the facts inference | the writer; `nodyncall`'s optimizer half (`note_dynamic_calls!`, `optimize.jl:1068`) becomes the rows' kinds, decided before the optimizer | (c), after B5 and B6 |
| 2, 3 | the closed check of a program, of a package | the writer for its own frames; their verdict is query 4 | (a) |
| 4 | the build's verifier, in a check | every row of every reached record not settled, **not pruned by `below`** (below); "no method" by its frame's method (rule 15); a row that only raises is the build's warning; lifting along the rows that only raise; an asserted or a disjoint result by its row's flag (open issue 287) | (c); its switch on `ODECore` after B3 (§2.4) |
| 5 | the boundary pass | the rules 13, 14, 16 applied to the rows at an open value in the module's own frames | (a) in shadow; replaced in move 2 |
| 10, 11 | the box check, the classification | **stay on today's reading** until open issue 251 is decided: on the record the box check keeps traits §7.3's letter and loses faults an inlining makes, which 251 calls unsound (review B7) | after 251 |
| 12 | the session walk for root causes | from the entry's record, the rows whose `below` says a fault lies below, down to the first row not settled; its origin is the root cause | (b) |
| 15 | the second net | queries 4 and 5 on the check at the module's own types; with verdicts as check instances, a residual is an edge of the verdict | (d) |
| 6, 7, 8 | the stand-in walk, narrowing, rule 10's judge | not moved: move 2's | move 2 |
| 13, 14, 16, 17 | strict mode (twice), the surface's scan, the trimmed build | not readers of the record: they read edges and the invalidation log, names and syntax, or are the build itself (the record's referee) | — |

**`below` and pruning (B1), mine.** `below` carries a run-time site and a call left to dispatch, the two classes the facts inference carries in effects. A query prunes by `below` only for the classes it carries: readers 1 and 12 ask only those, and follow only failing chains. Reader 4 asks every class, "no method" included, and **reads every record of the check's reach**. Reason: "no method" is not a property of a code instance's effects (compiler §2.7 counts it in neither bit; rule 15 decides its severity by who answers, with lifting through callers), so a third bit would be a change to every code instance's effects for one query; and a check infers every frame it reaches, so every frame has a record to read. The pruned reach lost 41 of the corpus' 74 verifier faults and 78 of `ODECore`'s 541 (review B1); the unpruned reach loses none (§8).

## 4. The order of the steps

- **(e) the mode value** (§5) first, or with (a): the writer's condition reads it.
- **(a) the record beside the readers,** in shadow: B1, B2 and B4 are in this design.
- **(b)** `fully_typed`'s root causes from the record; reader 12 and the join by file and line removed. T-202 is fixed by it (its case `RT12b` a gate row, an expected failure flipped at (b)).
- **(c) the verifier in a check, and `nodyncall`, on the record.** Preconditions, in this order:
  - before the switch of reader 4: B3's rule confirmed on `ODECore` (§2.4); one trimmed build compared with the record of its program's check; gate `n74_programs_fully_typed`; then the four trimmed builds;
  - before reader 1: B5 (rule 6) measured on rows U1, U9, and B6 (rule 11) attributed; a sample of session code compiled by facts that includes the optimizer half. **Done** (stage fc1, E-608 to E-612): rule 6 checked, rule 11 built in the bits and the record, B6 attributed; the sample: every session frame recorded (`JULIA_RECORD_SESSION`, a measurement).
- **(d) verdicts as check instances** after move 2's probe has chosen the stand-in's form (§6).
- Readers 10 and 11: after open issue 251.
- **After (e) and (a) were built,** from [the Opus review of the build](../reviews/2026-12-19-fta3a.md):
  - before (b) or (c), **S3:** "settled below" decided per strongly connected component of records, a target with no code read as not known, the memo kept out of images; the reason: the memo depends on the order of the questions and an image keeps it as the writing process left it, while the marking will decide what a build inlines (I6);
  - before (b) and (c), **S4** (C-188): in a session a constant's frame without a record read by its effect bits; the reason: Base's frames have no record there, so fully typed code calling `ntuple(f, 3)` would get a fault its code does not have;
  - before (c), **S2:** the mode's unread fields `members_final` and `declarations` wired into `closed_program` and `reads_declarations`, or removed; the reason: the table of §5 should be the code; **done** (stage fc1: wired; §5's table corrected for `return_type`'s answers);
  - before (c), the record's form (open issue 290): the compact form, or K3 decided again on the built form; the reason: the built record is 4.7 to 6.8 times the code it summarizes;
  - before (c) for reader 4, open issue 287 (asserted and disjoint results named by the rows); **done** (stage fc1, E-610: reader 4 has no line in I1's direction on the comparison set);
  - a follow-up, **S1:** the register of the check or build in progress replaced by the joins' bound as a layer of the interpreter's lattice and `specialize_method` asked with the interpreter; the reason: for its readers the register is the old switch under another name (§5's "each predicate a field's read" holds only where an interpreter is at hand).
- **After S3, S4 and (b) were built,** from [the Opus review of (b)](../reviews/2026-12-19-fta3b.md), before (c):
  - open issue 294's rule, the record and the bits together, a small stage of its own first (built on julia `f294`, rule 5 above; E-604, E-605; the issue in [the ledger](../../attic/writeup/record/issues-closed.md)); the reason (F2): rule 5 counts as left to dispatch a call the code compiles as its cases and `MethodError`, and (c) moves `nodyncall`'s optimizer half onto the record;
  - **F4:** a test of the marking under two orders of the check's entries; the reason: E-599 and gate n109 ask the questions of a finished inference's records, while the marking is written during the check, where a target with no code depends on what was inferred first, and at (c) the marking decides what a build inlines (I6); **done** (stage fc1, E-611, gate n113): the marking did depend on the order (`Dict`'s check: `_checkaxs`'s call of `string(…)` read at both or at its instance, by which entry the check's queue inferred first); a row written while a target had no code is now decided again where the check's inference is finished; what remains is inference's own: whether it propagates constants into a call ([open issue 297](../open-issues.md#5-implementation-and-measurements));
  - **F5:** rule 12's shadow line for fully typed session code, a marked call the session's code does not inline, before reader 1 moves; the reason: nothing makes a session inline a marked call, and where it does not, the record and the bits read the frame while the code invokes the instance;
  - **F6:** the on-demand record made at the policy at which the session reaches the callee (`mi_policy_facts_at`), or traits §14 stating that `fully_typed` reads callees as fully typed mode would compile them, by facts; the reason: the query reads a plain callee by a record made by facts, which B10's check never applies to;
  - **S2:** where the instance has no code at writing and the frame is not settled, the row read at both, not at the instance alone; the reason: the build may inline the frame, and at (c) the marking decides.

## 5. The mode value

**What it replaces** (julia `next` fbf12a7546): the interpreter's mode fields `plainrt`, `closed`, `overlay_table` (`types.jl:380-405`); `ClosedCheck`'s configuration (`overlay`, `package`, `hook`, `assumed`, `modular`, `root`, `program`, whether `unopt` is kept); and the closed build's switches in `abstractinterpretation.jl`: `CLOSED_OUTPUT`, `CLOSED_JOINS`, `CLOSED_REPORT`, `CLOSED_NO_MEMBER`, with `TRIM_PROGRAM` (`typeinfer.jl:2602`) and the reads of `JLOptions().trim` in `closed_build()` and `closed_process()`. Of the 27 `CLOSED_*` constants, the other 23 are state: `CLOSED_NO_MEMBER_MET`, `CLOSED_NOTING`, `CLOSED_USED_PAIRS` and twenty tables of the members by use.

| Field | Session | `return_type`'s answers | Package's check | Program (a check, a build) |
|---|---|---|---|---|
| `policy`: how a frame's policy is chosen | the method's (compiler §2.3) | plain | plain | plain |
| `members_final` | no | no | no | yes |
| `methods_final` | none | none | the checked module's own | all |
| `joins` | Julia's | Julia's | the build's | the build's |
| `declarations` read | frames in a fully typed mode | frames in a fully typed mode | every frame, and the stop | none (Base's declarations at a closed type with a contract are read by their own rule, compiler §7.6) |
| `root`, `hook`, `assumed` | — | — | the checked module; the boundary pass; the members assumed at places | — |
| `program` | — | — | — | the program's own modules (rule 15) |
| `overlay` | — | — | the build's replacements of Base | the same |
| `record` | in a fully typed mode | no | yes | yes |
| `owner` | Julia's | `:plain_rt` | the check's | the check's, or the build's |

- **The state is not the mode** (mine, a departure from the Fable review): the interpreter's own policy (`facts`) and `crossings` are inference's state; what a check accumulates is its owner's (`ClosedCheck`: `opinsts`, `results`, `counts`, `codes`, `settled`, the kept code, and the twenty tables); **a build under `--trim` gets a state object of its own,** `ClosedBuild`, made by its driver, which takes the same tables. Move 5 replaces the tables by its pass's local state.
- **Four values of one type:** `SESSION`, `RETURN_TYPE`, `package_mode(…)`, `program_mode(…)`; each `closed_*()` predicate becomes a field's read. As built (stage fc1): `closed_program` reads `members_final`, `reads_declarations` reads `declarations` (`:every`; `:fully_typed` with the frame's method in the mode; `:none`); an interpreter of another kind has no mode and reads the process's option.
- **Two policies or one:** the value says who chooses a frame's policy; the runtime answers per method. One policy per method (E-595) changes the runtime's answer, not the value.

## 6. Verdicts as check instances

**The member check's form** (W-190; compiler §6.7): a code instance nothing runs, under an owner of its own, with edges, kept by an image, ended by Julia's invalidation.

- **A package check's verdict for one entry:** a `CodeInstance` under the owner `:package_check`, on an anchor's instance for the entry's generalized check signature (as the member check's `_anchor_mi`): no instance at a stand-in enters the entry's method table. Its result: the entry's result, generalized; its faults and residuals in its `analysis_results`.
- **Its edges,** flattened over every frame the check reached (its frames are dropped at its end): each dispatch edge with no stand-in as it is; each edge that holds a stand-in as a method-table edge at its generalized signature (`Tuple{typeof(f), V} where V` is met by every later method of `f`, as the reach tables are). **And an edge to each callee's verdict wherever the stop narrows by it** (B8): a narrowed result rests on the callee's verdict.
- **The counts:** `TableCore`'s first check (21 entries), flattened over its 912 frames: 917 instances, 29 method-table signatures, 216 holding a stand-in (review F1; E-596's figure was the 91 compiled code instances' edges only). Before step (d): the edges per verdict, and the validations per load of the package's image, against the load's time (a weak axis, the Fable review §7.1).
- **The runtime change:** the runtime knows one check owner. `is_check_instance` (`gf.c`), the list of ended check instances and the list an image keeps (`jl_member_check_cis_here`) recognise `:member_check` alone; they must recognise `:package_check` too. A change to Julia for `writeup/design/julia-changes.md`.
- **What it replaces:** the reach tables `_ENTRY_REACH`, `_REACHED_KEYS`, `_PROPERTY_KEYS` (`package.jl:1088-1092`) and `_RULE10_REACH` (`declared.jl:633`).
- **Open issue 280** is closed by the stop narrowing by the callee's verdict, never by Julia's session cache. Until step (d), its own proposal (one cache per package check) closes it with no verdict instances.
- **Step (d) waits for move 2's probe:** "the stand-ins generalized to their bounds" is defined for a concrete stand-in, and another mapping under a fresh trait with one unknown member.

## 7. The invariants

- **I1, agreement with the build, one direction:** every fault the verifier in a check or a trimmed build lists, of any class (unresolved, "no method", an asserted result, a saturated site), is one the record names: nothing the record calls resolved fails to build. A disagreement of the other direction (the record names a fault the build does not have) is §8's trade-off, each named.
- **I2, the gate's direction,** move 2's: nothing that passes fails to build in FT-8's programs. The shadow run compares with today's check; it shows the record is no worse than it, not that a package today's check passes wrongly builds.
- **I3, one writer:** only the inference that makes the code writes its record; an on-demand record is checked against its code instance (§2.5).
- **I4, the record rests on the code's edges:** every target is an edge of its code. Not the converse: the code's edges are not all a row's (§9).
- **I5, no verdict reads the optimizer,** but through the rules of §2.2, which the record states.
- **I6, a verdict is a function of the instance, the mode and the world,** not of the session's history (open issue 280).

## 8. What the probes measured, and the trade-off

E-596 (julia `fta3` c110601b7d), the review's runs on the same build, E-597 (julia `fta3` 15e592fb49, the revision's rules). Counts, one thread.

| Reader | Cases | Result | Source |
|---|---|---|---|
| 4, unpruned | every corpus row (package checks, programs) | 37 of 37 and 39 of 39 (row Z1's program now runs), none either way | E-597 q11; review `a1`: 37 of 37 and 37 of 37 |
| 4, unpruned | `TableCore` | 3 of 3, none either way (148 calls read at their constant's frame) | E-597 q11; review `r1`: 3, 10, 3 |
| 4, unpruned | `ODECore` (43 checks) | verifier 541, record 1,873, both 541, **none the verifier names alone**, 1,332 the record names alone (§2.4; open issue 286); with the review's reading of B2 (the instance where neither frame is settled) 2 the verifier alone (`some.jl:35`, run q6) | E-597 q11, q6; review `o1`: 541, 2,050, 541, none alone |
| 4, keyed by callee as well | the same | the corpus 39 of 39 and 40 of 40; `TableCore` 3 of 3; `ODECore` both 732, the verifier alone 16 (two lines where both name a fault and the callee is named apart: a splat's function), the record alone 2,122 | E-597 q11 |
| 4 | CP1 to CP4 | every key alike in the package's and the program's check (10 calls read at their constant's frame) | E-597 q11 |
| 4 | `RT12b` (a set by use) | the record names 1 the verifier does not; rule 9's query not run | E-596, E-597 |
| 5 | every corpus row; `TableCore`; `ODECore` | 49 of 49; 25 of 25; 2,131 of 2,131 without module prefixes | review `a1`, `r1`, `o1` |
| 12 | `RT12`; the corpus; CP rows | 4 of 4 sites and root causes; 9 of 9 where both name a site (root causes 7 of 9), 3 more by the record (row F6A: the walk at its bound); CP rows 5 of 5 | E-596, review `a1`, E-597 |
| 1, E-596's comparison (a call's effects) | E-596's 47 instances; the corpus' session code | 47 of 47, of which **2 with a bit cleared** (each by its own row; none by the optimizer half); 123 of 6,431 cleared bits no row explains (117 Base `==(::T, ::WeakRef)`, 6 in rows U1, U9) | review F2, `a1` |
| 1, the design's `below` | about 5,700 instances; the corpus' 6,417 | 90 differ under the default rule, 48 under the rule for functions that force constant propagation; under §2.3's rule 255 of 6,417: 234 Base `isequal`/`==` at `WeakRef` and 12 `hash` (rule 11), 6 in rows U1 and U9 (rule 6 as stated does not explain them: B5 open), 3 Base printing | review `r5`, `r5cf`; E-597 q6 |
| 10 | 251's 16 cases | 14 of 16; `p3_inlined`, `p4_inlined` lose faults an inlining made (traits §7.3's letter; unsound by 251's own measure, B7) | E-596 |
| size | `TableCore`; the corpus; `ODECore` | **26 %** of the compressed typed code (99,492 against 375,998 bytes; under the rule for functions that force constant propagation 105,452 against 406,085); 30 %; 34 % | E-597 q11; review F4 |

- **The size is a packing model** (12 bytes a call, 8 a type, no line): with 4 bytes a row for the line, about 36 % (review F4).
- **E-596's first run had two disagreements in I1's direction,** not one: row Y4's program (a splat of a `Vector{String}`, before rule 1) and row Z5's package check (a "no method" below a union split of a splat, which the probe's reach did not follow: a defect of the probe's targets, not of the rule).
- **The trade-off of reading the code as written:** on the cases run, no verdict changes in a check (reader 4) with §2.2 and §2.3; the box check would lose two faults an inlining made, which is why it stays (§3).

## 9. Shadow mode, and the switch

- **The log** has one line per disagreement, keyed by the frame, the statement's `pc` and the callee: two calls at one line and class are two keys (review §8). The reader, the entry, the reader's answer, the record's, and a class: inlining, a constant's frame, a nested call, an evaluation later widened, a lookup's cases, a set by use, a recursion cycle, other.
- **It counts every class of fault the record does not name** in I1's direction (the verifier's or the build's, of any class: unresolved, "no method", an asserted result, a saturated site), and every fault the record names that they do not, apart.
- **The comparison set:** the must-refuse corpus, its programs, `TableCore`, `ODECore`, the gates `n9`, `n74`, `n83` to `n85`, `n95`, `n101`, a trimmed build for reader 4's switch.
- **The switch, per reader:** no line in I1's direction, and every other line of a class §2.2 or §2.3 names. Removing a reader is a small stage after its switch.
- **I4's converse is not built:** the code's edges are not derived from the record (a lookup's method-table edge, a constant's frame's edge, `return_type`'s inner call have no row of their own).

## 10. The stop rule

Stated before E-596 ran (committed with its row; unchanged). Move 3 as designed ends if, on the probe's cases: **K1**, the record calls a call settled where the verifier (or a trimmed build) finds it unresolved, and no rule stated on the call as written predicts it; **K2**, on more than one corpus row a reader's answer needs more than a call's columns, a column being anything computed from the code as written where the record is written (the origin is one), and nothing that needs the code after it; **K3**, the compact record of a core's check is larger than half the compressed typed code it summarizes. **None met** (E-596, E-597, the review's runs). On `ODECore`, two faults in I1's direction under the review's wording of B2 (run q6) have a rule on the call that predicts them, B2's completion (§2.3), and none remain with it (run q11).

## 11. What move 2 reads from it

Without choosing the stand-in's form: the four ways a call at an open value is typed, and no fifth, are a query on the rows' kinds and flags (the boundary pass's replay is it in step (a)); the obligations on other owners' code are rows of kind *a fact* whose target is another owner's undeclared function at concrete types, the verdict's edges (§6).

## 12. The store across sessions

The record closes none of compiler C-52's four gaps. It tells a declared call (its result is the declaration's; its effects too, `trusted_effects`) from one whose result is the callee's, but every row of kind *a fact* is a result edge, and declared rows are few: `TableCore`'s check 105 of 5,241 statements (2 %), the probe's session code 0 of 66 (E-596). Inlining's code edges and the layouts codegen reads are the optimizer's, and stable identities are the store's key; relocatable machine code is not built. Whether fully typed session code may type a call at concrete types by its declaration, so that a callee's update that keeps the declaration keeps the caller's stored code: **not now** (the review's reason: it trades run-time speed for fewer instances compiled again, and the evidence for the gain is nil so far; measure first on a fully typed port's session with the record on).

## 13. Choices marked mine, and questions for the reviewer

**Choices (mine):** a row per call; the constant's-frame rule of §2.3 (the review's wording, the main session's decision); `below` not pruning reader 4 (§3); the optimizer's rules stated in the record (§2.2); the mode value as configuration, the tables as the owner's state, a `ClosedBuild` state for `--trim`; `analysis_results` as the home; records in the session only for code in a fully typed mode, else on demand and checked; a verdict on an anchor with flattened, generalized edges and edges to the callee verdicts the stop narrowed by; the origin as the reaching definition.

**Questions left:** whether the optimizer inlines every marked call (the shadow log); B6's cycles (rule 11); whether rule 9's query on origins is sound while the rounds re-infer (the review: sound if it reads the last round's code only and follows `iterate` to its container); the writer's time and records in images, before records are written for all session code.

## Appendix A. The rule text for the references

For the main session to put in at the merge, with a decision row. Each section's status line follows its text. Not edited here.

**Compiler §2.7, the fault** (replaces "and, read from the optimized code, a call that stays a dynamic call on a path that returns, such as a covering match whose specialization is no dispatch tuple, which Julia's optimizer leaves to dispatch"):

> and a call that the record of the code as written (§3.4) leaves to dispatch on a path that returns. The record reads the call as the code compiles it: a splat is settled only where every splatted argument has a known length; `!==` and `>:` at two arguments, `TypeVar` at a `Symbol`, `UnionAll` at a `TypeVar` and a folded `return_type` are builtins; a call evaluated to a constant the code puts in its place is that constant; a lookup is settled where each match has known static parameters, but one covering match, and lies within its method's signature; a lookup that does not cover the call, or is flagged ambiguous, leaves the rest to dispatch; a call into which constants propagated is read at its constant's frame where that frame is settled and its instance is not, and is then inlined (§7.6), and at both where neither is settled. A call left to dispatch reaches only what the code compiles through it.

**Compiler §2.7, "no method"'s owner** (replaces "the method of the statement's innermost inlining scope (a `Symbol` scope gives way to the next outer one with a method)"):

> the method whose code makes the call, as written (a call inlined from a constant's frame is its callee method's).

**Compiler §2.7, the status line:** "Implemented (gate `n9_fully_typed`); reading the record of the code as written: Planned (move 3; the record, its rules for a call as written and for constant frames are not built; what a closed build compiles through a call it leaves to dispatch is open issue 286), but for C-175 and C-176."

**Compiler §3.4, new: "The record of each inferred call"** (§3's record is the code's edges; this is the calls'):

> Inference keeps, with each code instance it makes in a check, and in a session for code in a fully typed mode, a record of each call its code as written makes: the statement, what settled the call (a fact, a split, an operation, a declared function, a `Callable`'s call, a builtin, a constant; or a run-time site, a call left to dispatch, "no method"), whether it returns, only raises, has its result from a declaration, is left to the program's members or is marked to be inlined; what lies below it in the code it invokes (a run-time site, a call left to dispatch); its targets among the code's edges; and, for a call not settled, its callee, argument types and each argument's reaching definition. Written where the call's result is final, before the optimizer; kept in the code instance's `analysis_results`, so with the code's owner, policy, worlds and invalidation, and in an image with the code. A record made again for code made earlier is used only where the code it describes has the same result and effects.
>
> **Status:** Planned (move 3).

**Compiler §6.7, what the check reads:** unchanged until open issue 251 is decided (§3, readers 10 and 11). Its text then, if 251 takes its reading (b):

> **What it reads:** the record of the method's instance at the box: each call that takes a value at the box and finds no method, or only throws, and each call that passes a value at the box into a callee whose record has such a call, read at the callee's constant's frame where constants propagated.
>
> **Status:** Implemented on the optimized instance; on the record: Planned (move 3, after open issue 251).

**Compiler §7.6, new bullet** (after "A build compiles each call at its own argument types."):

> **A call read at its constant's frame is inlined.** Where the record reads a call at the frame constant propagation made, because that frame is settled and the call's instance is not (§2.7), the build inlines the call: its code is the frame's, not the instance's. A callee that cannot be inlined (declared `@noinline`, a generated function, static parameters unknown, a member of a recursion cycle) is read at its instance. Where neither the frame nor the instance is settled, the record reads both. A check and fully typed code in a session do the same.
>
> **Status:** Planned (move 3).
