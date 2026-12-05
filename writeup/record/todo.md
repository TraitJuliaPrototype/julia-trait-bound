# Work queue

The work an agent can do: what is to be done, in what order, and the first step of each.

- **Only work an agent can do** (the user: "The work log should be more for things you can do."). What waits for the user is a question in [the open issues §1](../open-issues.md#1-questions-for-the-user). What needs a person from outside the project is not an item.
- **Each item has an ID, `W-n`,** stable and never reused. A new item takes the next free number (W-178).
- **Status:** running (who, in which tree), next, then (after which item), last.
- **Each item names its first step,** so that a session can start it without a plan of its own.
- **A closed item** (done, dropped, merged, deferred) leaves this page for [the ledger](../../attic/writeup/record/todo-closed.md), with its last row.
- **What is not here:** a question to decide is an open issue ([`../open-issues.md`](../open-issues.md)); an experiment is in [the registry](experiments.md); a decision is in [the decision log](decisions.md). A work item links them.

## The order

The aim is to go public with the design ([the decision log](decisions.md) §18, 2026-12-04). The items run in the order W-174, W-175, W-176, W-177; each change is judged by profiles (`experiments/implementation/e548/`).

No item claims better steady-state speed. A slowdown found is recorded as a tension ([the goals](../goals.md) §3).

## Queue

| ID | Work | First step | Source | Status | Links |
|---|---|---|---|---|---|
| W-174 | **The call site's cache for methods that do not specialize** (PE-34): a dynamic call whose method's cache entry is not a leaf signature searches the method cache each time (160–940 cycles against 70–80). Let such an entry into the per-site cache where it is valid for every argument it matches. | Read `jl_lookup_generic_`'s insertion rule (`src/gf.c`); build on julia `e547`; measure with the dispatch profiler's cycles (E-548) on the compiler by facts and on a port's session. | the user, 2026-12-04: "Over night explore the high value options for addressing the slowdowns [...] especially a principled way of closing internal parts of a package [...] The call site work, too... The overarching goal now should be to get to a point where we can go public with this design." | done (E-549: built, correct, not taken into `next`; PE-34) | PE-34; E-548 |
| W-175 | **A principled way of closing a package's internal parts:** the constructor of a type a module neither exports nor declares `public` is owner-only where the module's functions are (open issue 265); a type's owner may declare it; whether Base's non-public functions are owner-only (flagged: a change to Base; a census of the methods it would make pirates first). | The census of methods of Base's non-public functions defined outside Base, in the ports' environments. | the user, 2026-12-04: "Over night explore the high value options for addressing the slowdowns [...] especially a principled way of closing internal parts of a package [...] The call site work, too... The overarching goal now should be to get to a point where we can go public with this design." | constructors in the references (Planned, F-26); Base's internals a question for the user (Q-3); merging the constructor rule into `next` next | open issues 266, Q-3; E-547; E-548; E-549 |
| W-176 | **The evidence for going public, on the head:** the ODE program's speed against its plain twin; invalidations by unrelated loads; whole sessions against Python and plain Julia; each with a profile of where the time goes. | Read the evidence's current rows for each; run the smallest set that gives a current number per claim. | the user, 2026-12-04: "Over night explore the high value options for addressing the slowdowns [...] especially a principled way of closing internal parts of a package [...] The call site work, too... The overarching goal now should be to get to a point where we can go public with this design." | running (the main session) | [the evidence](../design/evidence.md); [the goals](../goals.md) |
| W-177 | **Easy to try:** a page and a script that build the changed Julia, install the library and run a demonstration session beside plain Julia. | Read `setup.md` and `intro/`; write `TRY.md` with a script. | the user, 2026-12-04: "Over night explore the high value options for addressing the slowdowns [...] especially a principled way of closing internal parts of a package [...] The call site work, too... The overarching goal now should be to get to a point where we can go public with this design." | `TRY.md` and `try/try.sh` written and run once in the workspace; a run from a fresh clone on another machine is not done | `writeup/setup.md`; `writeup/intro/` |
