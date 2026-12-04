# Work queue

The work an agent can do: what is to be done, in what order, and the first step of each.

- **Only work an agent can do** (the user: "The work log should be more for things you can do."). What waits for the user is a question in [the open issues §1](../open-issues.md#1-questions-for-the-user). What needs a person from outside the project is not an item.
- **Each item has an ID, `W-n`,** stable and never reused. A new item takes the next free number (W-174).
- **Status:** running (who, in which tree), next, then (after which item), last.
- **Each item names its first step,** so that a session can start it without a plan of its own.
- **A closed item** (done, dropped, merged, deferred) leaves this page for [the ledger](../../attic/writeup/record/todo-closed.md), with its last row.
- **What is not here:** a question to decide is an open issue ([`../open-issues.md`](../open-issues.md)); an experiment is in [the registry](experiments.md); a decision is in [the decision log](decisions.md). A work item links them.

## The order

The next iteration is done. W-173 runs; the order of work after it is a question for the user ([open issue Q-2](../open-issues.md#1-questions-for-the-user)).

No item claims better steady-state speed. A slowdown found is recorded as a tension ([the goals](../goals.md) §3).

## Queue

| ID | Work | First step | Source | Status | Links |
|---|---|---|---|---|---|
| W-173 | **Where the compiler compiled by facts spends its time, profiled; then the changes the profile supports** (E-548): Core's constructors owner-only, the start's missing instances in the image, declared results at the lattice's hot positions. | A `perf` profile of E-547's workload, A1 against C3, classed by innermost frame and phase. | the user, 2026-12-04: "Do this, but also don't speculate on hot paths and don't rely on overall timings, do proper profiling to figure out what is really happening and get evidence before speculating." | running (the main session, `wt/w171-julia`) | E-548; E-547; [GT-3](../open-issues.md#gt-3-the-compiler-and-base-are-compiled-plainly); open issues 265, 266 |
