# Move 3: one record of each inferred call, one mode value, verdicts as check instances (FT-A3's design)

**Status:** proposal (2026-12-18), for review by a second Opus agent before any build. Not normative: the references are, as each step lands. Stage FT-A3 of [the architecture moves](2026-12-13-architecture-moves.md) (W-192, move 3).

**Asked by the user (2026-12-13):** "Go ahead with all of these as you and the reviewer suggested.", after [the Fable review of the architecture](../reviews/2026-12-13-architecture-fable.md) (§2.4, the record; §8, the order); and "Also adopt your suggestion for how to structure the work." (a reviewed design and a probe before a big build).

**The probe:** E-596 ([the registry](../record/experiments.md#9-g-8-simplicity)), `experiments/implementation/fta3/` (README), julia branch `fta3`, TraitWorld branch `fta3`.

## 1. What move 3 is, and what it is not

- **It is:** one product of inference, the record, that every check reads instead of reading the code again; the readers moved onto it one by one in shadow; one immutable mode value in place of the interpreter's mode fields and the closed build's switches; a package check's verdict kept as a check instance.
- **It is not** the bounds check (move 2). The stand-in walk, narrowing by levels and rule 10's judge (readers 6, 7, 8 of the review's §2.1) stay until move 2 replaces them. The record is what move 2's pass leaves (§10).
- **It changes where the checks read:** the code as written, at inference, not the optimized code. Three sentences of the references say the optimized code is read; the plan took that trade-off (open issue 251). It adds one rule to the references: a call of a function that forces constant propagation is inlined in a check and a build, so that the build follows the record (§2.1, §7). Both are the main session's to decide.
- **A section on the store across sessions** (§12) answers the main session's question of 2026-12-18; nothing of it is built.

## 2. The record

### 2.1 The schema

One row per call the code as written makes. A statement can make more than one: a splat's call, a keyword call's body, `invoke`'s method, a closed build's `invokelatest`. Rows of one statement share its index.

| Column | What | Size (compact) | Kept for |
|---|---|---|---|
| `pc` | the statement's index in the code as written | 4 bytes | every row |
| `kind` | what settled the call (below) | 1 byte | every row |
| `flags` | on a returning path; only raises (its type is `Union{}`); result from a declaration; left to the program's members (a package's check); an owner-only callee | 1 byte | every row |
| `below` | what lies below the call: a run-time site, a call left to dispatch, in the code the call invokes (its target's `nortsite`, `nodyncall`; not a constant's frame's, below) | 1 byte | every row |
| `target` | the callee's code: an index into the code's own edges, or none (a declaration settled it; a builtin) | 2 bytes | every row |
| `callee`, `argtypes` | the callee and the argument types as inference met them at the statement (after the conditions' narrowing; a constant where inference has one) | 8 bytes a type | rows not settled, rows at an open value in a package's check, rows that only raise |
| `origin` | per argument: its reaching definition in the code as written (the method's argument, the row that made the value, a field read with its declaring type, an element of a container type, a global), or "a variable joined from paths of different types" | 4 bytes an argument | rows not settled |

**The kinds.** Settled: *a fact* (method matches that cover the call, each a compileable instance: the build can invoke it), *inference's union split* (every part covered), *an operation* (a set's contract types the call), *a declared function* (its declaration types the call: the stop at a declaration is one), *a `Callable`'s call*, *a builtin*, *a constant* (inference evaluated the call to a small constant, effect-free and without an exception). Not settled: *a run-time site* (no fact signature, in code compiled by facts), *left to dispatch* (no target; more methods than inference splits; a match that does not cover; a covering match whose instance the build cannot invoke, its static parameters unknown), *no method* (no method applies at the types the statement knows, or an ambiguity), each part of a union split separately.

**The optimizer's rules on a call as written, stated in the record.** The build resolves or leaves some calls by rules the optimizer applies to the call itself, not to what it inlined. The record states each, so that its kind is the build's (E-596 found the first by a disagreement in I1's direction, before the record stated it):
- **a splat** (`Core._apply_iterate`) is settled only where every splatted argument has a length inference knows: a tuple type without a vararg, a constant tuple, or an iteration inference completed (`inline_apply!`'s condition); else it is *left to dispatch*, whatever its inner call resolved to;
- **`!==` and `>:` at two arguments, `TypeVar`, `UnionAll`, and a folded `return_type`** are builtins (`late_inline_special_case!`);
- **a call inference evaluated to a constant** is that constant (above).
These rules are the record's remaining tie to the optimizer: a change to them changes the kinds, and the shadow comparison (§8) is their gate.

- **The line:** read from the frame's debug information by `pc`. The code as written has no inlining, so a row's scope is its frame's method: the review's "inlining scope" becomes the chain of rows from caller to callee.
- **A constant's frame** is not cached, so it keeps no record of its own; its rows go with the caller's row that reads it. By default a row's `below` and its target are the **instance's** the call invokes, never the constant's frame's: a call the optimizer does not inline runs the instance's code, every branch of it, whatever constant propagation proved. Reading the constant's frame instead (the call's effects as inference returns them, which are the constant's) would call settled a call the build leaves unresolved where the instance is not inlined: I1's unsafe direction. *(mine; found while writing the probe, before it ran.)*
- **One exception, a function that forces constant propagation** (`constprop_heuristic = FORCE_CONST_PROP`: Base's field accessors by name, `getproperty` and `setproperty!`). Their instance at a field name that is no constant is a union over the struct's fields (`convert(fieldtype(typeof(x), f), v)` at a union of field types), which no caller runs: every caller has the name as a constant and inlines the call. Read at the instance, the record names a fault the build does not have: all 8 of E-596's disagreements in the safe direction in the package checks (`TableCore` 7, row Z5 1, two patterns). So a call of such a function at its constant arguments is read at its constant's frame, **and the record marks the statement to be inlined** (the call site's inline flag, as `@inline` at a call writes it): the build follows the record instead of the record predicting the build. With it E-596's package checks agree exactly (rows 8 of 8, `TableCore` 3 of 3). Where the optimizer cannot inline a marked call, the shadow comparison (§8) logs it in I1's direction. *(mine; a rule of the references to add, §7.)*
- A query that follows a row down reads the callee's record only where the target's own bits (`nortsite`, `nodyncall`, kept with its code) say a fault lies there.
- **A set by use is the program's, not the row's.** A program's build branches a call at a value read from a closed place over the types counted there (compiler §7.6). That split is made after inference, from the program's counts, so the row says *left to dispatch*; in the program's mode the query settles it where the row's `origin` is a closed place whose counted types each have a method (E-596's program `RT12b`, its one disagreement left). The `origin` column is the place: the same column serves the root causes (reader 12) and move 5's pass over the record.
- **The origin** is the reaching definition of the argument in the code as written: within the statement's block the last assignment of a variable before it, across blocks every assignment (a join when their types differ). It is computed where the record is written, from the code as written; the session walk reads it today from the optimizer's first conversion to SSA form.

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
| 4 | the build's verifier, in a check | every row of a reached record not settled (in a package's check: a row left to the program's members passes; in a program's: a row whose origin is a closed place the program's count covers passes); "no method" by its frame's method (rule 15), no inlining scope; a row that only raises is the build's warning; lifting along the rows that only raise | (c) |
| 5 | the boundary pass | the rules 13, 14, 16 applied to the rows at an open value in the module's own frames (callee, argument types, kind, line): the library's policy, not a hook into inference | (a) as a replay in shadow; replaced in move 2 |
| 6 | the stand-in walk | not moved: it reads branches, folded values and a second inference where nothing is known. Its calls at open values are rows; its first reading stays the kept typed code (`ClosedCheck.unopt`) until move 2 removes the comparison | move 2 |
| 7 | narrowing by levels | not moved | move 2 |
| 8 | rule 10's judge | not moved (the entry's result is the code instance's own) | move 2 |
| 9 | the member check | the model for verdicts (§5); reads no code | — |
| 10 | the box check (`bounded`) | the box instance's rows with a value at the box: "no method", or only raises with "no method" below along the row's target. No verdict an inlining decides (open issue 251) | (c) |
| 11 | the classification (`ahead.jl:96`) | the same rows: a value at the box passed outside its contract | (c) |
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
- **It closes [open issue 280](../open-issues.md#the-ports):** the stop at a declaration narrows the declared result by the callee's verdict (an entry of a checked package: its check instance carries its result at the check signature) and otherwise takes the declared result, never by Julia's session cache. A verdict is then a function of the package and its dependencies' verdicts, not of what the session inferred before (rows Z7 and Z7n read alike).
- **What it needs from move 2:** nothing to be built; but its edge list is as large as the check's reach until move 2 stops at every other owner's function (review §5.3, 5). E-596 counts it (§11).

## 6. The invariants

- **I1, agreement with the build, one direction.** No call the record calls settled, in the program's mode, is unresolved in a trimmed build of the same entry with the same Base. Its shadow check: every disagreement where the verifier (in a check) or the trimmed build lists a call the record settled. A disagreement of the other direction (the record lists a call the build resolves) is §7's trade-off, each named.
- **I2, the gate's direction** (move 2's, which move 3 must not break): nothing that passes fails to build. A package whose record has no row that is not settled passes; every package that passes builds in FT-8's programs.
- **I3, one writer.** Only the inference that makes the code writes its record, at the moment each call's result is final. No reader infers to complete a record, except the on-demand inference of an instance without one, which writes the same record.
- **I4, the record rests on the code's edges.** Every row's target is an edge of its code; no kind uses a fact the edges do not hold. The code's validity is the record's.
- **I5, no verdict reads the optimizer.** The queries read the record, the code instance's result and its effects.
- **I6, a verdict is a function of its inputs:** the instance, the mode and the world; not the session's history (open issue 280).

## 7. The trade-off: verdicts read the code before the optimizer

What changes, from E-596 (§15), and whether each change is the rule or a regression:

| Where | What changes | The rule, or a regression |
|---|---|---|
| Corpus rows A1, E, X6, Y4, Z3, Z5, N9, N12, P1, N2, X4, Z2 | **no verdict changes:** their package checks' calls 8 of 8, their programs' 10 of 10, with the record's rules of §2.1 | — |
| `TableCore`'s check | none with §2.1's rule for functions that force constant propagation (3 of 3); 7 false faults without it | without the rule, a regression (Base's field accessors by name read at their instance); with it, none |
| The box check, open issue 251's 16 cases | 14 agree. `p3_inlined` (only throws) and `p4_inlined` ("no method") lose the fault the optimized reading gives them: the fault was in the inlined callee; the record gives each the verdict of its twin that is not inlined (none) | **the rule:** traits §7.3 asks of the method's own calls with a value at the box, and neither method's own call finds no method or only throws. Under 251's proposed reading (b) (a call that passes a value at the box followed into its callee), the record gives `p4` and `p7` a fault, inlined and not alike |
| A program's check at a set by use (`RT12b`) | the record leaves the call to dispatch where the build branches over the place's counted types | a regression until the query reads the program's count through the row's origin (§2.1); then none |
| The facts inference's `nodyncall` | none: 47 of 47 instances' bits explained by rows read before the optimizer | — |

Not measured by the probe: gate `n74_programs_fully_typed` and the four trimmed builds, `ODECore`, gates `n83` to `n85`, `n95`, `n101`. They are the shadow run's (§8).

**The references' sentences that say the optimized code is read**, which step (c) changes (a change of a reference's text; the plan took the trade-off, the main session decides the wording):
- [compiler §2.7](../reference/compiler.md#27-fully-typed-mode), the fault: "and, read from the optimized code, a call that stays a dynamic call on a path that returns, such as a covering match whose specialization is no dispatch tuple, which Julia's optimizer leaves to dispatch". Proposed: "a call that the record of the code as written leaves to dispatch on a path that returns: a covering match whose instance the build cannot invoke is one".
- compiler §2.7, "no method": "the method of the statement's innermost inlining scope". Proposed: "the method whose code makes the call".
- [compiler §6.7](../reference/compiler.md#67-the-definition-time-check): "it is inferred and optimized by the native interpreter …; each call in that optimized code". Proposed: "each call its record holds".

**A rule to add** (§2.1, mine): compiler §2.7 and §7.6, "a call of a function that forces constant propagation, at constant arguments, is read at its constant's frame and inlined in a check and a build". It makes the build follow the record where the record would otherwise predict an inlining.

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

The format is a second product of inference to keep stable (the plan's trade-off). **Its size** (E-596, the compact format of §2.1 computed from the probe's record):
- `TableCore`'s check (7 closed checks: 21 entries and their narrowed branches): 2,326 frames, 9,666 calls (4.2 a frame), 1,145 with types (12 %); **142,628 bytes against 503,658 bytes of the same frames' compressed typed code (28 %)**. The probe's corpus rows: 4,272 against 16,470 bytes (26 %). K3's line was 50 %.
- A verdict's edges (§5), the check's dependencies outside its own frames: `TableCore`'s first check (21 entries) 289 instances and 6 method-table signatures, 61 of them holding a stand-in (generalized in the verdict).

It is kept small:
- **Answers, not code:** types only for the rows a query names (not settled; at an open value in a package's check; only raising); for the rest the target edge holds the callee's signature.
- **Versioned with the compiler,** as the code's own format: an image written by another compiler is not loaded, so no record crosses a format change.
- **Readers call queries** (`record_rows`, `record_unsettled`, `record_origin` in `Compiler`), never the layout.

## 12. What the record gives the store

Asked by the main session (2026-12-18), from the user's words: "If the current work can serve the cross session cache with little extra effort, that would be marevlous." Not built; a design note. The store is keyed by builds today; its intended key is content ([facts §12](../reference/facts.md#12-package-images), F-27, W-183), and [compiler C-52](../reference/compiler.md#deviations) names what the dependency record (compiler §3.1) lacks for it.

**1. C-52's four distinctions against the record's schema.**

| C-52 asks | The record | One more field, and its cost |
|---|---|---|
| result edges told apart from dispatch edges | **carried:** a row's kind says how the call was settled (a fact, an operation, a declared function, …) and its flag *result from a declaration* says whether the caller's types rest on the callee's inferred result or on a declaration. A call whose result is the declaration's rests on dispatch (and the callee's address), not on the callee's body | whether the caller *used* the result's type at all (inference's `call_result_unused`): one bit of `flags`, free |
| a code edge with the digest of its callee's lowered code | **partly:** the record knows the code edges inference makes (a constant's frame, a call evaluated at compile time: `ConstCallInfo`'s results), not those the optimizer makes. Inlining is the optimizer's decision, after the record | a bit per row "the caller's types read the callee's body" (constant propagation, evaluation at compile time): free; the digest is the callee's method's, one per method, kept with the method (8 bytes), not per row. Inlining's code edges stay the optimizer's, added to the code's edges as today |
| the layouts of the types whose fields the code reads | **derivable:** the builtin rows `getfield`, `setfield!`, `isdefined`, `fieldtype` hold their first argument's type; `new` is no call and has no row | a per-record list of the concrete types whose layout the code as written reads (builtin rows and `new`): 8 bytes a type. The optimizer's own layout reads (the replacement of aggregates by their fields in inlined code) are not in it |
| targets named by identities stable across sessions | **not the record's:** a row's target is an index into its code's edges, so it names whatever the edges name | none: the identities are the store's key (3 below) |

**2. One source for the edges and the record.** The code's dispatch and result edges are already derived from the same per-statement information the record is made of: `compute_edges!` reads `stmt_info` (`typeinfer.jl:923`), whose `CallInfo` is the row's. So a code instance's edges are, by construction, the record's targets plus what the optimizer adds: the code edges of inlining, its own lookups (`add_inlining_edge!`), the positive memberships and absences it folds (compiler §3.1). Proposed: the inference half of the edges is written from the record's rows (I4 makes them agree), and the optimizer's additions are kept as a short list beside it, marked as the optimizer's. A content key then reads the record and that list, one source for what inference assumed and one for what the optimizer did.

**3. Outside move 3's reach.** Named, not designed:
- relocatable machine code (the machine-code cache, compiler §9: not built), without which a stored instance is compiled again from its list;
- the store's key (digests over the methods' lowered code, the layouts, the embedded values; stable identities for methods and types) and its lookup and validation (`base/sessionstore.jl`).

**What the record would add for review §7.2's item 3** ("a stored instance rests on declarations where it can"): which calls of fully typed code rest on a declaration rather than a callee's body is a count on the record (rows of kind *a declared function* or *an operation* against rows of kind *a fact* whose result is the callee's). E-596: in `TableCore`'s check 105 statements rest on a declaration and 5,136 on a callee's code (2 %); in the corpus rows' checks 3 against 68; in the probe's session code 0 against 66 (none of its frames is in a fully typed mode, where declarations are read). Today few calls would let a stored instance survive a callee's update. Whether the session's fully typed code may type a call at concrete types by its declaration (so that its stored code survives a callee's update that keeps the declaration) is a rule of the references, not the record's: today a call whose types settle it is inferred, and its result is the callee's. A question for the reviewer, not this stage.

## 13. Choices marked mine, and questions for the reviewer

**Choices (mine)**, each with its reason:
1. **A row per call, not per statement,** captured where the hooks are asked and where `stmt_info` is set: the boundary pass meets nested calls (a splat's, a keyword call's) that a statement's `CallInfo` holds only inside; the replay agreed on 29 of 29 uses only with them (E-596).
2. **The instance by default; the constant's frame for a function that forces constant propagation, with the call marked to be inlined** (§2.1): the default keeps I1 safe; the exception removes every safe-direction disagreement of the package checks, by a property declared on the function, and makes the build follow the record.
3. **The record states the optimizer's rules on a call as written** (a splat's known length, the special forms, a folded constant): without the first, E-596's first run had one disagreement in I1's direction (row Y4's program).
4. **The mode value is configuration only; the tables of members by use are the owner's state** (§4): a departure from the review's "with the tables as its fields".
5. **The home is `analysis_results`:** Julia's own place for a second product of inference, with the code's owner, lifetime, invalidation and images.
6. **The session writes records only for code in a fully typed mode; elsewhere on demand,** along chains whose bits say a fault lies below.
7. **A verdict hangs on an anchor's instance for the generalized check signature,** its edges the check's dependencies with each stand-in generalized: no instance at a stand-in enters a method table.
8. **The origin is the reaching definition, computed where the record is written** (the root cause's class agreed on 4 of 4 sites with it, 2 of 4 without).
9. **The box check on the record keeps traits §7.3's letter** (the method's own calls); 251's reading (b) stays 251's question.

**Questions for the reviewer:**
1. Is the inline mark on calls of functions that force constant propagation the right principle? Alternatives: read the constant's frame wherever the callee is declared `@inline`; or compile a constant's frame as a specialization of its own in a build.
2. Should the session write records for all code compiled by facts (under `all`, with the store)? The probe counted, it did not time the writing.
3. A verdict's edges flattened from the check's frames, each stand-in generalized to its bound: `Tuple{typeof(f), V} where V` is met by every later method of `f`, as the reach tables are; is anything finer sound?
4. The program's sets by use are filled while the check infers (the `CLOSED_*` tables), before move 5's pass. Is reading them from the record's origins in step (c) sound while the rounds still re-infer?
5. T-202 (found here): readers 1 and 12 disagree today on a call a session leaves to dispatch for the part its matches do not cover. Fix it with step (b), or before?
6. For the store (§12): may fully typed session code type a call at concrete types by its declaration, so that a callee's update that keeps the declaration keeps the caller's stored code? A rule of the references, not this stage.
7. What the probe does not cover: readers 6, 7, 8 (move 2's), 11, 15; `ODECore`; the trimmed builds; a timing of the writer.

## 14. The review's claims checked against the code

On julia `next` fbf12a7546 and TraitWorld `unified` 05cd994 (the review read 383cadce0e and 4fc42fa).

- **True as stated:** the seventeen readers and what each reads (§2.1), at lines that moved since (`_boundary!` `package.jl:165`, not 116; `_walk_tests` `standin.jl:790`, not 759; `_general_reading` `standin.jl:752`; `_dispatch_tests` `standin.jl:1238`; `_may_return_at_bound` `package.jl:330`; `_walk_and_narrow!` `package.jl:807`; `_winning_fact` `strict.jl:129`; the classification's call `ahead.jl:96`, not 88); `closed_check` at `typeinfer.jl:2475`; the walk's bounds 400 and 100,000 (`fullytyped.jl:126-128`); the join by file and line (`fullytyped.jl:224-262` now); the stop's read of Julia's cache (`jl_rettype_inferred`, `abstractinterpretation.jl:501`); `ClosedCheck(…; unopt = true)` as the record's first step (`typeinfer.jl:793-801`); the reach tables (`package.jl:1088-1092`, `declared.jl:633`).
- **Imprecise: reader 1 reads optimized code too.** The facts inference's `nodyncall` is cleared after the optimizer's passes by `note_dynamic_calls!` (`optimize.jl:1068`, `facts.jl:419`), reading the optimized code; compiler §2.7 says so. "No verdict depends on the optimizer" needs that half moved (step (c)).
- **Imprecise: "inference already holds, per statement, the call's information, the types".** `stmt_info` holds one `CallInfo` per statement, and the typed code as written gives a variable its whole method's type, not the narrowed type at the call. The record must be written where the call is evaluated (§2.2), and per call: a statement holds nested calls.
- **Imprecise: "about 25 global tables and switches (`abstractinterpretation.jl:578-1612`)":** 27 constants named `CLOSED_*` at lines 650 to 1684, of which 5 switches; plus 2 in `typeinfer.jl` and the interpreter's 4 mode fields (§4).
- **Imprecise: a verdict as a check instance "closes open issue 280"** only with a rule for the stop: it must narrow by the callee's verdict, not by Julia's cache (§5).
- **Incomplete: "the verifier reads the record, not optimized code; then no verdict depends on the optimizer".** Three of the build's resolutions are the optimizer's rules on a call as written (§2.1), one is the program's (sets by use), and one depends on inlining a constant's frame (Base's field accessors): the record states the first, reads the second from its origins, and marks the third to be inlined (§2.1).
- **Not found false:** no claim the design rests on is false in the code.

## 15. The probe (E-596)

The question, the build and the cases: [the registry](../record/experiments.md#9-g-8-simplicity) and `experiments/implementation/fta3/README.md`. julia `fta3` c110601b7d, TraitWorld `fta3` 458a20f; one thread; nodes csp14c01 and csp14c02. Counts per reader, the final rules of §2.1 (logs `probe-*-t10.log`; the variant rule `probe-*-t9cf.log`):

| Reader | Cases | Count | Disagreements |
|---|---|---|---|
| 4, the verifier in a package's check | 12 corpus rows (21 checks); `TableCore` (7 checks) | rows: verifier 8, record 9, both 8; `TableCore`: verifier 3, record 10, both 3 | none in I1's direction; 8 in the safe direction, all Base's field accessors at their instance; **with the constant's-frame rule: rows 8 of 8, `TableCore` 3 of 3, none** |
| 4, the verifier in a program's check | 9 rows' programs; programs `RT12`, `RT12b` | 10 of 10; 4 of 4; `RT12b` verifier 0, record 1 | `RT12b`: a set by use (safe direction) |
| 5, the boundary pass | rows Y4, N2, X4, Z2; `TableCore` | 29 uses, replayed from the record 29, both 29 | none |
| 12, the session walk | `RT12` (48 signatures read); `RT12b` | sites 4 of 4 by line and kind; root cause's class 4 of 4 | `RT12b`: the record's own rule names a call the walk misses (T-202) |
| 1, the facts inference's bits | the rows' and programs' session code | 47 instances: `nortsite` 47, `nodyncall` 47 explained by a row | none |
| 10, the box check | open issue 251's 16 cases | 14 of 16 | `p3_inlined`, `p4_inlined`: inlining (§7) |
| 6, the walk's inputs | rows; `TableCore` | branches in the module's frames at a stand-in 7 and 42, each with a recorded call as its condition; type tests as builtin rows 7 and 29 | not compared (move 2) |

- **The first run** (`probe-rows-t3.log`, before §2.1's rules on a call as written): one disagreement in I1's direction, row Y4's program, `["a", args...]`: a splat of a `Vector{String}` that the record had settled through its inner call and the build leaves to dispatch. A rule on the call as written predicts it (`inline_apply!`'s condition), so K1 does not hold; the rule is in §2.1.
- **The stop rule** (§9): **K1 not met** (no disagreement in I1's direction with §2.1's rules); **K2 not met** (readers 5, 12 and 1 answered from a call's columns; the origin needs the reaching definition, computed on the code as written); **K3 not met** (28 % against the 50 % line).
