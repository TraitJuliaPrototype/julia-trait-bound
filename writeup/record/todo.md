# Work queue

The work an agent can do: what is to be done, in what order, and the first step of each.

- **Only work an agent can do** (the user: "The work log should be more for things you can do."). What waits for the user is a question in [the open issues §1](../open-issues.md#1-questions-for-the-user). What needs a person from outside the project is not an item.
- **Each item has an ID, `W-n`,** stable and never reused. A new item takes the next free number (W-190).
- **Status:** running (who, in which tree), next, then (after which item), last.
- **Each item names its first step,** so that a session can start it without a plan of its own.
- **A closed item** (done, dropped, merged, deferred) leaves this page for [the ledger](../../attic/writeup/record/todo-closed.md), with its last row.
- **What is not here:** a question to decide is an open issue ([`../open-issues.md`](../open-issues.md)); an experiment is in [the registry](experiments.md); a decision is in [the decision log](decisions.md). A work item links them.

## The order

The aim is to go public with the design ([the decision log](decisions.md) §18, 2026-12-04). The items run in the order W-176, W-177; each change is judged by profiles (`experiments/implementation/e548/`). The deviations' items W-181, W-183 and W-188 follow, as their next steps say.

No item claims better steady-state speed. A slowdown found is recorded as a tension ([the goals](../goals.md) §3).

## Queue

| ID | Work | First step | Source | Status | Links |
|---|---|---|---|---|---|
| W-176 | **The evidence for going public, on the head:** the ODE program's speed against its plain twin; invalidations by unrelated loads; whole sessions against Python and plain Julia; each with a profile of where the time goes. | Read the evidence's current rows for each; run the smallest set that gives a current number per claim. | the user, 2026-12-04: "Over night explore the high value options for addressing the slowdowns [...] especially a principled way of closing internal parts of a package [...] The call site work, too... The overarching goal now should be to get to a point where we can go public with this design." | running (the main session) | [the evidence](../design/evidence.md); [the goals](../goals.md) |
| W-177 | **Easy to try:** a page and a script that build the changed Julia, install the library and run a demonstration session beside plain Julia. | Read `setup.md` and `intro/`; write `TRY.md` with a script. | the user, 2026-12-04: "Over night explore the high value options for addressing the slowdowns [...] especially a principled way of closing internal parts of a package [...] The call site work, too... The overarching goal now should be to get to a point where we can go public with this design." | `TRY.md` and `try/try.sh` written; run from fresh clones and a fresh depot on this machine, with every step passing but the build, which `PATCHED` skipped (`experiments/implementation/w177/`); a warm-up session per setting added; the build from a clone and another machine are not tested | `writeup/setup.md`; `writeup/intro/` |
| W-181 | **Strict mode refuses a pirate's membership before it exists; an image's memberships checked for calls too** (traits T-112). | Read TraitWorld `src/strict.jl` (`_declare_pirate!`, `_image_membership`) against traits §12.3. | the user, 2026-12-05: "Turn all points you raised right now under correctness, speed and caching, and what users will notice into work items. Work through the night [...] to try to close as many deviations as possible" | the image's part built (TraitWorld 443d226: a family's and an abstract member's membership read from its method's signature; gate `n67_strict_image_family`); next: refusing before the declaration exists | |
| W-183 | **The store across sessions keyed by content** (facts F-27). | Read facts §12 against `base/sessionstore.jl`; take the part of a content key that needs no relocation of machine code (a list's validity by the digests of the methods it rests on). | the user, 2026-12-05: "Turn all points you raised right now under correctness, speed and caching, and what users will notice into work items. Work through the night [...] to try to close as many deviations as possible" | next (large: a content key needs relocatable machine code, with compiler C-52) | |
| W-188 | **Forwarders belong to their method in reflection and redefinition** (compiler C-111, traits T-125). | Read `base/` forwarders (compiler §6.3) and `methods`' listing. | the user, 2026-12-05: "Turn all points you raised right now under correctness, speed and caching, and what users will notice into work items. Work through the night [...] to try to close as many deviations as possible" | the deletion's part built (TraitWorld 443d226: the deletion hook deletes the method's forwarders). Next: a choice of what reflection shows. Showing the forwarder (the signature as written) and leaving out the method at the kept forms where it is listed was tried in Base's `methods` and set aside: the library's suite, gate `f2_policy_flags` and the library's own reads of a function's methods find the method at the kept forms through `methods` | |
