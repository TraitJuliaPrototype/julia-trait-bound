# Review: the plan "A definition below a member's serving method, judged before it exists" (2026-12-06)

**Asked by the main session (2026-12-06),** under the user's word the plan quotes ("Have a Fable agent review plans for large work."). The plan: [`plans/2026-12-06-member-check-definitions.md`](../plans/2026-12-06-member-check-definitions.md). It closes the last part of [traits T-129](../reference/traits.md#19-deviations).

**How it was done.** By one Fable agent, hostile but fair. No further agent was used.
- Read: the plan; traits §5.10, §5.11, §11, §12.3 and T-129's row; facts §7.2, §11.2 and F-24; compiler §3.1, §6.7, §10.1, §10.2 and C-115; open issues GT-2, GT-33 and 157; the library (`check.jl`, `implement.jl`, `strict.jl`, `classify.jl`); Julia's compiler (`types.jl`, `typeinfer.jl`, `methodtable.jl`, `stmtinfo.jl`, `abstractinterpretation.jl`, `facts.jl`, `inferencestate.jl`, `ssair/irinterp.jl`) and runtime (`gf.c`, `method.c`).
- Ran eight small probes on a compute node (§6). Each finding says **verified** (a probe's output, or the code line) or **reasoned**.
- The build: `julia-next` a57b8ea42c with the uncommitted changes of that hour, as built at 12:53; TraitWorld 680a9bb with its uncommitted changes; the product setting; strict mode off; one thread; node csp14c01 at load 27 to 33. Single runs unless said.
- Both trees were being edited during the review. Line numbers are those of the working trees at that hour. A function's name is the stable reference.
- The probes' scripts are not in a repository. §6 holds their cases and outputs. A number taken from here into the evidence needs its registry row and a run of its own.

**Status.** Findings for the main session. Nothing here is in force.

## 1. Verdict

**Rework.** The plan has the right two parts, finding and judging. Both are built on premises the code does not meet, and neither has the backstop strict mode has.

- The plan's premise is that the check is a kept instance whose edges name everything the result rests on. For a method compiled by facts the check is no kept instance (finding 1). That is 34 of the 41 checked calls of TraitTables with TraitCSV.
- The finding step misses definitions in five verified ways (finding 2).
- The judging step infers by other rules than the check does, and it runs the old world's code where inference evaluates a call (finding 3).
- The plan builds a second mechanism where three references say one, and changes no reference (finding 4).
- Wherever the check was a kept instance, Julia's own invalidation ended it: in the plan's own case, in the cases its finder missed, and at a membership, a deletion and a constant (probes A1, A2, A3, A6, K2, K3). The runtime already lists what a definition ended, by class, with its cause. That is the complete finder, and it costs nothing where nothing ends (§4).

What the plan gets right, and should keep:
- The cost of the walk is small. All 41 cones, without a bound, are walked and indexed in 1.2 ms (finding 6).
- A method-table view that adds one method is about thirty lines and gives the right answer in the simple cases (probe J: six of seven).
- No refusal without inference.

| | Finding | Severity |
|---|---|---|
| 1 | For a method compiled by facts the check is not a kept instance | Critical |
| 2 | The finding step misses definitions that change the result | Critical |
| 3 | The judge is not the check's inference | Critical |
| 4 | The plan contradicts the references it closes, and lists no change to them | Major |
| 5 | The pattern is wider than a method's definition | Major |
| 6 | The 10 % guard on E-558's load measures the wrong thing | Major |
| 7 | An image brings many methods; the view adds one | Minor |
| 8 | The message and the fix it names | Minor |
| 9 | The tests would pass with every finding above in place | Minor |

Severity: **Critical** means T-129 would be retired while its guarantee does not hold. **Major** means wrong or missing, and fixable inside the plan. [GT-33](../open-issues.md) proposes to drop run-time checks on the strength of T-129, so a miss here becomes a wrong answer there.

## 2. Findings

### 1. For a method compiled by facts the check is not a kept instance (Critical)

**The plan says** (§1, §2.1): the check infers each serving method's result; "the native cache keeps that instance with its edges"; the index is read from "the serving instance's edges".

**The code:**
- The check is `Base.infer_return_type(op.f, tt)` (`TraitWorld/src/check.jl:215`), with the default interpreter, which is plain.
- For a method compiled by facts, `typeinf_type` infers the top frame plainly and does not cache it (`Compiler/src/typeinfer.jl:1544`, the branch on `infers_other_policy`, `Compiler/src/facts.jl:238`).
- [Facts F-24](../reference/facts.md#16-deviations) says so: "The plain frame is not kept as the method's code". [Open issue 157](../open-issues.md) names the check "a mix of the two".

**Verified** (probes B1, K1):
- A serving method in a trait module, after its `@implement` passed: 0 instances in the cache; `_kept_check_result` answers `nothing`.
- After a call, the one instance is the method's own, compiled by facts. Its edges are not the check's.
- K1: `sz4(t::T4) = Lib2.inner(t.v[1])` in a trait module. The check passes: the plain frame infers `Int64`. The instance a call makes has result `Any` and no edge at `inner`: that call is a run-time site. Then `Lib2.inner(x::String) = "s"` is defined. The check's inference becomes `Union{Int64, String}`. The instance stays valid. No cone holds `inner`.
- In TraitTables with TraitCSV, 34 of 41 kept instances are compiled by facts (probe C, the flag `0x20`). They exist because the images compiled them, not because the check did.

**What follows:**
- For a member declared in a session, in a trait module, the plan's index has nothing to read. A trait module is where a package's code is compiled by facts.
- For an image's member, the index reads an inference other than the check's. Where the body holds a run-time site, the definition that breaks the check is in no cone (K1).
- T-129's row ("whose instance the native cache keeps with its edges") is wrong for these methods. So is the decision row of 2026-12-06 that repeats it.
- The alternative of §4 needs the same thing settled: Julia ends only what is cached with edges.

**Recommendation.** Decide first which inference is the check. The plan names the choice, its cost and its test.
- (a) The method's own instance, under its policy, inferred and cached by the check. This is the reference's wording (traits §5.10: "compiled by Julia's inference and kept with its edges, as code is"; facts §7.2). It is open issue 157's (c), and 157 says TraitMakie's `MappedColors` then fails. Count the memberships whose verdict changes before choosing. E-558 found the 25 checked calls of its load all answered by their kept instances, so for those the method's own instance is within the declared result already.
- (b) The check's own frame, cached under an owner of its own with its edges, kept by an image. One more instance per checked call; no membership changes its verdict.
- The test either way: the plan's helper case inside a `@trait_module`, and K1's case.

### 2. The finding step misses definitions that change the result (Critical)

**The plan says** (§2.1): "Why the edges suffice … that is how Julia's own invalidation finds the code." Julia finds code through backedges, stored for each cached instance and for each constant-propagated one. The plan reads forward edges through an iterator that drops part of them, filters with a predicate that is wrong at abstract calls, and stops at a bound.

**Verified misses:**

- **(a) `_would_win` at an abstract call whose one match does not cover it** (probe A2). `sz(s::S2) = h2(s.x)` with `x::AF`, and one method `h2(::F1)`. The check infers `Int64`. Then `h2(::AF) = "s"`.
  - The cone has two entries under `h2`: the method-table edge `Tuple{typeof(h2), AF}` and the callee `h2(::F1)`.
  - `_would_win` answers `false` at both. With `limit = 1` the lookup returns the one match, and the code reads "one match" as "it covers the call" (`TraitWorld/src/strict.jl:111` to 118, the line `length(ms) == 1`). `fully_covers` is not read.
  - The inferred result becomes `Union{Int64, String}`. Julia ended the kept instance.
- **(b) Constant propagation** (probe A3). `sz(s::S3) = g3(1)`, `g3(n) = h3(Val(n))`, four methods of `h3`.
  - The kept instance's edge names a CodeInstance of `g3` that is not in `g3`'s cache. It holds the edge at `h3(::Val{1})`. `g3(::Int)`'s cached instance holds no edge at `h3` at all: four matches are too many, so plain inference recorded none.
  - That CodeInstance is made by `codeinst_as_edge` (`Compiler/src/typeinfer.jl:1124`, set at `abstractinterpretation.jl:2521`).
  - `ForwardToBackedgeIterator`, which the plan reads through, returns the MethodInstance and drops the CodeInstance (`typeinfer.jl:846`, `item = get_ci_mi(item)`). A walk that then takes "its valid native CodeInstance" reads the cached one and misses `h3`.
  - `h3(::Val{1}) = "one"` then makes `sz` return `"one"`. Julia ended the kept instance.
  - In TraitTables with TraitCSV, 9 of 41 cones lose instances this way (probe C).
- **(c) The bound** (probe C). Depth 8 cuts 7 or 8 of the 41 cones, by whether the root counts as a level. The deepest has 28 levels. Two cones pass 2,000 edge items (2,963 and 2,984).
  - The fallback of §2.3 is not conservative. A function below the bound is not in the partial index, so its definition is not judged. "A function it could not read" does not name one.
  - The bound buys nothing: the unbounded walk of all 41 cones takes 1.2 ms (finding 6).
- **(d) After an accepted definition the index is stale** (probe K2). `helper(::S) = 2` is accepted. Julia ends the kept instance: 0 of 1 valid, `_kept_check_result` answers `nothing`.
  - The new method's own callees are not in the cone. There is no instance to read them from until something infers the call again. The plan does not say what does.
  - The common order in a file is this one: `helper(::S) = helper2(s)`, then `helper2(x) = "two"` on the next line. The judge accepts the first: `helper2` has no method, a call with no method infers `Union{}` (probe L), and `Union{} <: Int` (`implement.jl:536`). The second is in no cone.
- **(e) Constructors and callable objects** (probe A9). `_check_membership_calls` returns early where the function's type has no instance (`TraitWorld/src/implement.jl:503`). A constructor's is `Type{W9}`. The cones hold such calls: `Type{BoundsError}` has 61 entries in probe C. The index must be keyed by the function's type.

**Reasoned:**
- `_would_win` returns `false` where `typeintersect` over-approximates and `s <: isig` fails (`strict.jl:112`). Strict mode tolerates it because its log decides afterwards.
- A walker in the library is a second parser of `CodeInstance.edges`, beside `ForwardToBackedgeIterator`, `edges_satisfy_g2` and `store_backedges`. This build has changed that format (the `1, sig, callee` form, cells, absence edges). A format change would end the finder's soundness silently.

**No backstop.** Strict mode's walk has one: Julia's log after the definition, and the method deleted again (`_strict_after!`, `strict.jl:284`; facts §11.2). The plan has none, so each miss above is silent.

**Checked, and not a miss:**
- Semi-concrete evaluation drops its edges (`abstractinterpretation.jl:2429`, "TODO use the edges from irsv?"). The callee must be foldable under plain inference first, so each call it refines has an edge at the wider signature already. *Reasoned.*
- Concrete evaluation: the callee's cached instance carries the edges.
- `return_type` folded by inference: its info adds the edges.
- Callee instances missing or ended: 0 among the 3,549 instances walked in probe C.
- Cycles: a visited set serves. Inlined callees: the inliner adds the callee's CodeInstance.

**Recommendation.**
- The complete finder is Julia's own invalidation of the kept instance (§4, R1). Build it first.
- If the forward index stays as the filter for a refusal before the method exists:
  - follow the CodeInstance the edge names; put the walker in the compiler, beside the iterator, with a test;
  - no bound, or one sub-cone kept per instance;
  - replace `_would_win` by the lookup's own answer: an entry is affected where the lookup at its signature differs with the method added;
  - key by the function's type;
  - after an accepted definition, infer the call again in the hook's second run and read its cone again;
  - count each miss that R1 catches, as a gate.

### 3. The judge is not the check's inference (Critical)

**The plan says** (§2.2, §3): `DefinitionCheckInterpreter` gains a field and a view; "No other interpreter changes." (§4): a disagreement "makes the inferred result wider (a conservative refusal) or wrong."

"Or wrong" is the case that matters. Four parts.

- **(a) The policy** (probe B2, verified). `DefinitionCheckInterpreter` infers every callee plainly. The crossing to a callee's own policy is for `NativeInterpreter` only (`typeinfer.jl:1160`; `facts.jl:9`, `facts.jl:252`).
  - After `h(t::T) = Lib.inner(t.v[1])` in a trait module, the check's inference of `sz2(::T)` is `Any`. The judge's interpreter infers `Int64`.
  - So the judge accepts a definition after which the member's check fails. Strict mode reports it at a later load, or nothing does.
- **(b) Concrete evaluation runs the old world's code** (probe J2, verified). Where a call is foldable and its arguments are constants, inference calls the function: `Core._call_in_world_total(world, f, args...)` (`abstractinterpretation.jl:2155`, in `concrete_eval_call`). That world's table has no `m`.
  - The view cannot stop it. The gate is `is_nonoverlayed(interp) || is_nonoverlayed(effects)` (`abstractinterpretation.jl:2064` on). The effect is set for every method that is no overlay method (`inferencestate.jl:430`), and `m` is none. J2 gives the same answer with the view overlayed and not.
  - J2: a new `h2(::S2)`, foldable by assertion, its result typed `Any`. The judge infers `Int64`. Julia after the definition infers `String`, and the call returns `"one"`.
  - When it bites: a foldable call with constant arguments at or above `m`, whose inferred result is not narrower than the old value. A singleton receiver and a `Type` argument are constants here (`is_const_argtype`). The real cones hold `promote_type` (62 entries) and `promote_rule` (56), the functions packages extend.
  - Semi-concrete evaluation calls the same way (`ssair/irinterp.jl:8` to 19). A generated function's generator runs in the real world too. *Reasoned.*
  - Turning concrete evaluation off makes the judge less precise than the check, so a correct definition can be refused. Count that on the ports' records before choosing.
- **(c) The matching rules are copied by hand.** The lookup in this build:
  - drops a match that no type of the world meets at a final pair, and records the pair's cells as edges (`drop_unmet_matches` in `src/gf.c`; `_findall`, `Compiler/src/methodtable.jl:111`);
  - sorts, and decides coverage and ambiguity, by interferences recorded when each method was activated (`check_interferences_covers`, `check_fully_ambiguous`, `sort_mlmatches`); `m` has none.
  - The plan's three rules have no cells. As written they call a redefinition at the same signature ambiguous: neither signature is more specific than its equal (probe L: `jl_type_morespecific(s, s)` is 0). That is the most common event at the prompt and under Revise.
  - **The flag is not the ambiguity** (probe L, verified). At a concrete call two methods are ambiguous for, the lookup returns no match and no flag. Inference reads such a call as one that throws: it infers `Union{}`, which is within every declared result. So the judge by inference accepts an ambiguity below the body. At an abstract call the flag is set though a third method resolves the pair. The plan's rule keeps both matches and sets the flag in both cases. An ambiguity at the member needs a test of its own at the entry, as `_check_membership_calls` has for the operation's call (`implement.jl:528` to 534).
  - With `limit`, the internal lookup answers `nothing` past the limit. The view cannot tell whether `m` covers enough matches to come back under it.
  - `findsup` "with `m` considered as above" is not a rule. `invoke` reads it.
  - `OverlayMethodTable` as it is does not serve. An overlay match that covers the call hides every internal method, a more specific one included (`methodtable.jl:83` to 106).
- **(d) Side effects.** `finish!` stores backedges for every interpreter's instances (`typeinfer.jl:141` to 146). *Reasoned:* each judging leaves backedges from real callees to instances nothing keeps, and specializations on a method that may be refused. The largest cone has 1,142 instances. They appear in Julia's invalidation log when ended.

**Also:** compiler §6.7 says a member's check is "inferred by the native interpreter" and that the definition-time check has "no interpreter of its own". [C-115](../reference/compiler.md#deviations) lists `DefinitionCheckInterpreter` as what stands in the way. The plan extends it.

**Recommendation.**
- The judge is the native interpreter's inference, as the references say: the method's policy kept across `policy_interp` (which today builds an interpreter without the view, `facts.jl:229`), a cache of its own, no backedges, no evaluation of a call whose cone holds `m`.
- The matching is the runtime's own code where it can be. Where it is copied, a differential gate checks it: for each case, the judge's result before the definition equals Julia's result after it. Probe J is that harness. Random method sets extend it.
- Say in §3 what changes in the compiler. It is more than a field.

### 4. The plan contradicts the references it closes, and lists no change to them (Major)

**The references:**
- Facts §11.2: "A definition that would end one is found by this walk over their backedges, in every mode … So strict mode's refusal and the check's are one mechanism." And for the walk: "After the definition, validation's log is checked: a hit the walk missed deletes the method and raises."
- Traits §5.10: "Finding the instances a definition would end is the walk strict mode runs … One mechanism refuses both."
- Compiler §6.7: "No interpreter of its own, no record kept apart … The instance's record is the check's record: its edges are what a later definition ends, as for any code."

**The plan:**
- a forward index: a second mechanism, and a record kept apart, beside `_CHECKED_RESULTS`;
- an extension of the interpreter C-115 names as a deviation;
- no check after the definition.
- "The index is the downward view of the same edges" is an argument for changing the references. It is not the references.

**The plan's §3 lists** code and tests. It lists no reference section, no decision row, no row of T-129 or C-115, no status line, no `state.md`, no registry row for the measurement, and no `W-n` (the queue's next free number is W-190).

**Recommendation.** Build what the references say (§4), or change them in the same commit: the three sections, a decision row marked "mine", and the walk over backedges as an entry of the alternatives with its reason.

### 5. The pattern is wider than a method's definition (Major)

Traits §5.10: "A member's check holds while it is a member." A check instance ends by other events too. **Verified:**
- **A later membership** (probe A6). `h6(x) = 1`, `h6(x::Lab) = "lab"`, `sz(s::S6) = h6(s)`, the check passes. Then `@implement Lab S6` is accepted. `sz(S6())` returns `"lab"`. No method was defined.
- **A deletion** (probes A7, K3). `Base.delete_method` of `h7(::Int)` uncovers `h7(x) = "any"`.
- **A constant redefined** (probes A8, K3). `const K8 = "k"`.
- Julia ended the kept instance in all three.

The runtime keeps this already, by class and with the cause: "What a definition ended, by class" (compiler §10.2; `note_deep_ending` in `src/gf.c`), for a definition, a deletion, a membership and an image's validation. Today the class is code compiled by facts in the deep class.

`CLAUDE.md`: "A failure names a pattern … propose the principled fix at that rule, not a patch at the case." The plan patches the case of a method.

**Recommendation.** §4, R1 covers the four kinds with one rule. If the plan keeps to methods, it says so, and the three cases above become an open issue with these probes.

### 6. The 10 % guard on E-558's load measures the wrong thing (Major)

**Measured** (probes C, D, E; TraitTables with TraitCSV, 41 checked calls in the session):

| What | Cost |
|---|---|
| the cones: instances, median / 90th percentile / largest | 11 / 161 / 1,142 |
| the walk of all 41 cones and the index, no bound, compiled, best of 5 | 1.17 ms (3,549 instances, about 3,400 entries under 305 functions) |
| a later load's scan: StaticArrays, 1,797 methods | 11,143 intersections, 0.70 ms; 0.30 ms by distinct signature |
| the same: OffsetArrays / Unitful / StatsBase with its dependencies | 0.13 / 1.0 / 1.27 ms |
| methods of those four loads that meet an entry | 0 of 10,186 (31 of the entries are at a signature that is no dispatch tuple) |
| the judge's inference of one checked call, an ephemeral cache | median 0.4 ms, largest 144 to 191 ms, all 41: 341 ms |

**So:**
- The walk does not reopen [GT-2](../open-issues.md) on this workload. It is about 0.5 % of E-558's load.
- The scan at a later load is 0.5 to 1.3 % of that load (13.9 to 246 ms, single runs of probe D). It grows with the session's checked calls.

**What is wrong with the guard:**
- It allows twenty times the measured need. 10 % is the number under which GT-2 closes for strict mode alone. The plan would spend it in every mode.
- E-558's load has no definition after it. The scan at later loads and the judge at a redefinition are not in it. A file evaluated again judges once per method and per record whose cone holds it, at up to 190 ms.
- E-558's runs spread by 0.7 to 1.7 %. An effect of 1 ms is inside the spread. `CLAUDE.md`: "don't rely on overall timings, do proper profiling".
- In the default mode the records are made at the next definition or image hook, not in `using` (`_sync_image_records!` is called from `implement.jl:499` and `strict.jl:576` only). The walk would land there.
- A comparison of before and after is a regression control (`CLAUDE.md`). It needs its registry row before the run.

**Recommendation.**
- Drop the bound.
- The guard is attributed time: the walk and the scans timed themselves, under 1 % of E-558's load in the default mode.
- Two controls: an unrelated package loaded after the trait packages, and a port's file evaluated again.
- R1 of §4 moves GT-2 the other way: a load reads only the instances that ended, not every record of the new members (`_report_load_memberships!`).

### 7. An image brings many methods; the view adds one (Minor)

- Compiler §10.1: in the image hook "a call it makes to another inactive method of the same image infers `Union{}` there". `Union{}` is within every declared result (`implement.jl:536`).
- *Reasoned:* an image whose new helper calls another new helper is accepted method by method.
- **Recommendation:** the view takes the image's methods together.

### 8. The message and the fix it names (Minor)

- The plan's fix: "return within the declared result, or define it more specific than the member's call". The second is no fix. Traits §5.10 names the two.
- *Reasoned:* a method that returns within the declared result can still be refused. A fourth method at an abstract call passes `max_methods`, and the call infers `Any`. The message then blames a result that is right.
- **Recommendation:** the message says which call's result changed and to what, and names this case apart.

### 9. The tests would pass with every finding above in place (Minor)

The four tests of §3 are the helper in plain code, an accepted helper, the bound, and an image. **Add:**
- the helper case inside a `@trait_module` (finding 1), and K1;
- A2, A3, a constructor, and the two-line order of finding 2 (d);
- a redefinition at the same signature, accepted;
- the differential gate of finding 3;
- B2 and J2, each expected to refuse.
- Gate n36: the walker reads values of any type, so it sits behind one run-time site and is compiled into the library's image.

## 3. The five questions

1. **Is the finding step sound?** No. Verified misses: an abstract call whose one match does not cover it; constant propagation's edges; 7 or 8 of 41 real cones past the bound; a stale index after an accepted definition; constructors. And for a method compiled by facts there is no check instance to read (finding 1). Not misses: semi-concrete and concrete evaluation, `return_type`, cycles, inlined callees, missing instances (0 of 3,549).
2. **Is the judging step correct, with modest code?** The view is modest: probe J's is about thirty lines and right in six of seven cases. What makes it correct is not: the policy, concrete evaluation in the old world, the runtime's matching rules, a cache of its own, no backedges (finding 3). An overlay table with a copy of the method does not serve as it is: an overlay method hides more specific internal ones.
3. **The cost.** Small at the check (1.2 ms for 41 cones) and at later loads (0.1 to 1.3 ms each). Largest at a judged definition (up to 190 ms a record). The 10 % guard is the wrong measure (finding 6). The walk does not reopen GT-2 here.
4. **A more principled alternative?** Yes: Julia's own invalidation of the check instance, read from the runtime's list of what a definition ended (§4). It is complete where Julia's edges are, and free where nothing ends. Its price is against "before it exists" (§4, the trade-offs). Strict mode's walk upward is the references' own mechanism; its data is complete, and its cost in every mode is not measured.
5. **Contradictions.** Finding 4 (three references, C-115, no reference change), finding 5 (a patch at a case), finding 6 (overall timing, no registry row), and no work item.

## 4. A shape that follows the references

**R0. Settle which inference is the check** (finding 1). Everything below reads an instance.

**R1. Check instances as a class of what a definition ended.** Small, and complete where Julia's edges are.
- The check caches its instance and marks it. Two bits of a CodeInstance's flags are free (`src/julia.h`, `JL_CI_FLAGS_*` use six of eight). An image keeps the flags.
- The runtime notes a marked instance that ends as it notes code compiled by facts in the deep class: in `invalidate_code_instance`, and from validation at a load (`jl_note_deep_ending`). The cause comes with it.
- The library reads the list where it reads it now: after a definition, a deletion, a membership, a load. Each ended check instance is inferred again by the native interpreter, in the real world. That is the inference its next call needs, and it is cached.
  - Within the declared result: the new instance is the check instance. Nothing else is done.
  - Outside: the cause is taken back where it can be (a method deleted, a membership taken back), and `ImplementError` says it was found after the definition, as `PirateError` does. A deletion or a constant is reported.
- No index, no walk at a load, no view, no second interpreter. It covers finding 2's misses, finding 5's events and the load part of T-129.
- **Verified:** Julia ended the kept instance in probes A1, A2, A3, A6, K2 and K3.

**The trade-offs against "before it exists":**
- The invalidation is done before the refusal. What rested on the check instance is compiled again, in the error's case only.
- The world advances twice. Another task can run the method in between.
- **A replaced method is not restored.** Deleting a refused redefinition leaves no method at that signature. `test/recheck.jl` expects "the old method in force". Strict mode's check after the definition has the same gap.
- While an image is built a method cannot be deleted. The error fails the build, as the reference says it should.
- The pirate's report must wait for the judgment, so that no report names a method that is then taken back.
- This is a tension between the reference's wording and the simplest sound mechanism. It belongs in the references and the decision log, not only in the code.

**R2. A refusal before the method exists,** where R1's trade-offs matter (a replaced method above all).
- The finder is a filter: the plan's index with finding 2's repairs, or strict mode's walk over backedges. Its misses are R1's hits, and a gate counts them.
- The judge as finding 3 recommends.
- Before choosing between the index and the walk upward, time both on one unrelated load. The walk upward is the references' mechanism. It is not pruned by the deep class here, and it would run in every mode.

**The order.** R0, then R1, then R2. R1 closes the soundness part of T-129 by itself and gives R2 its oracle.

## 5. What would change this review

- A measurement that the walk upward costs under 1 % of an unrelated load in the default mode: then R2 is the references' walk, and the index is not needed.
- A count that most members of the ports fail under choice (a) of finding 1: then (b).
- A way for the runtime to restore a replaced method: then R1 alone serves, and R2 is not needed.

## 6. The probes

Each ran as `julia-next/julia --startup-file=no -t 1` on the build above, through `tools-local/onnode.sh`, with a depot of its own before the workspace's. A, B and K use `--project=TraitWorld`; C, D and E use `experiments/implementation/w159/envs/H/demo`; J and L load no library.

**A1, the plan's case.** `helper(x) = 1; sz(s::S) = helper(s); @implement Sz S`, then `helper(::S) = "one"`.
```
after @implement:     CI flags=0x18 worlds=40005:inf   rettype=Int64 nedges=1   kept result=Int64
helper(::S) = "one":  ACCEPTED
after the definition: CI flags=0x18 worlds=40005:40010 rettype=Int64            kept result=nothing
sz(S()) now: "one"   infer_return_type: String
```

**A2, an abstract call.** `abstract type AF end; struct F1 <: AF end; h2(::F1) = 1; struct S2; x::AF; end; sz(s::S2) = h2(s.x)`, then `h2(::AF) = "s"`.
```
kept: edges  getproperty(::S2, ::Symbol) | Tuple{typeof(h2), AF}, MethodTable | -1, Tuple{typeof(h2), AF}, h2(::F1)
h2(::AF) = "s": ACCEPTED
index entry Tuple{typeof(h2), AF}: _would_win(m, s, world before) = false
index entry Tuple{typeof(h2), F1}: _would_win(m, s, world before) = false
infer_return_type after: Union{Int64, String}     kept instance worlds=40021:40029
```

**A3, constant propagation.** `h3(::Val{1}) = 1` to `h3(::Val{4}) = 4`; `@noinline g3(n::Int) = h3(Val(n))`; `sz(s::S3) = g3(1)`, then `h3(::Val{1}) = "one"`.
```
kept sz(::S3): edge CodeInstance g3(::Int64)  [edge CI is mi.cache head: false; its nedges=2]
  the edge's CodeInstance for g3: rettype=Any edges  Val(::Int64), h3(::Val{1})
  g3(::Int)'s cached instance:    rettype=Any edges  Val(::Int64)
h3(::Val{1}) = "one": ACCEPTED; sz(S3()) = "one"     kept instance worlds=40038:40044
```

**A6, A7, A8, A9.**
```
A6  @implement Lab S6: ACCEPTED   sz(S6()) now: "lab"   infer: String   kept instance worlds=40055:40063
A7  after delete_method(h7(::Int)): sz = "any"  infer: String
A8  const K8 = "k": ACCEPTED; sz = "k"
A9  a constructor's function type: Type{W9}  isdefined(fT, :instance) = false
```

**B1, B2, the policy.** A trait module `TM` with `struct T; v::Vector{Any}; end; h(x) = 1; sz2(t::T) = h(t); @implement Sz2 T`; a plain module `Lib` with `inner(x::Int) = x; inner(x::Float64) = 1`. The judge here is `DefinitionCheckInterpreter` after the definition, with no view.
```
B1  sz2(::T) after @implement: method policy=1 (facts)  infers_other_policy(plain interp)=true  instances in mi.cache=0  _kept_check_result=nothing
    after a call:              instances=1  CI flags=0x38 facts=true rettype=Int64
B2  h(t::T) = Lib.inner(t.v[1]) (today): accepted
    after it: infer_return_type (the member's check)=Any   judge (DefinitionCheckInterpreter)=Int64
B3  the same in plain code: infer_return_type=Int64  judge=Int64
```

**K1, K2, K3.** K1: in a trait module, `sz4(t::T4) = Lib2.inner(t.v[1])`, then `Lib2.inner(x::String) = "s"`.
```
K1  @implement: the check passed
    after @implement: instances=0  _kept_check_result=nothing  infer_return_type=Int64
    after a call:     CI flags=0x3b facts=true rettype=Any valid=true edges: CI getproperty, CI getproperty, CI getindex
    Lib2.inner(::String) = "s": ACCEPTED
    after the definition: _kept_check_result=Any  infer_return_type=Union{Int64, String}   the CI valid=true
K2  helper(::S) = 2: accepted    kept instances valid now: 0 of 1; _kept_check_result=nothing
K3  after delete_method below the body: kept instances valid: 0 of 1
    after the constant's redefinition:  kept instances valid: 0 of 1
```

**C, the cones.** For each record of `_CHECKED_LISTS` after `using TraitTables, TraitCSV`: the kept instance as `_kept_check_result` finds it, walked breadth first over `CodeInstance.edges`, once by the CodeInstance each edge names and once by the callee's cached one.
```
checked calls (records): 41     records without a kept instance: 0
CIs in a cone: min 2 median 11 p90 161 max 1142 | edge items: median 10 p90 251 max 2984 sum 7835 | depth: median 7 max 28
cones past the plan's bound (depth 8 or 2,000 edge items): 8 of 41
cones where following the callee's cached instance sees fewer instances than the edges' own: 9 of 41
index: functions 305, distinct (function, signature) 1309, (signature, record) pairs 3407
   98 convert | 80 checkbounds | 80 length | 79 rem | 74 getproperty | 67 div | 66 getindex | 64 == | 62 promote_type | 61 Type{BoundsError} | 56 promote_rule
```
The eight: `setindex!(::BitVector, …)` at 9 levels; `push!` and two `parsecell!` at 11; `parsecell!` at 13; `resize!` at 14; two `parsecell!` at 28. Flags: 7 instances plain, 34 with `0x20`.

**D and E, a later load.** The index of C; then `using` of an unrelated package, and each of its methods intersected with the entries under its function's type. E runs the scan in a compiled function, best of 3.
```
D   index entries 3407; at a signature that is no dispatch tuple: 31 (20 Type{BoundsError}, 8 Type{InexactError}, 2 Type{DomainError}, 1 datatype_npointers)
    the judge's inference of one checked call: median 0.4 ms, max 190.7 ms, sum 602.7 ms; a second round: median 0.4, max 144.3, sum 340.8 ms
    using OffsetArrays 13.9 ms, 402 methods | StaticArrays 132.4 ms, 1797 | Unitful 79.7 ms, 1445 | StatsBase 245.6 ms, 6542: entries met 0 in each
E   the build (walk and index), best of 5: 1.17 ms; instances walked 3549
    scan per (signature, record): OffsetArrays 4294 intersections 0.13 ms | StaticArrays 11143, 0.70 ms | Unitful 18104, 1.0 ms | StatsBase 40552, 1.27 ms
    per distinct signature: 0.06 | 0.30 | 0.37 | 0.66 ms
```
E's own `using` times are not load times: its depot started empty, so its loads compiled the packages. The load times above are D's, whose packages were compiled before the measured process started.

**J, the plan's judge emulated.** An `AbstractInterpreter` with a cache owner of its own, whose `method_table` is a view that adds one method. The method is defined for real; the judge runs in the world before it, where the internal table does not hold it. "Julia after" is `Base.infer_return_type` in the latest world. The view:
```julia
struct PlusOne <: CC.MethodTableView; world::UInt; m::Method; overlayed::Bool; end
CC.isoverlayed(v::PlusOne) = v.overlayed
function CC.findall(@nospecialize(sig::Type), v::PlusOne; limit::Int = -1)
    r = CC._findall(sig, nothing, v.world, limit)
    m = v.m
    te = ccall(:jl_type_intersection_with_env, Any, (Any, Any), sig, m.sig)::Core.SimpleVector
    ti = te[1]
    ti === Union{} && return r
    r === nothing && return nothing
    mm = newmatch(ti, te[2], m, sig <: m.sig)            # a Core.MethodMatch, by jl_new_structv
    out = Any[]; placed = false; ambig = r.ambig
    for x in r.matches
        xm = x.method
        xm.sig == m.sig && continue                       # the method it replaces (the plan's rules do not say this)
        mspec = ccall(:jl_type_morespecific, Cint, (Any, Any), m.sig, xm.sig) != 0
        xspec = ccall(:jl_type_morespecific, Cint, (Any, Any), xm.sig, m.sig) != 0
        mspec && x.spec_types <: m.sig && continue
        mspec && !placed && (push!(out, mm); placed = true)
        (!mspec && !xspec && typeintersect(x.spec_types, ti) !== Union{}) && (ambig = true)
        push!(out, x)
    end
    placed || push!(out, mm)
    limit >= 0 && length(out) > limit && return nothing
    return CC.MethodLookupResult(out, r.valid_worlds, ambig)
end
CC.findsup(@nospecialize(sig::Type), v::PlusOne) = CC._findsup(sig, nothing, v.world)
```
```
case                                                       check before  judge     judge, view overlayed  Julia after  runs
J1 the plan's example: helper(::S) = "one"                 Int64         String    String                 String       "one"
J2 new method foldable by assertion, its result typed Any  Int64         Int64     Int64                  String       "one"   <-- the judge disagrees
J3 the same, no assertion                                  Int64         Any       Any                    Any          "one"
J4 a caller of the new method folded: a type-level function Int64        String    String                 String       "one"
J5 a method that returns within the declared result        Int64         Int64     Int64                  Int64        2
J6 the helper replaced at the same signature               Int64         String    String                 String       "one"
J7 the new method two calls below                          Int64         String    String                 String       "one"
```
J2's definition: `Base.@assume_effects :foldable h2(::S2) = Base.inferencebarrier("one")`, with `h2(x) = 1` before it and `sz2(s::S2) = h2(s)`.

**L, the lookup's ambiguity.** `fa(::Int, ::Any)`, `fa(::Any, ::Int)`, `fa(::Int, ::Int)`; `fb` the first two only. `Base._methods_by_ftype` with `include_ambiguous = false`, as inference asks.
```
resolved pair,   query (Any, Any): 3 matches, ambig = 1     query (Int, Int): 1 match, ambig = 0     query (Int, Integer): 2 matches, ambig = 0
unresolved pair, query (Any, Any): 2 matches, ambig = 1     query (Int, Int): 0 matches, ambig = 0
jl_type_morespecific(s, s) = 0
g() = fb(1, 1), the ambiguous concrete call, infers: Union{}
k() = nm2(1), a call with no method, infers:         Union{}
```

## Addendum (2026-12-06, the main session): what was done with each finding

The plan was rewritten twice; its third version, adopted, is [the plan](../plans/2026-12-06-member-check-definitions.md), after [a second review](2026-12-06-member-check-definitions-2.md) of the second version.
- 1 (the check is no kept instance for a method compiled by facts): the plan's R0, one check instance per checked call under an owner of its own, whose edge is the serving method's own instance. The T-129 row and the decision row of 2026-12-06 were corrected the same day.
- 2 (the finder's misses): the forward index is dropped as the finder; Julia's invalidation of the check instance finds (R1); the walk before a definition is a reporter (R2).
- 3 (the judge): R2 judges with "not judged" at evaluated calls and below a crossing, and reports until its gate is 0.
- 4 (the references): the plan's §10 lists each section changed with the part that builds it.
- 5 (the pattern is wider): R1 covers a definition, a deletion, a membership, a binding change and validation.
- 6 (the guard): registry rows E-559 and E-560, attributed time, two controls.
- 7, 8, 9: the plan's §5 (an image's methods together), §4 (the message), §6 (the tests).
