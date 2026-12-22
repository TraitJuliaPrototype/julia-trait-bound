# The findings list

**While the design documents are paused** (`CLAUDE.md`, 2026-12-20), this page holds what the stages find and the rule choices that change what users see. One line each, with its permanent ID and a link to where its case is: a stage's README, a review, or an open issue as it stood at the pause. At the catch-up each line goes to its home: a reference, a deviation row, an open issue, the ledger.

- **Before the pause:** `writeup/open-issues.md` and the references' Deviations tables as they stand. They are frozen, not deleted: their open items stay open.
- **The order of work** still follows the triage (`CLAUDE.md`): a wrong value or a hang on code a user writes gets a stage; everything else is recorded here and waits.
- IDs stay permanent and are never reused. Each stage gets its range from the main session.

## 1. Open, in the triaged class (a wrong value or a hang on user code)

| ID | What | Where its case is | Next |
|---|---|---|---|
| 331 | A member stored by `new` where no call needs its membership (`qnew`) returns its own result, in a session and a binary. Needs a rule: a store at a place typed by a set is a use of the stored member's membership (§3). | `experiments/implementation/w316/README.md`; the review of w316 F14 | a stage after w336b |
| 308 (a) | Fully typed code invokes an instance compiled at a `@nospecialize` signature, which dispatches on every run; the fully typed bit misses it. | `writeup/open-issues.md` 308 | after w336b |
| 366 | A top-level block returns a failed member's value where another task calls the same failed member (11 of 475 blocks on `w352`, 664 of 1,403 on `next`). A fix is tested in the review's probe build. | `experiments/implementation/w352-review/` (branch `w352-review` 3f61a59f); `writeup/reviews/2026-12-22-w352.md` | stage w352b, under way |
| 367 | While one task calls a failed member in a loop, blocks that use no member stall (new with `w352`); at two or more such tasks the process hangs (`next` too). | the same | stage w352b, under way |
| 368 | A wrong dispatch: with methods at `Union{Set, Int}`, `Set` and `Any`, a warm call at an `Int` can reach the `Any` method; the wide entry lacks a guard. On `next` and `w352`; the cause is likely, not verified. Gate proposed: n147. | the same | a small stage after w352b |
| 317 | `==` at `Equatable` can return `missing`: a member's `==` against another member is not judged. | `writeup/open-issues.md` 317 | after w336b |

## 2. Fixed on a branch, merge pending

| ID | What | Branch | Before its merge |
|---|---|---|---|
| 352, 357 (C-199) | Code compiled in the compile whose queue fails a member ran within that statement (top-level code: emitted before the drain, not ended because it has no method, handed out again by the next inference). Fixed: top-level code ended by its range and inferred again from a copy of its source while the hook is installed; no compile hands out code resting on ended code. The cache invariant narrowed: exact only at a set's positions (`fs` 4,000 entries to 1). Gates n142 to n144. **Reviewed 2026-12-22: not to be merged as it stands** (364: an ended block's code is freed while the JIT keeps it by address, segfaults and wrong values; 365: the narrowed entry marks its instance as having one method, so an image's stale code is accepted; both new with the stage, each with a tested fix). | julia `w352` 21ea90d40f (off `next` 4d0484c6b0; `src/gf.c`, `src/toplevel.c`); experiments `w352` 9548b1ec, `implementation/w352/README.md`; `writeup/reviews/2026-12-22-w352.md` | stage w352b (364 to 367), its recheck, then both merge together |

## 2b. Merged

| ID | What | Where |
|---|---|---|
| 336, 337, 342, 347 (its wide entry), C-198, C-197's remainder (finding 351) | The member hook at composite positions, the existential test, and the cache invariant (no entry serves a member whose check has not passed; an entry of a set's method is the call's own types). Merged into julia `next` 4d0484c6b0. Reviews: `writeup/reviews/2026-12-20-w336.md`, `-w336b.md`. | `experiments/implementation/w336/`, `w336b/`; gates n136 to n141 |
| 349, 356 | The raise rule at each split; the check's owner and notes per package checked. Merged: TraitWorld `unified` fcf25c3. Its recheck: `writeup/reviews/2026-12-21-ne7.md`. | `experiments/implementation/ne7/`, `ne7-review/` |
| 339, 340, 341 | The bounds check's engine (stages ne2 to ne6) merged behind its switch, off by default: TraitWorld `unified` 6243555, julia `next` d6bdd51ceb (`conditional_change`). Its reviews: `writeup/reviews/2026-12-20-new-engine.md`, `-ne4.md`, `-ne5.md`, `-ne6.md`; its record `experiments/implementation/ne2/` to `ne6/`. | `experiments/implementation/ne6/README.md` |

## 3. Rule choices that change what users see

| ID | The choice | Who | Where |
|---|---|---|---|
| 348 | A call matched through a `Union` of sets rests on any one member of the `Union` that holds for the argument with no failed membership, not on all of them: `un(x::Union{Grow, Named})` at a member that passes `Named` and fails `Grow` returns. The same existential reading as C-197's fix. | mine (the main session, 2026-12-20) | built in w336b |
| — | **The raise rule:** where Julia types another owner's call `Union{}`, at concrete types or at an open value, a `MethodError` among its exception types is a fault however it is raised; no `MethodError` is a raise on purpose, no fault; where the exception type is `Any`, Julia's inference of the callee is read (depth 8), and what neither tells is "not yet"; a builtin's own error is "not yet". | mine (the ne6 builder) | `experiments/implementation/ne6/README.md`, "Rule choices" |
| — | The engine's other choices: deny by default at the stand-in test's limits; the generalization widening a part it cannot rewrite to a fresh variable under `Any`; `Core.finalizer(f, x)` a call of `f`; the verdict reads every frame the pass inferred but an operation's split candidates; an ambiguity under the bound is a fault; the methods on rule 10's pending list checked as entries at the module's end. | mine (the ne6 builder) | the same |
| — | Where every member of a `Union` of sets fails, the last alternative's failure in the `Union`'s order is raised; an alternative with a kept failure is passed over. The existential test reads a variable the match fixes at the match's value, a free or local one at its bounds. | mine (the w336b builder) | `experiments/implementation/w336b/README.md` |
| — | The raise rule at each split: the call's result stays Julia's over the union; a split is a union's member, a tuple's element or a keyword call's named tuple, past 64 splits not yet; it applies at an obligation, the library's function and an open value, not per split at a declared function's call; the check's owner and notes per package checked. | mine (the ne7 builder) | `experiments/implementation/ne7/README.md` |
| 362 | **How far the package check reads into Julia's code at concrete types:** a `MethodError` that Julia's code raises only on some runs at the types the package's code passes (`append!(v::Vector{Int}, ["one"])`, `Vector{Int}(::Vector{String})`) is no fault of the package's check, by rule 18 of [the fully typed packages](../plans/2026-12-09-fully-typed-packages.md): a "no method" left in Base's code raises the same `MethodError` in the binary as in the session. A call into Julia's code that raises on every run with a `MethodError` stays a fault (the raise rule, stricter than rule 18, in the gate's safe direction). So 362 is no wrong acceptance of the guarantee; it is recorded as the guarantee's limit. | mine (the main session, 2026-12-21), open to the user | the review of ne7, `experiments/implementation/ne7-review/` (W3, W3B) |
| — | The compile hands out no code resting on a failed member: code resting on ended code is ended and inferred again, whichever drain ended it; top-level code is ended whenever its compile's queue fails a use, and inferred again from a copy of its source kept while a trait package is loaded. Users see the use raise in the statement whose compile failed the check. The cache invariant's form: exact only at a set's positions, as wide as Julia makes it elsewhere. | mine (the w352 builder) | `experiments/implementation/w352/README.md` |
| 331 | Proposed, not decided: a store at a place typed by a set is a use of the stored member's membership, and a value read from such a place is refined past the set only where the member's check passed. | the review of w316 F14 | its stage |

## 4. Recorded, waiting (no stage)

| ID | What | Where |
|---|---|---|
| 338 | A failed check stays failed after the member's method is fixed; compiler §10.4 says a later method can make it pass. The text or the library is wrong. | `experiments/implementation/w316-review/` |
| 343 | The member lookup at dispatch's miss, where a call's types hold a member below their top level (`Int64` has 16 membership entries on its chain once the library is loaded). Its own share: `_gf_invoke_lookup` 1.33 % to 2.15 % of samples. The proposed per-function bit is sound only under the review's four conditions. | `experiments/implementation/w336/README.md`; the review of w336 F4 |
| C-196 | A box made where inference resolves Core's constructor at an abstract type that is no set never asks the hook (`TypeError`, not the member's error); no wrong value. | compiler's Deviations; `experiments/implementation/w316-review/` |
| C-198 | A passing member's call recreates a wide entry that a later dynamic call at the failed member is served by (`TypeError`); no wrong value. | the review of w336 F1 |
| 319 to 330, 332, 333 | The engine's open issues: completeness ("not yet"), its costs, its image and its tripwire's limits. | the open issues on the engine's design branches (`ne5-writeup`, `ne5-review`) |
| 357 | The invariant's form costs a method at a set with an argument it does not specialize: `fs(x::Grow, @nospecialize(y))` at 4,000 types keeps 4,000 cache entries where one served; first calls 46–51 ms against 26 ms, repeat calls about 2.4 times slower. No wrong value. Proposal: keep the entry exact only at a set's positions. | `experiments/implementation/w336b-review/` (`costab-ab.log`, `costab-entries.log`) |
| 345 | Located: the frames past both walks come mostly from calls typed by a contract or declaration (`DeclaredResultInfo` records no edge by design), from calls inside such frames, and from a frame's `return`; within one package no wrong acceptance follows (the first entry that infers such a frame reads its faults). | `experiments/implementation/ne7/README.md` (E-703) |
| 354 | A false refusal: the engine types a call over a union by Julia's result at the whole union, with `max_methods` over all its methods (`length(string(y))`, `y::Union{Int, Float64, Bool}`); Julia splits such a call. Proposal: the join of the splits' results where Julia splits. | the same |
| 355 | The raise rule reads the engine's own unions, so it refuses splits no run takes where a field read is typed too wide (TableCore's `addcolumn!`, ODECore's `nlstage!`; both already not yet); the rule that types them too wide is not located. | the same |
| T-208 | The present check accepts 349's pattern (seven rows; the record line on E7A3). | the same |
| 363 | Every package check advances the world, so it defines something; what is not located, against traits §14.1 (the check leaves nothing in the world). | `experiments/implementation/ne7-review/` (`worlds.jl`) |
| — | Before the bounds engine is switched on: the check's verdict and residuals kept in a package's image (327, D3); 355 located; a profile of the engine's cost (ODECore's first check about 1 s slower at ne7, unprofiled). | the reviews of ne6 and ne7 |
| 359 | The pattern behind 352: Julia infers a top-level block once from a source its inference consumes and keeps no edges for it; `invalidate_code_instance` ignores code with no method. A rule that ends code by edges, or ends and re-infers it, misses top-level code unless the source is kept. | `experiments/implementation/w352/README.md` |
| 360 | At a package's `__init__` the members are checked at dispatch, not by the queue (`by the queue 0, at dispatch 5`); not located; no wrong value. | the same |
| 361 | `jl_fptr_wait_for_compiled` and `jl_fptr_const_return` refuse ended code only after a wait; no path reaches them after w352. | the same |
| C-201 | Over-eager: a top-level block is ended and inferred again whenever its compile's queue fails any use or waits, resting on the failure or not; its first module stays emitted in the JIT, unreached. | the same |
| 369 | An internal error in inference (`intersect(::WorldRange, …)`'s assertion) where tasks first use one failing member at once: 6 of 8 processes on `next`, 3 of 8 on `w352`. No wrong value. | `experiments/implementation/w352-review/` (branch `w352-review` 3f61a59f); `writeup/reviews/2026-12-22-w352.md` |
| 353 | The existential test's limits: a variable the match fixes and another place binds loosely is read at the match's binding (the member may be asked where the rule would not ask it); a `Union` object at two places counts as occurring elsewhere. | `experiments/implementation/w336b/README.md` |
| 344 | A verdict in a package's image is checked against plain Base; a session's against the build's replacements of Base (`_build_base()` does nothing in an image's build). Proposal: an overlay method table in every process. | `experiments/implementation/ne6/README.md` |
| 345 | The engine's pass infers frames that no edge and no split candidate reach (`ODECore`: 471 over four checks, mostly callbacks' methods at `::Any`); the verdict reads them, no entry's verdict changes; which call infers them is not located. | the same |
| 346 | `Val{(T, 1)}` is refused falsely: the table reads `apply_type` at the stand-in. | the same |
| 350 | The stand-in test's limits: past its budget it answers "holds" and the row is refused; past its depth (256) the process runs out of memory as plain Julia's does. | `experiments/implementation/ne6-review/` (V1, V2) |
| — | The raise rule reads a named builtin error (`FieldError`) as a raise on purpose; "a builtin's own error is not yet" holds only where the exception type is `Any`. A `:nothrow` effects override narrows the exception type to `Union{}` (`refine_exception_type`), so a callee so declared that raises reads as on purpose; only Base's code reaches it. | `writeup/reviews/2026-12-20-ne6.md` |
| T-207 | The present check's record does not reach a frame given to a finalizer. | the same |
| T-203 to T-206 | Rows the present check accepts and the bounds engine refuses (RS5, Q20, R2, R2B, R6). | the engine's design branches |
