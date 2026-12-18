# Move 3: one record of each inferred call, one mode value, verdicts as check instances (FT-A3's design)

**Status:** proposal (2026-12-18), for review by a second Opus agent before any build. Not normative: the references are, as each step lands. Stage FT-A3 of [the architecture moves](2026-12-13-architecture-moves.md) (W-192, move 3).

**Asked by the user (2026-12-13):** "Go ahead with all of these as you and the reviewer suggested.", after [the Fable review of the architecture](../reviews/2026-12-13-architecture-fable.md) (§2.4, the record; §8, the order); and "Also adopt your suggestion for how to structure the work." (a reviewed design and a probe before a big build).

**The probe:** E-596 ([the registry](../record/experiments.md#9-g-8-simplicity)), `experiments/implementation/fta3/` (README), julia branch `fta3`, TraitWorld branch `fta3`.

## 1. What move 3 is, and what it is not

- **It is:** one product of inference, the record, that every check reads instead of reading the code again; the readers moved onto it one by one in shadow; one immutable mode value in place of the interpreter's mode fields and the closed build's switches; a package check's verdict kept as a check instance.
- **It is not** the bounds check (move 2). The stand-in walk, narrowing by levels and rule 10's judge (readers 6, 7, 8 of the review's §2.1) stay until move 2 replaces them. The record is what move 2's pass leaves (§10).
- **It changes no rule of the design.** It changes where the checks read: the code as written, at inference, not the optimized code. Three sentences of the references say the optimized code is read (§7); the plan took that trade-off (open issue 251).

## 2. The record

### 2.1 The schema

One row per call the code as written makes. A statement can make more than one: a splat's call, a keyword call's body, `invoke`'s method, a closed build's `invokelatest`. Rows of one statement share its index.

| Column | What | Size (compact) | Kept for |
|---|---|---|---|
| `pc` | the statement's index in the code as written | 4 bytes | every row |
| `kind` | what settled the call (below) | 1 byte | every row |
| `flags` | on a returning path; only raises (its type is `Union{}`); result from a declaration; left to the program's members (a package's check); an owner-only callee | 1 byte | every row |
| `below` | what lies below the call, as inference carries it to the caller: a run-time site, a call left to dispatch, constant propagation included (the call's `nortsite`, `nodyncall`) | 1 byte | every row |
| `target` | the callee's code: an index into the code's own edges, or none (a declaration settled it; a builtin) | 2 bytes | every row |
| `callee`, `argtypes` | the callee and the argument types as inference met them at the statement (after the conditions' narrowing; a constant where inference has one) | 8 bytes a type | rows not settled, rows at an open value in a package's check, rows that only raise |
| `origin` | per argument: the argument of the method, a variable, the row that made the value, a field read with its declaring type, a global | 4 bytes an argument | rows not settled |

**The kinds.** Settled: *a fact* (method matches that cover the call, each a compileable instance: the build can invoke it), *inference's union split* (every part covered), *an operation* (a set's contract types the call), *a declared function* (its declaration types the call: the stop at a declaration is one), *a `Callable`'s call*, *a builtin*. Not settled: *a run-time site* (no fact signature, in code compiled by facts), *left to dispatch* (no target; more methods than inference splits; a match that does not cover; a covering match whose instance the build cannot invoke, its static parameters unknown), *no method* (no method applies at the types the statement knows, or an ambiguity), each part of a union split separately.

- **The line:** read from the frame's debug information by `pc`. The code as written has no inlining, so a row's scope is its frame's method: the review's "inlining scope" becomes the chain of rows from caller to callee.
- **A constant's frame** keeps no record of its own: its result serves one call and is not cached. What lies below it reaches the caller's row through `below`, which inference computes with the constant. A query that follows a row down reads the callee's record only where `below` says a fault lies there.

### 2.2 Who writes it, where it is kept

- **The writer is inference, at two points it already has:** at each known call (where the boundary hook and the definition hook are asked today, `abstract_call_known`) the callee and the argument types; at the call's result (the continuation that sets `stmt_info`) the kind, the flags and `below`. The last evaluation of a statement wins: the converged one, which the optimizer reads. Where the frame finishes, before the optimizer, the rows are compacted and the frame's returning paths marked.
- **When:** where the mode value asks (§4): a check (program or package) writes it for every frame it infers; the session writes it for code compiled by facts in a fully typed mode. Elsewhere it is written on demand: a query that meets a code instance without a record infers that instance again with the record on, only along a chain whose `below` says a fault lies there.
- **Where:** in the code instance's `analysis_results`, the chain Julia keeps for a second product of inference with the code (the escape analysis' `ArgEscapeCache` rides there). So:
  - **its owner** is the code's: Julia's own with the code's policy in a session; the check's in a check. One record per code instance, so per policy: the design does not depend on whether a method keeps two policies or one ([open issue 285](../open-issues.md#facts-and-ownership), E-595);
  - **its lifetime** is the code's, and it is **invalidated** with the code by Julia's own invalidation: every row's target is one of the code's edges, so the record states nothing the code's edges do not;
  - **an image keeps it** where it keeps the code: `staticdata.c` writes `analysis_results` as an ordinary field (read, not tested), also where it discards the code's trees. The record answers after the code is gone.
- **The cost in memory** (E-596, the compact sizes above): §11.

## 3. The readers as queries

Each check becomes a query on the record. The migration is the review's (§2.4), each step in shadow (§8) before its switch.

| # | Reader (the review's §2.1) | On the record | Step |
|---|---|---|---|
| 1 | the facts inference | **the writer.** Its bits stay as effects; `nodyncall`'s optimizer half (`note_dynamic_calls!`, `optimize.jl:1068`, which reads the optimized code) becomes the row's kind *left to dispatch*, decided before the optimizer | (c) |
| 2, 3 | the closed check of a program, of a package | the writer for its own frames; its verdict is query 4 | (a) |
| 4 | the build's verifier, in a check | every row of a reached record, on a returning path, not settled (in a package's check: a row left to the program's members passes); "no method" by its frame's method (rule 15), no inlining scope; lifting along the rows that only raise | (c) |
| 5 | the boundary pass | the rules 13, 14, 16 applied to the rows at an open value in the module's own frames (callee, argument types, kind, line): the library's policy, not a hook into inference | (a) as a replay in shadow; replaced in move 2 |
| 6 | the stand-in walk | not moved: it reads branches, folded values and a second inference where nothing is known. Its calls at open values are rows; its first reading stays the kept typed code (`ClosedCheck.unopt`) until move 2 removes the comparison | move 2 |
| 7 | narrowing by levels | not moved | move 2 |
| 8 | rule 10's judge | not moved (the entry's result is the code instance's own) | move 2 |
| 9 | the member check | the model for verdicts (§5); reads no code | — |
| 10 | the box check (`bounded`) | the box instance's rows with a value at the box: "no method", or only raises with "no method" below along the row's target. No verdict an inlining decides (open issue 251) | (c) |
| 11 | the classification (`ahead.jl:88`) | the same rows: a value at the box passed outside its contract | (c) |
| 12 | the session walk for root causes | from the entry's record, the rows whose `below` says a fault lies below, down to the first row not settled; its `origin` is the root cause. Reads only the failing chains, not up to 400 signatures | (b) |
| 13, 14 | strict mode before and after a definition | **not record readers:** they ask what a definition would end, a question about the method table and backedges, not about inferred calls. Move 6 (strict mode asks the insertion) | move 6 |
| 15 | the second net | query 4 and 5 on the record of the check at the module's own types; with verdicts as check instances, a residual is an edge of the verdict | (d) |
| 16 | the surface's scan | **not a record reader:** it reads names and syntax forms, no inference | — |
| 17 | the trimmed build | **stays:** it is the build, in another process with the build's Base. It reads its own optimized code, and it is the record's referee (§6, I1) | — |

**The order** (the review's (a) to (e)):
- **(a)** the writer in the checks; queries 4, 5, 10, 11, 12 beside their readers, every disagreement logged (§8);
- **(b)** `fully_typed`'s root causes from the record; reader 12 and the join by file and line (`fullytyped.jl:224-262`) removed;
- **(c)** the verifier in a check on the record (reader 4 in readers 2 and 3; the build keeps its own); `nodyncall` from the record; the box check and the classification on the record;
- **(d)** verdicts as check instances (§5); the reach tables removed;
- **(e)** the mode value (§4).

## 4. The mode value

**What it replaces** (counted on julia `next` fbf12a7546):
- the interpreter's mode fields: `facts`, `plainrt`, `closed`, `overlay_table` (`types.jl:380-405`); `crossings` is inference's state, not a mode, and stays;
- `ClosedCheck`'s configuration: `overlay`, `package`, `hook`, `assumed`, `modular`, `root`, whether `unopt` is kept (7 of its 13 fields; the other 6 are its state);
- the closed build's globals in `abstractinterpretation.jl` (lines 650 to 1684): **27** constants named `CLOSED_*`. Five are switches (`CLOSED_OUTPUT`, `CLOSED_JOINS`, `CLOSED_REPORT`, `CLOSED_NO_MEMBER`, `CLOSED_NO_MEMBER_MET`), one a reference (`CLOSED_NOTING`), one a counter (`CLOSED_USED_PAIRS`), twenty are tables of the members by use. Beside them `TRIM_PROGRAM` and `_verify_trim_world_age` (`typeinfer.jl:2597-2602`), and `JLOptions().trim`, read by `closed_build()` and `closed_process()` at every call. The review's "about 25" is these 27.

**The value.** One immutable value on the interpreter, `InferenceMode`:

| Field | Session | `return_type`'s answers | Package's check | Program (a check, a build) |
|---|---|---|---|---|
| `policy`: how a frame's policy is chosen | the method's (compiler §2.3) | plain | plain | plain |
| `members_final`: a set's members are final | no | no | no | yes |
| `methods_final`: which functions' methods are final | none | none | the checked module's own | all |
| `joins`: Julia's widening, or the build's (within the split bound, a call at its own argument types, `@nospecializeinfer` at the call's types, the latest world as the call) | Julia's | Julia's | the build's | the build's |
| `declarations`: where declared signatures are read | frames in a fully typed mode | none | every frame, and the stop at a declaration | every frame, Base's in plain code |
| `root`, `hook`, `assumed` | — | — | the checked module; the boundary pass until step (a)'s replay replaces it; the members assumed at places | — |
| `program` | — | — | — | the program's own modules (rule 15) |
| `overlay` | — | — | the build's replacements of Base | the same |
| `record` | in a fully typed mode | no | yes | yes |
| `owner` | Julia's | `:plain_rt` | the check's | the check's, or the build's |

- **The state is not the mode.** What a check or a build accumulates (the instances that read members, the notes, the codes to drop, the settled calls, and the twenty tables of members by use) lives in the owner's state object, one per check or build: `ClosedCheck` keeps its 6 state fields and takes the twenty tables. Move 5 then replaces the tables by its pass's local state. *(mine: the review put the tables in the value as its fields; an immutable value holding mutable tables is not three values of one thing, and the tables are move 5's.)*
- **The three settings** (four with `return_type`'s) are four values of one type: `SESSION`, `RETURN_TYPE`, `package_mode(module, hook, assumed, overlay)`, `program_mode(modules, overlay)`. Each `closed_*()` predicate becomes a field's read: `closed_program(interp)` is `members_final`, `closed_joins()` is `joins`, `closed_package_check(interp)` is `declarations`.
- **Two policies or one.** The value's `policy` says who chooses a frame's policy; the runtime answers per method (`jl_mi_policy_at`). Whether a method keeps a policy per caller (today) or one (E-595's proposal) changes the runtime's answer, not the value. `crossings` and `policy_interp` stay inference's state; under one policy per method they go, and the value is untouched.

## 5. Verdicts as check instances

**The form is the member check's** (W-190; compiler §6.7; `checkinstance.jl`): a code instance that nothing runs, under an owner of its own, with edges, made by the library, kept by an image, ended by Julia's invalidation.

- **A package check's verdict for one entry:** a `CodeInstance` under the owner `:package_check` on an anchor's instance for the entry's generalized check signature (the stand-ins replaced by their variables under their bounds; the anchor as the member check's `_anchor_mi`), so no instance at a stand-in enters the entry's method table (T-194's concern). Its result: the entry's result at the check signature, generalized; its faults and residuals in its `analysis_results`.
- **Its edges** are the check's dependencies outside its own frames: every dispatch and method-table edge of the frames the check inferred, with each stand-in replaced by its variable under its bound. A method table edge at `Tuple{typeof(f), V} where V` is met by every later method of `f`; at `Tuple{typeof(f), Int}` only by one that changes `f` at `Int`. So "a later method of a function the entry reached checks it again" is Julia's own backedge, finer where a call's types are concrete. The declarations the check stopped at need no edge: rule 10 holds every later method to them where it is defined.
- **What it replaces:** `_ENTRY_REACH`, `_REACHED_KEYS`, `_PROPERTY_KEYS` (`package.jl:1088-1092`) and `_RULE10_REACH` (`declared.jl`): the second invalidation graph. A later definition that ends a verdict ends it as it ends any code; the runtime keeps the ended check instances with their cause, as for the member check (compiler §10.2), and the library checks the entry again.
- **In an image:** the verdict is made while the package precompiles and kept in its image under its owner; at a load, Julia validates its edges as any code's. "Checked with these versions" is the image's own rule.
- **It closes [open issue 280]:** the stop at a declaration narrows the declared result by the callee's verdict (an entry of a checked package: its check instance carries its result at the check signature) and otherwise takes the declared result, never by Julia's session cache. A verdict is then a function of the package and its dependencies' verdicts, not of what the session inferred before (rows Z7 and Z7n read alike).
- **What it needs from move 2:** nothing to be built; but its edge list is as large as the check's reach until move 2 stops at every other owner's function (review §5.3, 5). E-596 counts it (§11).

## 6. The invariants

- **I1, agreement with the build, one direction.** No call the record calls settled, in the program's mode, is unresolved in a trimmed build of the same entry with the same Base. Its shadow check: every disagreement where the verifier (in a check) or the trimmed build lists a call the record settled. A disagreement of the other direction (the record lists a call the build resolves) is §7's trade-off, each named.
- **I2, the gate's direction** (move 2's, which move 3 must not break): nothing that passes fails to build. A package whose record has no row that is not settled passes; every package that passes builds in FT-8's programs.
- **I3, one writer.** Only the inference that makes the code writes its record, at the moment each call's result is final. No reader infers to complete a record, except the on-demand inference of an instance without one, which writes the same record.
- **I4, the record rests on the code's edges.** Every row's target is an edge of its code; no kind uses a fact the edges do not hold. The code's validity is the record's.
- **I5, no verdict reads the optimizer.** The queries read the record, the code instance's result and its effects.
- **I6, a verdict is a function of its inputs:** the instance, the mode and the world; not the session's history (open issue 280).

## 7. The trade-off: verdicts read the code before the optimizer

*To be completed from E-596.* Which corpus rows, gates and box checks change, and whether each change is the rule (a reference's sentence) or a regression.

**The references' sentences that say the optimized code is read**, which step (c) changes (a change of a reference's text; the plan took the trade-off, the main session decides the wording):
- [compiler §2.7](../reference/compiler.md#27-fully-typed-mode), the fault: "and, read from the optimized code, a call that stays a dynamic call on a path that returns, such as a covering match whose specialization is no dispatch tuple, which Julia's optimizer leaves to dispatch". Proposed: "a call that the record of the code as written leaves to dispatch on a path that returns: a covering match whose instance the build cannot invoke is one".
- compiler §2.7, "no method": "the method of the statement's innermost inlining scope". Proposed: "the method whose code makes the call".
- [compiler §6.7](../reference/compiler.md#67-the-definition-time-check): "it is inferred and optimized by the native interpreter …; each call in that optimized code". Proposed: "each call its record holds".

## 8. Shadow mode, and when the switch comes

- **Beside, not instead.** In step (a) the writer runs in every check, and each query runs beside its reader. A disagreement is a line in a log (`JULIA_TW_RECORD_SHADOW=<file>`): the reader, the entry, the frame's method and line, the call, the reader's answer, the record's, and a class: *inlining* (open issue 251's kind), *constant propagation*, *a nested call*, *an evaluation inference later widened*, *the optimizer's own dispatch*, *other*.
- **The comparison set:** the must-refuse corpus (103 rows; readers 3 to 5 and 10), the corpus' programs (readers 2, 4, 12), the two cores (`TableCore` 21 entries, `ODECore` 128), the gates `n9_fully_typed`, `n74_programs_fully_typed`, `n83` to `n85`, `n95`, `n101`, and open issue 251's cases (`experiments/implementation/w158/g-probes/artifacts.jl`) for readers 10 and 11.
- **The switch, per reader:** when its log on the set holds no disagreement in I1's direction, and every other disagreement is of a class §7 names as the rule, each row listed. The four trimmed builds are compared at the switch of reader 4 (a change to what a check reads).
- **Removing** a reader is a small stage of its own after its switch, as the plan says.

## 9. The stop rule

Stated before the probe ran (committed with E-596's row). Move 3 as designed ends, and the agent stops and reports, if any of these holds on the probe's rows or core:

- **K1, the unsafe direction no column can fix.** The record calls a call settled where the present verifier (or a trimmed build) finds it unresolved, and no rule stated on the call as written predicts the build's answer (the build's resolution depends on an optimization's decision, not on the call's callee, argument types and matches).
- **K2, a reader the record cannot answer.** On more than one corpus row, a reader's answer depends on something other than a call's callee, argument types, settlement, line and returning path (so the record would have to keep the code to answer it), for a reason other than an evaluation inference later widened.
- **K3, no summary.** The compact record of the core's check is larger than half the compressed typed code it summarizes: then keeping the code, as `ClosedCheck.unopt` does, is the simpler design.

A disagreement in the safe direction (the record names a fault the optimized reading does not) does not stop move 3: it is §7's trade-off, counted and named.

## 10. What move 2 reads from it

Without choosing the stand-in's form (a concrete type with opacity in the transfer functions, or a fresh trait with one unknown member):
- **The four ways a call at an open value is typed, and no fifth** (review §5.3, 2) is a query: every row whose argument types hold a stand-in is an operation, a declared function, an owner-only function (the flag) or the module's own function, or a builtin; any other is a fault. The row's kind and flags carry it; the boundary pass's replay (§3, reader 5) is that query in step (a).
- **The type tests** are rows: `isa`, `<:`, `===`, `typeof` are builtin rows with their result (a condition, a constant). A branch's condition that is such a row is a test the pass narrows by; a condition that is no call (a variable) has no row, and move 2 reads it from its pass.
- **The obligations on other owners' code** (review §5.3, 5): rows of kind *a fact* whose target is another owner's undeclared function at concrete types; they become the verdict's edges (§5).
- **The record's columns do not name the stand-in's form:** argument types hold whatever stands for the variable.

## 11. The cost of keeping it stable

*Sizes to be completed from E-596.* The format is a second product of inference to keep stable (the plan's trade-off). It is kept small:
- **Answers, not code:** types only for the rows a query names (not settled; at an open value in a package's check; only raising); for the rest the target edge holds the callee's signature.
- **Versioned with the compiler,** as the code's own format: an image written by another compiler is not loaded, so no record crosses a format change.
- **Readers call queries** (`record_rows`, `record_unsettled`, `record_origin` in `Compiler`), never the layout.

## 12. Choices marked mine, and questions for the reviewer

*To be completed after the probe.*

## 13. The review's claims checked against the code

*To be completed.*

## 14. The probe (E-596)

*To be completed.*
