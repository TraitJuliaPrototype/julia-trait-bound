# A member's check as instances of its calls (traits T-129)

**Status:** adopted, third version (2026-12-06), with the five corrections of the second review's addendum. Reviewed twice the same day: [the first review](../reviews/2026-12-06-member-check-definitions.md) (rework; its §4, R0 to R2), [the second](../reviews/2026-12-06-member-check-definitions-2.md) (revise; its §4, S0 and R0 to R2 reshaped). This version takes the second review's §4 and answers each of its findings (§9). Work item W-190 (the user: "Do this and keep working on it until everything is closed. Have a Fable agent review plans for large work.").

## 1. The rule and the gap

[Traits §5.10](../reference/traits.md#510-checks), [facts §11.2](../reference/facts.md#112-strict-mode), [compiler §6.7](../reference/compiler.md#67-the-definition-time-check): a member's check is kept as code is, with its edges, kept by an image and validated at its load; a definition that would end it is judged by inferring the call again with it, before it is visible; what the walk misses is found after the definition.

The library today:
- infers each checked call apart (`Base.infer_return_type`: the top frame plainly, callees under their own policy; for a method compiled by facts the frame is cached nowhere, facts F-24) and keeps its own records (`_CHECKED_RESULTS`);
- judges a later definition by one intersection per record (`_check_membership_calls`): the operation's own methods only;
- misses a method below the body, a deletion of the serving method, a constant, and at a load a session method that takes the call unless strict mode is on (the reviews' probes A1 to A9, K1 to K3, P1, P5, P6, P11).

## 2. S0: a supertrait's operation has its declared result (built first)

`_declared_result` read the operation in the member's trait's contract; a supertrait's operation is not there, so 14 of the 41 records of TraitTables with TraitCSV had no declared result and were never judged (the second review, finding 3, P11: `supop(::M) = "sup"` accepted at a member of the subtrait). The fix reads the contract the operation belongs to (the record's contract's trait). Test: `test/recheck.jl` "a supertrait's operation". A gate counts the records whose declared result reads `nothing` after the ports load: 0.

## 3. R0: the check instance is an instance of the call

- **One CodeInstance per checked call** `op(member, args…)`, under a cache owner of its own: the symbol `:member_check`, the same object in every session and image, so that an image's check instances are found after its load (the addendum, 3). Its one edge is the serving instance's CodeInstance, at the call's signature; its result is the serving instance's result; its backedges are stored. It is a caller of the call, as `codeinst_as_edge`'s instances and `return_type`'s plain answers (facts §7.1) are. It never runs: no dispatch or inference asks its owner. The owner is the mark: no flag bit (the second review, finding 6 (g)).
- **Where no single method serves the call** (the serving method deleted with no fallback, or an ambiguity), the check instance's edge is the method table's at the call's signature: the method that serves the call again, or one that makes it ambiguous, ends it (the addendum, 2, P12). R1's test is "exactly one method serves the call, and its result is within", not the result alone: an ambiguous call infers `Union{}`.
- **The serving instance is the method's own,** of its policy: the code the call runs. This is the references' wording (traits §5.10, facts §7.2) and open issue 157's (c).
  - Before choosing, the verdicts are counted on the three ports (E-559 (a)): the records whose method's own instance is outside the declared result where the plain frame is within. The second review counted 0 of 27 on TraitTables with TraitCSV (P10). TraitMakie's `MappedColors` was 157's case; its `limits` is owner-only now, a fact, typed by the method's result (E-458).
  - **If the count is 0 on the three ports:** the method's own instance. K1's shape (a run-time site in the body, its result `Any`) then fails its check, as traits §5.10 says it should ("the fix is the member's inference").
  - **If a port's member fails:** the case is recorded at open issue 157 with its count, and the check instance falls back to the plain top frame for that call only where 157 (a) or (b) is not yet built. The fallback is a tension (§7, GT-a).
- **Why Julia ends it at every event** (verified by hand in the second review's P8): a more specific method of the operation, the serving method's redefinition and its deletion invalidate the callers of the serving specialization, and the check instance is one; a method below the body ends the serving instance and through it the check instance; a later membership's replay ends the loser's instances; a constant or binding change ends what reads it. An unrelated method ends nothing.
- **An image keeps the check instances made while it was built in a list of its own** (`jl_member_check_instances_here`, beside the passed pairs of compiler §10.4), not by flags and not by the rules for external code (finding 2). The writer writes them with their edges; a load validates them with the image's other code. Where the serving instance lives in another image (the system image's five of TraitTables with TraitCSV), the check instance names it as an edge, as any external edge.
- **At a load,** after validation, each record of an activated membership whose check instance is missing or ended is given one again: the serving instance is looked up in the session's world and the check instance made (an inference only where no serving instance is valid). The gate: after `using` of the ports, every record has a valid check instance (41 of 41 on TraitTables with TraitCSV).
- **The entry:** `Compiler.check_instance(sig, world)::CodeInstance`: the serving instance by the method's own policy (`typeinf_ext` with the method's policy, cached as code), then the check instance under `CheckOwner`, found by its own owner first. A test: the check instance before and after the method ran is the same verdict.
- **The library's records become an index:** check instance → (member, trait, operation, declared result). They find nothing by themselves.
- **`_check_membership_calls` stays** as the refusing judge at depth 0: it refuses an operation's own method before it exists, so that the old method stays in force, and it carries the calls a membership fixes (traits §5.11). It needs no view. It goes only once R2 refuses in general (the addendum, 1).

## 4. R1: the runtime calls back where a check instance ended

- **The runtime** keeps a list of ended instances of `CheckOwner`, with the kind and the cause where known (`:definition`, `:deletion`, `:membership`, `:binding`, `:validation`, `:other`), filled by `invalidate_code_instance` (and at a load by validation's cleanup stage, where the root's worlds are set: finding 4 (f)). It has its own switch, on whenever the library is loaded, apart from the pirates' report (finding 4 (d)).
- **One callback** (`jl_set_check_ended_hook`): called after the world of the change is published, outside every lock, where the list is not empty: after a method's insertion, a deletion (after it, not the deletion hook before it: finding 4 (a)), a membership, a binding change, an image's activation and validation. A callback made while a callback runs is queued, not nested. It takes the entries of its change and every older one, so that an ending with no callback point of its own is taken at the next (the addendum, 4).
- **The library, for each ended check instance** (the whole list, before acting: finding 4 (g)):
  1. makes the check instance again (`check_instance` in the latest world);
  2. compares its result with the declared one, and the ended instance's own result with it (finding 4 (h));
  3. acts:
     - within: done;
     - outside, where the ended one was within, after a **definition in the session**: the method is deleted and `ImplementError` raised, saying it was found after the definition; the check instance is made again after the deletion. While an image is built (no deletion possible), the error raises and fails the build;
     - after a **definition by an image's activation**: the method is left inactive where the runtime allows it, else reported with a warning, as traits §5.10 says for an image's method (finding 4 (i));
     - after a **membership's declaration**: the membership is taken back (`jl_delete_membership`) and `ImplementError` raised;
     - after a **deletion, a binding change, validation, other**: reported with a warning naming the member, the operation, the call and both results; each call through the trait asserts its result (§7.9);
     - outside where the ended one was outside already: no new report (an old fault, already warned).
- **The invariant,** after each callback: every record has a valid check instance. A gate checks it after each case of §6.
- **R1's two limits:** a method found after its definition was visible for one world; a refused redefinition does not restore the method it replaced. Both are a tension (§7, GT-b). R2 keeps them to R2's misses.
- Threads: the list is one per process; each entry carries the world of its change, and a callback takes the entries up to its own change's world.

## 5. R2: a reporter first

- **The finder:** strict mode's walk over backedges (`_winning_fact`), from the specializations the method would take over and the method table's backedges, up to an instance of `CheckOwner`; not pruned by the deep class; with the lookup's own answer in place of `_would_win`, keyed by the function's type. Timed against the forward index of the first version (E-560); the cheaper one is kept.
- **The judge:** the native interpreter with a method-table view that adds the method (or an image's methods together), the serving method's policy, an ephemeral cache, no backedges. It answers **"not judged"** where its inference evaluated a call concretely or semi-concretely, and below a callee of the other policy (the crossing drops the view: finding 5).
- **As a reporter:** it judges and logs its verdict beside R1's; R1 decides. It refuses before the definition only once the differential gate (`gates/n71_check_judge.jl`: the reviews' cases, P3c among them, random method sets, the ports' files evaluated again) shows 0 refusals that Julia's inference after the definition contradicts. Until then T-129's refusal before the method exists is R1's, with its limits, and the reference says so.

## 6. Tests and gates

- `test/recheck.jl`, `test/check_instances.jl`: S0; A1 in plain code and in a `@trait_module`; K1 (refused at the declaration under the method's own policy); A2, A3, a constructor; the two-line order (`helper(::S) = helper2(s)`, then `helper2(x) = "two"`); a redefinition at the same signature within the result; a more specific method, the serving method redefined, the serving method deleted with a wider fallback (P6); a later membership (A6); a constant (A8); a supertrait's operation; an image's member whose call a session method takes (reported at the load).
- Gates: n71 (the judge, as a reporter's agreement count), n72 (every record has a valid check instance after the ports load and after each case; and the instances made again at a load, 0 where nothing ended: the addendum, 5), n36 (the new code in the library's image, behind run-time sites), n15 (the method's code stays of its policy), n24 and n70 unchanged.

## 7. Tensions recorded with the plan

- **GT-a** (only if the count of §3 is not 0): a check of the plain top frame for some calls (the ports pass) against "the check is the code that runs" and stable caches (a plain check instance is ended by any load that adds a method at an abstract call in its body). Proposal: 157 (a).
- **GT-b:** R1's refusal after the definition (simple, complete where Julia's edges are) against "the method does not exist": visible for one world, a replaced method not restored. Proposals: R2 refusing once its gate allows; a runtime that restores a replaced method (an alternative, not built).
- GT-33's proposal (drop run-time checks on T-129's strength) is narrowed to what R1 gives: a result outside is refused or reported, not prevented.

## 8. Cost, with registry rows before the runs

- **E-559 (S0, R0):** (a) the verdict count of §3 on TraitTables with TraitCSV, TraitMakie and the ODE port; (b) the check's cost, attributed (the library's timers), with the instance cached and optimized (expected to rise against today's unoptimized frame; above 2× of the check's own time at a declaration, the plan reconsiders); (c) the check instances an unrelated load ends (StaticArrays after the ports); (d) the images: the instances added, bytes, the build's time. Baseline: plain Julia's load of the same packages, and the library before the change as a regression control.
- **E-560 (R1, R2):** the callback's attributed time at a definition that ends nothing, at one that ends a check instance, and at an unrelated load; the walk against the index on the same load; the default mode, strict mode, the setting `all`, each once. R1 above 1 % of the unrelated load in the default mode is a tension.

## 9. The second review's findings, answered

| Finding | Where |
|---|---|
| 1. R1 blind at the dispatch to the serving method | §3: the check instance is a caller of the call, under its own owner; `_check_membership_calls` removed |
| 2. Images do not keep the marks | §3: a list of its own; the load gives each record its instance again; gate n72 |
| 3. A supertrait's operation | §2, built first |
| 4. R1's bookkeeping | §4: one callback after the change, every kind, its own switch, validation's cleanup stage, the invariant, the ended instance's own result, an image's method |
| 5. R2's argument | §5: "not judged" at evaluated calls and below a crossing; a reporter until its gate is 0 |
| 6. R0's entry, proof, count | §3: the method's own instance after a count; the entry finds its owner first; the proof claim dropped (G1's exception stands) |
| 7. References | §10 |
| 8. Cost | §8 |
| 9. Smaller | the mark is the owner; records by instance; `Union{}` accepted as §5.10 says; threads in §4 |

## 10. Changes to the references, with the part that builds each

- Traits §5.10 (the check instance; the events; the refusal after and its limits; R2 as a reporter; the recursion sentence), §5.11 (the fixed calls, still judged before), §11.3 (the messages), §12.3 (the load's report in every mode).
- Facts §7.2 and F-24 (the check reads the method's own instance), §11.2 ("one mechanism": the walk reports, Julia's invalidation finds, the callback decides).
- Compiler §2.3 (an owner beside the policies' instances), §6.7, §9 (the image's list), §10.1 and §10.2 (the callback, its switch).
- Lowering §11 and §13. `design/julia-changes.md`, the glossary ("check instance"), goals.md §3 (GT-b, and GT-a if needed), open issues §2.
- Decision rows marked mine: the owner, the method's own instance, the callback's actions, R2 as a reporter.
- The alternatives: the forward index of the first version (1.2 ms; kept or dropped by E-560's comparison with the walk), the plain instance under Julia's own owner (the second version), a flag bit as the mark, a runtime that restores a replaced method.

## 11. Order

S0 (built). Then E-559 (a), the count on TraitMakie and the ODE port (TraitTables with TraitCSV: 41 of 41 within, the addendum). Then R0 with gate n72; then R1 with its tests; then R2 as a reporter with gate n71. Each part commits with its tests, its reference change and its registry row. T-129 is retired when R0 and R1 pass their gates, with R2's limits stated in the reference.
