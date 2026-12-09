# 2026-12-09: fully typed packages, from a design note to FT-6; handover

The chronology of the day and where a fresh session picks up. Never the only home of a fact: each rule is in its reference, each decision in [the decision log](../writeup/record/decisions.md), each number in [the evidence](../writeup/design/evidence.md) or [the registry](../writeup/record/experiments.md).

## The user's directives of the day

- On `println` in a trimmed program: record it as an open issue (272), build the global as a place and the warning, with a gate.
- The AOT goal: "a composable rule for compiling ahead". Recorded in [the goals](../writeup/goals.md) (G-6) and [open issue 273](../writeup/open-issues.md#4-design), with a decision row; a Fable review of it is `writeup/reviews/2026-12-09-aot-composing-goal.md`.
- The design discussion settled into [the design note](../writeup/plans/2026-12-09-fully-typed-packages.md) (25 rules): enforce means strict, warn means report; declared signatures on the public surface; a variable is parametric if no function is called on it; rule 15 by owner; rule 7's narrowed stand-ins per branch; `==` by two declared signatures; `length` by `HasTLength{L}` with `HasLength` an alias; Base made fully typed in place by declarations, not by a wrapper; the sections on inference and on loading and caching.
- "I like fully typed code much better than 'the deep class' as well, so wherever we can talk about the former rather than the latter we should." (In CLAUDE.md, "Writing".)
- **W-192**, the directive the work now runs under: "okay, add this to the designs note. I think given the absurd time that the compilation of this simple program is taking, I want you to start implementing the plan we have for the fully typed design. Any work we do on the performance of inference and compilation comes after we have that. Do not loop back to me, keep going until the design as stated is implemented. Do not consider the decisions documented in the design as absolutely unmutable, if something comes up that causes you to alter them, have an Opus agent review that suggestion and make decisions yourself."
- At the end of the day: "I want you to slowly wrap this up, as I need to safe some usage for the next days. There is no rush, have every agent work to a natural end point. Write up everything, write a handover note for a fresh session to pick up."

## What was done

- **Open issue 272 (`println` in a trimmed program):** the standard streams are made when the program starts; a global variable is a place; `IO` is a set by use in a closed build; the build warns where its script assigned a global the program assigns again. Gate `n78_trim_println` passes (E-568).
- **W-191 (the DataFrames and CSV binary)** is paused. `csvdf` builds with 0 errors and prints the session's output. The city report's build ran past an hour: a place of a wide type (`Any`, `BoundsError.a`) fed `Column`'s members by use through values the build does not follow. The profile and a fix candidate (julia `w191-prof` f0f34141a6, not merged) are in `experiments/implementation/e566/buildtime/`. The principled rule is now compiler §7.6's: a place not closed is refused (C-180), built by FT-6b.
- **W-192, the stages of [the implementation plan](../writeup/plans/2026-12-09-fully-typed-packages-implementation.md)**, each by an Opus agent in a tree of its own, merged and recorded by the main session:
  - FT-0: the audit tool (`experiments/implementation/ft-audit/`, E-569, E-570).
  - FT-1, FT-1b: the check's two defects; rule 15 by owner (the "no method" verifier kind, lifting, three lists). E-571.
  - FT-2: the opaque stand-in and the surface report; its findings reviewed (`writeup/reviews/2026-12-09-ft2-findings.md`).
  - FT-3: declared signatures (`@declare`, `TypeName.declared`, the caller's assertion).
  - FT-6: Base made fully typed in place (`base/declared.jl`, `Equatable`, `BoolLike`, the build's Base). E-572. Its six findings reviewed by an Opus agent (`writeup/reviews/2026-12-09-ft6-findings.md`); the decisions are in the references (writeup 2eff1ce).
  - FT-4: the package check and the boundary pass (traits §14.3). E-577: precompile ×7.3 to ×13 with the check, GT-39. Recorded in 37c7de8.
- **Merged heads:** julia `next` 58898c30b2 (FT-1, FT-1b, FT-2, FT-3, FT-6, FT-4), TraitWorld `unified` ac66e13.

## At the end of the session

- **Merged and green:** julia `next` 58898c30b2 (FT-1, FT-1b, FT-2, FT-3, FT-6, FT-4), TraitWorld `unified` a588ea8 (those and FT-5, with the fixes for gate n75). The gates on `next` with `unified` ac66e13: 123 of 123, stage gates 9 of 9 (`experiments/implementation/gates/logs/merge-ft4-gates.log`). With FT-5 merged, the first run failed n70 (C-179's race, intermittent) and n75 (FT-5's load callbacks, fixed); on the final heads, julia `next` 58898c30b2 and TraitWorld `unified` a588ea8: **125 of 125, stage gates 9 of 9** (`final-2026-12-09-gates.log`).
- **FT-5** (rules 17 and 19, library only): built, merged, recorded in traits §14.4 (T-184; open issue 278). Its precompile-cost control was not run.
- **FT-6b** (the decisions of the review of FT-6's findings): built on julia `ft6b` fef069ab0f and TraitWorld `ft6b` 9296a7b, **not merged**. Its status table, item by item, is `experiments/implementation/ft6b/README.md`. In short:
  - done: L-69, T-179 (the late load ends 0 of 121,399 plain instances), C-178 (with GT-40: 17 plain results narrow), T-178 (it held), C-181, C-182;
  - partly done: C-177 (the accessors and hints), C-180 (on `ft6b-c180`, off the head: as built it refused Base's own printing; a fix is designed);
  - diagnosed, not fixed: C-179 (the window found by a trace; the fix on `ft6b-n70`, unbuilt); a new hole C-190 (gate n88 fails);
  - not run: E-573.
  - Its round b3 on the head: FT-6's probes `show_default`, `atexit`, `sync` build trimmed with 0 errors and the session's output (`errmsg` 80 errors, `caught_typed` 110); the four demonstrators' programs (table, report, plot, ODE) build with 0 errors and print the session's output. Its gate suite, library tests and controls were still running at the end: `experiments/implementation/ft6b/logs/gates-b3.log`, `libtests-b3.log`, `controls-b3.log`.
- **Not merged, so `next` stays green:** with Base's `atexit` hooks back in Base (C-181), gate n70 fails 8 of 8 until C-179's window is closed.
- **Recorded:** the references (traits §7.3, §10.1, §10.4, §14, §14.1, §14.3, §14.4; compiler §2.7, §4.1, §4.8, §7.1, §7.5, §7.6, §9, §10.1, §10.4; lowering §2, §10), the deviation rows, GT-37 reduced, GT-38 to GT-40, open issues 275 to 278, E-573 registered, E-577, PE-38, the decision rows, Julia change rows 282.

## Where a fresh session picks up

Read [the work queue](../writeup/record/todo.md), W-192's row: the order is there. In short:
1. Read FT-6b's b3 logs.
2. Build julia `ft6b-n70` (C-179's reorder), run gate n70 eight times (`experiments/implementation/ft6b/n70repeat.sh`); then merge `ft6b` into `next`, decide GT-40, run the gates, record (retire L-69, T-178, T-179, C-178, C-181, C-182 as each is shown; Julia change row 283).
3. C-180: build the fix designed in FT-6b's README on `ft6b-c180`, then E-573 on `csvdf` and `city_report`. This is also the principled path back to W-191.
4. C-190 (gate n88).
5. Opus reviews of open issues 275 and 278 (each would change the design note).
6. FT-7 and FT-8 of the plan.
7. After W-192: GT-39 (the package check's precompile cost; proposal (a), one inference per entry), then W-191.

**Free IDs:** gates from n89 (n88 is FT-6b's, not in force yet; n93, n94 are FT-5's); E-574 to E-576 and from E-578; T-185; C-184 to C-189, then C-191; L-70; Julia change rows from 283; GT-41; open issues from 279.

**Agents:** at most two at a time (CLAUDE.md). Give each a tree of its own, its ID ranges, `ulimit -c 0`, and the rule that it does not edit `writeup/`; the main session records from its report.

## Pitfalls met today

- **Agents' IDs collide** unless each is given a range: FT-4 proposed T-178, T-179 and C-177, already taken; FT-6 took gate n85, FT-4's. Give each agent ranges of gates, E-, T-, C-, L- and Julia change rows in its prompt, and check them when recording.
- **Core dumps:** a library `ccall` against a C function whose arity had changed crashed gates' child processes, leaving 12 dumps (4.2 GB) in the workspace root. Agents run with `ulimit -c 0`.
- **A seeded worktree** symlinks `usr/share/julia` into the tree it was seeded from; repoint it (the playbook says how).
- **A log of hundreds of MB** blocked a push: truncate a log before committing it.
- **Merging two stages** that both changed `DeclaredResultInfo` (FT-1 and FT-3) needed a hand resolution: the 3-field struct with a 1-argument constructor.
- **A load callback outside the library's image** compiles at every package load: FT-5's two callbacks and a closure capturing a signature's `Type{…}` failed gate n75 after the merge (FT-5's own suite had not run it after its last fix). Fixed on `unified` (cd7d8df, 9100d18, a588ea8). A tool that lists every function the runtime or `Base.package_callbacks` calls without a precompile statement in `TraitWorld.jl` would find the next one before a gate does; not built.
- **Gate n70** (C-179) fails intermittently: a real race in the member hook's wait, not noise; run it 8 times when its area changes.
