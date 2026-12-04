# Work queue

The work an agent can do: what is to be done, in what order, and the first step of each.

- **Only work an agent can do** (the user: "The work log should be more for things you can do."). What waits for the user is a question in [the open issues §1](../open-issues.md#1-questions-for-the-user). What needs a person from outside the project is not an item.
- **Each item has an ID, `W-n`,** stable and never reused. A new item takes the next free number (W-173).
- **Status:** running (who, in which tree), next, then (after which item), last.
- **Each item names its first step,** so that a session can start it without a plan of its own.
- **A closed item** (done, dropped, merged, deferred) leaves this page for [the ledger](../../attic/writeup/record/todo-closed.md), with its last row.
- **What is not here:** a question to decide is an open issue ([`../open-issues.md`](../open-issues.md)); an experiment is in [the registry](experiments.md); a decision is in [the decision log](decisions.md). A work item links them.

## The order

The next iteration is done. W-172 runs; the order of work after it is a question for the user ([open issue Q-2](../open-issues.md#1-questions-for-the-user)).

No item claims better steady-state speed. A slowdown found is recorded as a tension ([the goals](../goals.md) §3).

## Queue

| ID | Work | First step | Source | Status | Links |
|---|---|---|---|---|---|
| W-172 | **Base, the standard libraries and the compiler compiled by facts: what it costs** (E-547). A system image written under the test bed; the compiler compiled by facts, with and without results asserted at its hot dynamic call sites; the compiler's instances a load ends; the deep-G2 share of what a session compiles. | Build julia `e547` (two switches on `next`) in `wt/w171-julia`; the image under `all` by the last image stage's command. | the user, 2026-12-04: "Register this as an experiment and then do the experiment." | running (the main session, `wt/w171-julia`) | E-547; [GT-3](../open-issues.md#gt-3-the-compiler-and-base-are-compiled-plainly); [PE-23](performance-explorations.md) |
