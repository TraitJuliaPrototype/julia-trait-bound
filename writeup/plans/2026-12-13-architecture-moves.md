# The architecture moves: a plan

**Status:** adopted (2026-12-13), being implemented (W-192). Not normative: the references are, as each move lands.

**Asked by the user (2026-12-13):** "Go ahead with all of these as you and the reviewer suggested.", after [the Fable review of the architecture](../reviews/2026-12-13-architecture-fable.md) (§8, its ranked moves and their order) and the main session's account of their trade-offs.

## What the moves are

The design's rules stay. The moves replace mechanisms that enumerate, case by case, what a rule can state once.

| Move | What it replaces | The review | The trade-off taken |
|---|---|---|---|
| 1. Ownership over every pair a declaration makes; the load's rule on pairs; dispatch's state and cache guards by what could join | the supertrait channel (probe 1); the walk's updates of fast paths and interferences; the cut's (C) | §4 | declarations accepted today are refused; the ports change to follow, each declaration a pair its declarer does not own a porting task |
| 2. A bounds check: one typing pass per method, stand-ins with assumed memberships, opacity in the transfer functions, narrowing in the pass, no other owner's body read | the package half of the closed check, the boundary pass, the stand-in walk, narrowing by levels, rule 10's judge | §5.3 | the package check is sound for the build, not complete (the user, 2026-12-13: "the guarantee we want is fully typed code builds, not 'only fully typed code builds'"): the gate is one-directional, every must-refuse row refused and every package that passes builds in FT-8's programs; a refusal of code that would build is porting cost, counted, each explained by its bound in the message; the program's check stays the build's own; tests by dispatch and lowered code (broadcasting over an open element type) are refused earlier, so porting leans on the surface's tiers |
| 3. One record of each inferred call, one mode value, verdicts as check instances | 17 readers of "what does this code call"; the join by line; the reach tables; about 25 global switches | §2.4 | the record is a second product of inference to keep stable; verdicts read code before the optimizer, which changes those an inlining decided (open issue 251) |
| 4. One setting for users (`all` with the store); an owner is one image, each late-loaded standard library its own | the product setting as a choice; GT-8's two causes | §7.2 | touches Base's guarantee for plain code: flagged before it is built, the tails of code that is not fully typed measured first |
| 5. The closed build as infer once, count the members, generate | the rounds and the per-frame tables of members by use | §5.4 | the inferred split stays for code that is not fully typed, as an optimization after the count, never deciding the members |

Moves 6 to 8 of the review (strict mode asking the insertion; one `check` and one report; BaseTraits' memberships in the system image) follow when the moves they rest on are built.

## The order

The review's order (§8), with the surface's tiers and the porting path placed:

1. **FT-T2's merge** (the numeric tier), under way.
2. **Move 1** (stage FT-A1). Ownership over pairs as the rule; the declarations it refuses in the library, the ports and NetworkDynamics are listed, and each port changes to follow (a newtype, the owner's declaration, a stakeholder's form where the references give one); cache guards by "could join" (probe 4, R11, `tools/cachecheck`); fast paths and interferences by "could join" (`statediff` against the full walk); the walk only for older-older pairs; each load against plain Julia. [Open issue 284](../open-issues.md#4-runtime-and-measurements).
3. **Move 3** (stage FT-A3): the record beside the present readers, compared on the corpus and the two cores; `fully_typed`'s root causes from it; the verifier on it; verdicts as check instances; the mode value.
4. **Move 2** (stage FT-A2), probe first: the stand-in as a concrete type with opacity in the transfer functions, or as a fresh trait with one unknown member, settled by a probe. Then the review's migration (§5.3): the lookup under the bound and the builtin table inside the present check, with the second reading kept as a comparison that must find nothing; assumed memberships for every bounded variable; narrowing in the pass; the stop at every other owner's function, with obligations as check instances; the check's own frames. One-directional gates at each step: nothing that passes fails to build.
5. **Move 4's measurement** (the tails under `all`) beside the stages above, as a short job of one of them; its flag row before anything is built.
6. **The surface's remaining tiers:** containers with `Hashable` and `Comparable`, then `string`.
7. **FT-7, the porting path,** on the engine that stays.
8. **Move 5,** on `csvdf` and the city report (E-573's programs); then W-191.
9. **FT-8,** the claim's gate.

Each stage: one Opus agent, its own trees, a review by another Opus agent before its merge (the Fable review of 2026-12-11, §5).

## What would change the plan

The ports prove and develop the design; they do not constrain it (the user, 2026-12-13). What a port cannot follow is a finding: an open issue with the case, the rule that blocks it and a proposal, decided like any other change.


- Move 2's probe: neither form of the stand-in refuses every must-refuse row while every package that passes builds (the gate's one direction). Then the present engine stays, with move 3's record under it.
- Move 4's tails: code that is not fully typed losing measurably under `all`. Then the product setting stays a choice.
