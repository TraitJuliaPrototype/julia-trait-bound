# The findings list

**While the design documents are paused** (`CLAUDE.md`, 2026-12-20), this page holds what the stages find and the rule choices that change what users see. One line each, with its permanent ID and a link to where its case is: a stage's README, a review, or an open issue as it stood at the pause. At the catch-up each line goes to its home: a reference, a deviation row, an open issue, the ledger.

- **Before the pause:** `writeup/open-issues.md` and the references' Deviations tables as they stand. They are frozen, not deleted: their open items stay open.
- **The order of work** still follows the triage (`CLAUDE.md`): a wrong value or a hang on code a user writes gets a stage; everything else is recorded here and waits.
- IDs stay permanent and are never reused. Each stage gets its range from the main session.

## 1. Open, in the triaged class (a wrong value or a hang on user code)

| ID | What | Where its case is | Next |
|---|---|---|---|
| 331 | A member stored by `new` where no call needs its membership (`qnew`) returns its own result, in a session and a binary. Needs a rule: a store at a place typed by a set is a use of the stored member's membership (§3). | `experiments/implementation/w316/README.md`; the review of w316 F14 | a stage after w336b |
| 347 | A wide cache entry (`Tuple{typeof(nsp), Grow}`), live before a failed member's first use, serves the call after the failure. The instance is inferred `Int64` and returns `1.5`. | `experiments/implementation/w336-review/` (`prog/nsp347.jl`); `writeup/reviews/2026-12-20-w336.md` F1 (design `w336-review`) | w336b: the invariant of 342 |
| 342 | Reflection's matching (`code_typed`) caches an entry and notes nothing, so a later call of a failed member returns `1.5`. The invariant it needs: no cache entry serves a member whose check has not passed, so an entry is never wider than its call at a set's position. | `experiments/implementation/w336/README.md`; the review of w336 F6 | w336b |
| 308 (a) | Fully typed code invokes an instance compiled at a `@nospecialize` signature, which dispatches on every run; the fully typed bit misses it. | `writeup/open-issues.md` 308 | after w336b |
| 317 | `==` at `Equatable` can return `missing`: a member's `==` against another member is not judged. | `writeup/open-issues.md` 317 | after w336b |

## 2. Fixed on a branch, merge pending

| ID | What | Branch | Before its merge |
|---|---|---|---|
| 336, 337 | A member matched through a composite position was never noted; a vararg's wide cache entry served a failed call. | julia `w336` d43528698c; experiments `w336`; review `writeup/reviews/2026-12-20-w336.md` (design `w336-review`) | w336b: C-197's remainder (`uv2` raises where `next` returns 3; the test existential at a `Union` member's free variables), the review's F4 and F5 |
| 339, 340, 341 | The engine accepted 8 programs that fail at run time: its test for a stand-in answered "none" where it could not read further; a `Union{}` result at concrete types made code dead; a finalizer's body was not read. | the engine's stage ne6 (TraitWorld `ne6`), from `writeup/reviews/2026-12-20-ne5.md` (design `ne5-review`) | ne6's recheck by the ne5 reviewer |

## 3. Rule choices that change what users see

| ID | The choice | Who | Where |
|---|---|---|---|
| 348 | A call matched through a `Union` of sets rests on any one member of the `Union` that holds for the argument with no failed membership, not on all of them: `un(x::Union{Grow, Named})` at a member that passes `Named` and fails `Grow` returns. The same existential reading as C-197's fix. | mine (the main session, 2026-12-20) | built in w336b |
| — | At concrete types, a call into another owner's code that always raises is a fault where the raise is a no-method (`MethodError`, a lowered `convert` included), and no fault where it is deliberate (`throw`, `error`, an exception's constructor), as rule 7 of the fully typed packages says for a stand-in. | the ne6 builder's to state, mine | stage ne6 |
| 331 | Proposed, not decided: a store at a place typed by a set is a use of the stored member's membership, and a value read from such a place is refined past the set only where the member's check passed. | the review of w316 F14 | its stage |

## 4. Recorded, waiting (no stage)

| ID | What | Where |
|---|---|---|
| 338 | A failed check stays failed after the member's method is fixed; compiler §10.4 says a later method can make it pass. The text or the library is wrong. | `experiments/implementation/w316-review/` |
| 343 | The member lookup at dispatch's miss, where a call's types hold a member below their top level (`Int64` has 16 membership entries on its chain once the library is loaded). Its own share: `_gf_invoke_lookup` 1.33 % to 2.15 % of samples. The proposed per-function bit is sound only under the review's four conditions. | `experiments/implementation/w336/README.md`; the review of w336 F4 |
| C-196 | A box made where inference resolves Core's constructor at an abstract type that is no set never asks the hook (`TypeError`, not the member's error); no wrong value. | compiler's Deviations; `experiments/implementation/w316-review/` |
| C-198 | A passing member's call recreates a wide entry that a later dynamic call at the failed member is served by (`TypeError`); no wrong value. | the review of w336 F1 |
| 319 to 330, 332, 333 | The engine's open issues: completeness ("not yet"), its costs, its image and its tripwire's limits. | the open issues on the engine's design branches (`ne5-writeup`, `ne5-review`) |
| T-203 to T-206 | Rows the present check accepts and the bounds engine refuses (RS5, Q20, R2, R2B, R6). | the engine's design branches |
