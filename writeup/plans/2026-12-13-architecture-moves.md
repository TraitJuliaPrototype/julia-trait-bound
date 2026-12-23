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
   - **Its design stage is done:** [the design](2026-12-18-fta3-record-of-calls.md), revised after [its Opus review](../reviews/2026-12-18-fta3-design.md) (E-596, E-597). Steps (e), the mode value, and (a), the record in shadow, are built and merged after [their Opus review](../reviews/2026-12-19-fta3a.md) (E-598). S3, S4 and step (b), `fully_typed`'s root causes from the record, are built and merged after [their Opus review](../reviews/2026-12-19-fta3b.md) (E-599 to E-603). Open issue 294's rule is merged after [its review](../reviews/2026-12-19-f294.md). Stage fc1, the first part of step (c)'s preconditions, is merged after [its review](../reviews/2026-12-19-fc1.md). Compiler C-192 and C-193 (an inlined body's result unchecked at a declared result, in builds and in sessions) are fixed and merged after [their review](../reviews/2026-12-19-c192.md). W-194, the build's queue bounded as a recursion (open issue 302, C-194), is merged after [its review](../reviews/2026-12-19-w194.md). W-196, the member queue bounded as a recursion (open issue 305), is merged after [its review](../reviews/2026-12-19-m305.md). W-197 (the library's hooks in a build's process, open issue 312) and W-198 (the member check at Base's declared sets, open issue 314) are merged after their reviews. Next, by the triage (the user, 2026-12-19): move 2's design and probe; then the defects of the triaged class (open issues 308 (a), 316, 317); W-195a's tool fixes.
   - **Deferred** (the user, 2026-12-19: "I like your recommendation on triage and skipping ahead for the probe."): step (c), its remaining preconditions (open issues 286, 290, 298 to 300) and step (d) wait until move 2's probe has decided whether the package check's engine changes; the record and the mode value stay as built, in shadow.
4. **Move 2** (stage FT-A2), **next, its design and probe ahead of the rest of move 3**; probe first: the stand-in as a concrete type with opacity in the transfer functions, or as a fresh trait with one unknown member, settled by a probe. Then the review's migration (§5.3): the lookup under the bound and the builtin table inside the present check, with the second reading kept as a comparison that must find nothing; assumed memberships for every bounded variable; narrowing in the pass; the stop at every other owner's function, with obligations as check instances; the check's own frames. One-directional gates at each step: nothing that passes fails to build.
5. **Move 4's measurement** (the tails under `all`) beside the stages above, as a short job of one of them; its flag row before anything is built.
   - **Beside it, the probe of one policy per method** (W-193, E-595, [open issue 285](../open-issues.md#facts-and-ownership); the user, 2026-12-18: "record the probe and record that we will want to revisit this at some point soon"): under `all`, the compiler plain and every other method compiled by facts whoever reaches it. It rests on the same premise as move 4 (Base compiled by facts), and it does not touch compiling ahead.
6. **The surface's remaining tiers:** containers with `Hashable` and `Comparable`, then `string`.
7. **FT-7, the porting path,** on the engine that stays.
8. **Move 5** (a build that infers once from the verdict) **is refuted by its own criterion** (2026-12-23; [the design and its probe](2026-12-23-build-on-the-verdict.md), [the review](../reviews/2026-12-23-build-on-the-verdict.md)): on `csvdf` one pass makes 9 times the instances and misses 271; the gain is at most 1.6 s of the ODE's 89 s. The build keeps its rounds. In its place, in this order:
   - the verdict says whether each passed entry builds ahead (stage b5s1);
   - beside it, the two tests that can show the check itself wrong: a package written without knowledge of the engine (`Statistics`), and the check against its alternative, a build at each member, on composing failures (branch `arch`);
   - **the decision on the check is the user's** (2026-12-23, the user: "When it comes to making the decision on the check, come back to me with the evidence."). The question: does "fully typed" mean that an entry holds at the bound (rules 9, 15, 16, 18), or that it builds at every declared member, with the reading at the bound asked for by the author? The evidence: [the first two tests](../reviews/2026-12-23-check-against-its-alternative.md), and a port along rule 20's path (branch `arch2`, running). The user's rule of the same day, that fully typed is a property of the package ([the design](2026-12-09-fully-typed-packages.md) §1), leaves the reading at the bound as the only one of the two that can define it; what is open is whether it is practical: the surface's size, and what a port costs. Until then nothing is built that rests on either answer, and the engine stays off by default;
   - **Answered (2026-12-23): the check at the bound stays** (the findings list, §3, with the user's words). Next: stage chk1 repairs its false refusals, the functions handed to other code first; then packages in ordinary style end to end: they pass, build ahead together at members one of them brings, and loading more ends none of their cached code.
   - then, if the check stands, one rule for `compiled_for` and callbacks: a call at a value known only by its bound is settled by the callee's declared signature.
   
   W-191 follows.
9. **FT-8,** the claim's gate.

Each stage: one Opus agent, its own trees. Which stages get a review by another Opus agent: `CLAUDE.md`, "What gets a review".

## How the work is structured

Adopted (the user, 2026-12-13: "Also adopt your suggestion for how to structure the work."). The aim: build the moves at the least cost in tokens without committing to a bad architecture. A cycle of build, review and merge costs about 1 to 1.5 million tokens; a design found wrong after its merge costs another cycle.

1. **A reviewed design before a big build (moves 2, 3, 5).** One Opus agent writes a short design: the interfaces, the invariants, the stop criterion, and a probe of a few corpus rows that settles the open question (move 2: the two forms of the stand-in on about ten rows and `TableCore`; move 3: the record's schema and the order in which the readers move). A second Opus agent reviews the design. Only then the build. Move 1 needs no design stage: the Fable review specifies it (§4.4, §4.5).
2. **No shadow mode for the new engine** (the user, 2026-12-19: "Would that give evidence we need? Could we instead give up shadow mode (especially since the thing it it shadowing is wrong anyway) and build the new engine, and postpone completeness?"): the bounds check and the build that consumes it are built as a new engine, behind a switch, for modules in a fully typed mode, with completeness postponed (what it does not handle yet is refused, named and counted). Its evidence is against the ground truth, not against the engine it replaces: the must-refuse corpus refused, every package that passes builds, every binary equal to its session, the record against the compiled code (the oracles), the costs against plain Julia. The present engine is frozen as it is, the default until the new one replaces it, and is removed in one stage then. What follows of this point held for the moves before.
   **Shadow mode** (moves 1 and 3). A new mechanism is built beside the one it replaces; both run, and each disagreement is logged with its case. The switch comes when the log is empty on the corpus and the two cores (for the package check, in the gate's one direction: nothing that passes fails to build). Removing the old mechanism is a small stage of its own after the switch.
3. **Stop rules.** Each design states its kill criterion. An agent that meets it stops and reports; it does not repair at the case.
4. **A tiered test matrix.** Every change: the corpus and the gates. A change to the compiler or the verifier: also the four trimmed builds. The merge candidate: the ODE port's suite, the forks' session check and NetworkDynamics' subset, once.
5. **One Fable checkpoint** after moves 1 and 3, before move 2's engine switch, in place of a Fable review per stage. Which stages get an Opus review: `CLAUDE.md`, "What gets a review".
6. **The model for the job** (the user, 2026-12-13: "Please also adopt your suggestion on which model to use for what"): Opus for designs, compiler and runtime work, the library's mechanisms and every review; Sonnet for recording a merged stage, running suites and collecting logs, and measurements whose scripts exist. One agent at a time either way.
7. **A thin main session.** It directs, decides and writes the design text; it hands an agent a short packet (the design, the stage README, the commit range), not the whole record to read again.
8. **Velocity and token spend** (the user, 2026-12-19: "Do all of this."): small stages with a probe table per predicate; oracles in a script at every stage and merge; numbers tied to logs; one reviewer per move for routine stages, a fresh one for a rule's change or a switch; a builder and a reviewer side by side; Sonnet for the mechanics; a merge script; the next stage seeded from the merged stage's tree. The rules: [the playbook](../record/playbook.md) §7.

## Where timing and profiling are needed

The moves replace the mechanisms whose costs today's profiles describe (the user, 2026-12-13: "Given that we expect the run time characteristics of the whole work to change completely after the moves, also consider where agents actually need timing and profiling information."). A timing of a mechanism about to be replaced is stale when the stage after it lands.

- **Counts in place of timings wherever the question allows.** Instances inferred per check, replays per load and their kinds, invalidations, `statediff` and `cachecheck`, uses outside the surface, entries not fully typed. Counts are deterministic: one run, no idle node, no two runs to agree. They are the guards of every stage.
- **A timing where a number decides:**
  - move 2's probe: the bounds check's cost per entry against plain inference of the same methods, on probe 3's harness (an order of magnitude decides, one run);
  - move 4: the tails of code that is not fully typed under `all`, which is the move's question;
  - move 1's and move 5's results, once each at the end against plain Julia: the load against Dates alone, the city report's build.
- **Profiling only to fix a slowdown in a mechanism that stays,** after its switch: CLAUDE.md's rule (profile before speculating) applies to the engine that will remain, not to the one being replaced.
- **No longer per stage:** the package check's precompile cost before and after each tier (GT-39 waits for move 2's switch, then is measured once on E-584's harness); load profiles before move 1 lands; the image's growth under the present check (T-194's remainder goes with move 2's own frames); warm and cold pairs.
- **Run time of compiled code (G-2)** is not what the moves change: the four trimmed builds' outputs are compared at every compiler change, and one run-time benchmark of the ODE program runs at move 5's merge, which changes code generation.
- **The campaign** (every demonstrator, the sessions, the ports' loads) runs once after the switches, at the freeze, as CLAUDE.md's rule for campaigns says.

| Move | Design and probe | Design review | Build in shadow | Review before the merge | Switch and removal |
|---|---|---|---|---|---|
| 1 | — | — | ✓ | ✓ | with the build |
| 3 | ✓ | ✓ | ✓ | ✓ | a small stage |
| 2 | ✓ (two forms of the stand-in) | ✓ | ✓, in the review's steps | ✓ | a small stage |
| 4 | the measurement only | — | — | — | the flag row |
| 5 | ✓ (after FT-7) | ✓ | ✓ | ✓ | a small stage |

## What would change the plan

The ports prove and develop the design; they do not constrain it (the user, 2026-12-13). What a port cannot follow is a finding: an open issue with the case, the rule that blocks it and a proposal, decided like any other change.


- Move 2's probe: neither form of the stand-in refuses every must-refuse row while every package that passes builds (the gate's one direction). Then the present engine stays, with move 3's record under it.
- Move 4's tails: code that is not fully typed losing measurably under `all`. Then the product setting stays a choice.
- The bounds check's engine: where default deny at a stand-in cannot be held from an `AbstractInterpreter`, the engine moves into Julia's compiler, as a stage of its own (the user, 2026-12-20: "If you have to, do theove into the compiler"; [the decision log](../record/decisions.md) §19).
