# Review: the second version of the plan "A member's check as kept instances: found by Julia's edges, judged before and after" (2026-12-06)

**Asked by the main session (2026-12-06),** under the user's word the plan quotes ("Have a Fable agent review plans for large work."). The plan: [`plans/2026-12-06-member-check-definitions.md`](../plans/2026-12-06-member-check-definitions.md), second version. The first review: [`2026-12-06-member-check-definitions.md`](2026-12-06-member-check-definitions.md). The plan closes the last part of [traits T-129](../reference/traits.md#19-deviations).

**How it was done.** By one Fable agent, hostile but fair. No further agent was used.
- Read: the plan and the first review; traits §5.10, §5.11 and T-129's row; facts §2, §4, §5, §7, §8, §9, §11.2, §12 and F-24; compiler §1.4, §2.1 to §2.4, §6.7, §9, §10.1, §10.2 and C-47, C-115; lowering §11; open issues GT-33 and 157; the library (`check.jl`, `implement.jl`, `strict.jl`, `report.jl`); Julia's compiler (`facts.jl`, `typeinfer.jl`, `cicache.jl`, `types.jl`, `reinfer.jl`, `precompile.jl`, `methodtable.jl`, `tfuncs.jl`, `abstractinterpretation.jl`, `bindinginvalidations.jl`) and runtime (`gf.c`, `staticdata.c`, `staticdata_utils.c`, `engine.cpp`, `julia.h`).
- Ran ten small probes on a compute node, in thirteen runs (§6). Each finding says **verified** (a probe's output, or the code line) or **reasoned**.
- The build: `julia-next` a57b8ea42c with its uncommitted changes, as built at 14:08 (the build ended before the first probe); TraitWorld 680a9bb with its uncommitted changes; the product setting; strict mode off; one thread; node csp14c01; the login node's load 5 to 7. Single runs.
- The probes' scripts and logs are in `experiments/implementation/w190/review2/`, not committed. Packages were compiled into a depot of the review's own (`.julia-depot/agent-depots/review2`) before the workspace's. A number taken from here into the evidence needs its registry row and a run of its own.
- Line numbers are those of the working trees at that hour. A function's name is the stable reference.

**Status.** Findings for the main session. Nothing here is in force.

## 1. Verdict

**Revise before building.** The three parts are the right ones, and the first review's findings are taken up. Three of the plan's load-bearing claims do not hold in the code, and one hole of the library sits under all three parts.

- **R0 is safe.** Nothing in the runtime or in inference runs a plain instance of a method compiled by facts, or reads it as a callee's result (finding 6, probe P2). Its rationale overclaims, and its entry as written returns the facts instance.
- **R1 is not complete where Julia's edges are.** The marked instance is the serving method's own. The dispatch to that method is no edge of it. So a redefinition of the serving method, a more specific method, its deletion, and a session's method at an image's load end nothing (finding 1). The plan says R1 "closes the soundness of T-129 by itself". It does not.
- **Images do not keep the mark as planned.** The image writer drops unknown flag bits. For 17 of 41 checked calls the check instance is another package's method at Julia's types, which the declaring image keeps only by accident; 5 of them live in the system image (finding 2).
- **Under all three parts:** the library reads no declared result for a supertrait's operation. 14 of the 41 records are skipped by every judge, today's and the plan's (finding 3).
- **R2's argument is wrong.** Concrete evaluation in the old world can make the judge refuse a correct method (finding 5, probe P3c). "Not judged, so R1 decides" does not keep false refusals at 0.

What the plan gets right, and should keep:
- The order R0, R1, R2, with R1 as R2's oracle.
- Reading the runtime's list instead of walking at a load.
- "The judge refuses only where its result is outside the declared one", and a differential gate.
- Registry rows before the runs; attributed time; the 1 % guard.
- The honest list of what R1 does not give (one world; a replaced method).

| | Finding | Severity |
|---|---|---|
| 1 | R1 is blind at the dispatch to the serving method | Critical |
| 2 | Images do not keep the marked instances as planned; R1 at a load reads nothing for them | Critical |
| 3 | A supertrait's operation has no declared result for the library: 14 of 41 records are never judged | Critical (in the library; the plan inherits it) |
| 4 | R1's bookkeeping: read points, the list's switch, validation's note, the instance after a refusal | Major |
| 5 | R2: concrete evaluation can refuse a correct method; the judge's policy is not the check's | Major |
| 6 | R0: the entry returns the facts instance; the proof claim overreaches; the choice is not counted | Major |
| 7 | The references and §8: sections changed and not listed; no tension recorded | Major |
| 8 | Cost and order: what E-559 and E-560 do not measure | Minor |
| 9 | Smaller points | Minor |

Severity as in the first review: **Critical** means T-129 would be retired while its guarantee does not hold. **Major** means wrong or missing, and fixable inside the plan.

## 2. Findings

### 1. R1 is blind at the dispatch to the serving method (Critical)

**The plan says** (§3): R1 is "the complete finder". (§9): R1 "closes the soundness of T-129 by itself and is R2's oracle". (§4): R2's misses "are R1's hits".

**The code.** The check instance is an instance of the serving method. Its edges are the calls in its body. Which method serves the call `op(member, …)` is decided one level above, and no instance holds that edge.
- A new method invalidates the **callers** of the specializations it takes over (`invalidate_intersecting`, `_invalidate_dispatch_backedges`, `src/gf.c`). The specialization's own code stays valid: it is still that method's code.
- A deletion does the same (`jl_method_invalidate_core`: `invalidate_backedges` per specialization).
- A membership's replay is the exception. It ends the loser's own instances (`invalidate_intersecting`, the branch `replay && membership_walk_invalidates`).
- An image's validation checks an instance's own edges and its callees' (`verify_method`, `Compiler/src/reinfer.jl`). It does not ask whether dispatch at the instance's signature still selects its method.

**Verified** (probes P1, P6):

| Event | The serving method's instance | The call now |
|---|---|---|
| a more specific method of the operation, `sz(::S) = "one"` | stays valid (`1:inf`) | `"one"`, infers `String` |
| the serving method redefined at its own signature | stays valid | `"one"` |
| the serving method deleted, a wider method takes the call | stays valid | `"any"`; accepted by the library today |
| a later membership, a method at another trait takes the call | **ended** | `"lab"`; accepted today |
| a method below the body (the first review's A1) | ended | |

**What follows.**
- A redefinition of the serving method is the most common edit. R1 does not see it. Today `_check_membership_calls` refuses it before it exists, from the library's records (probe P6 a for a more specific method; the same signature by the code). The plan lists that function as the gap (§1) and does not say that it stays.
- If it stays, the check has three mechanisms, where the references say one: the records' intersection at the operation's own method, R1's list, R2's walk and judge.
- If R2's walk counts the taken-over specialization itself as "a marked instance", R2 finds the first two rows before the definition. Then R1 is not R2's oracle there: the differential gate cannot count what both miss.
- **The deletion of the serving method** is seen by nothing: not today, not by R1, not by R2 (R2 judges definitions only). The member's call returns a result outside the declared one, silently (P6 c).
- **At an image's load** the plan removes the one read that covers the case. Today `_kept_check_result` looks the call up in the session's world, so a session's method that takes the call is inferred and reported (under strict mode). The plan: "`_report_load_memberships!` no longer infers or reads each new membership's records." The image's marked instance passes validation, so nothing is reported.

**Recommendation.** Make the check instance hold the dispatch edge. Settle it in R0: it is part of "which instance is the check".
- **The principled form:** one instance per checked call, under a cache owner of its own, whose edges are the serving instance's CodeInstance, with its backedges stored. It is a caller of the call. `codeinst_as_edge` makes such instances already; `return_type`'s plain answers live under an owner of their own the same way (facts §7.1).
- **Verified** (probe P8): such an instance, made by hand, is ended by Julia at a more specific method, at the serving method's redefinition, at its deletion and at a method below the body. An unrelated method ends nothing. It is not in the cache chain and does not run.
- *Reasoned:* at an image's load, validation checks dispatch at a callee edge's signature (`verify_call` at `edge.specTypes`), so the session's method at a load is found too. Not probed.
- With it, the owner is the mark. No flag bit is needed, and `_check_membership_calls` is not needed as a finder.
- If the plan keeps the mark on the serving method's instance instead: say that the records' intersection stays for the operation's own methods; add the deletion of a serving method and the lookup at a load; change "one mechanism" in the references.

### 2. Images do not keep the marked instances as planned; R1 at a load reads nothing for them (Critical)

**The plan says** (§2): "An image keeps the flags." (§3): at a load only the ended instances are read; the records of new memberships are not read.

**The code:**
- The image writer keeps three flag bits and clears the rest: `flags & (NATIVE_CACHE_VALID | FACTS | G2)` (`src/staticdata.c`, `jl_write_values`, "preserve only JL_CI_FLAGS_NATIVE_CACHE_VALID bits"). A new bit is dropped. **Verified** (the code line).
- For a method of another image, the MethodInstance's cache is not written (`record_field_change(&mi->cache, NULL)`). Such an instance is kept only through `queue_external_cis` (`src/staticdata_utils.c`): newly inferred in this build, and its signature names a type of the image, or a caller in the image reaches it, or it carries the G2 bit.
- An instance that already lives in another image is not written again. A mark set on it lives in the building process only.

**Verified** (probes P7, P7b; TraitTables with TraitCSV, the 41 checked calls):
- 24: the serving method is the declaring package's own. Its instances are written with the method.
- **17: the serving method is another package's, and the call names no type of the package that holds the check.**
  - 7 of BaseTraits: Base's `setindex!`, `getindex`, `firstindex`, `length` (twice), `resize!`, `push!` at `BitVector`. The valid instance lives in the system image for 5, in TraitWorld's image for 2.
  - 10 of TraitCSV's `CSVColumn`: TraitTables' `nrows` and `cell` at `Vector{Int64}` and four more. A plain check instance of these is an external instance for TraitCSV's image.
- R0's plain instance of K1's shape carries no G2 bit (flags `0x8`, probe P2), so that rule does not keep it either.

**What follows.**
- As written, no mark survives any image.
- With the mask extended, the 24 survive. The 17 depend on whether the image's own code happens to call the instance.
- A session that loads the images restores the records without inference (`_restore_checked!`, `_records_from_entry!`). For a call whose instance carries no mark there, nothing ever ends. R1 is blind for it for the whole session, and the load reports nothing.
- E-558's "all 25 answered by their kept instances" does not show the opposite: `_kept_check_result` reads any valid instance of Julia's own owner, marked or not.

**Recommendation.**
- An image keeps the check instances made while it was built in a list of its own, beside the pairs it keeps already (`jl_member_checks_passed_here`), and hands them to validation. Not by the flags, and not by the rules for external code.
- For a check whose instance another image holds (the system image's five): the load gives the record its instance again. That is one lookup per record, and an inference only where none is valid. Say so; the plan says the opposite.
- A gate: after `using` of two packages, every record has a valid check instance. Count 41 of 41.

### 3. A supertrait's operation has no declared result for the library: 14 of 41 records are never judged (Critical; in the library, the plan inherits it)

**The code.** `_declared_result(r)` (`TraitWorld/src/implement.jl`) reads the contract of the record's trait. Where that is not the contract the check read, it looks the operation up by name in the record's trait's own operations. A supertrait's operation is not among them. It answers `nothing`, and every caller reads `nothing` as "the trait no longer declares the operation" and skips the record (`_check_membership_calls`, `_report_load_memberships!`).

**Verified** (probes P10, P11):
- TraitTables with TraitCSV: 14 of 41 records have no declared result. They are `nrows` and `cell` of `Column` at the five `CSVColumn` members, and `getindex`, `firstindex`, `length` of BaseTraits' supertraits at `BitVector`.
- `@trait Sub <: Sup`; `@implement Sub M`; then `supop(::M) = "sup"`: **accepted**. `supop(M())` returns `"sup"`; the declared result is `Int`. The same method at a member of `Sup` itself is refused. The trait's own operation, `subop(::M) = "sub"`, is refused.

**What follows.**
- This is the top-level case the library was thought to cover.
- R1 and R2 judge "within the declared result" through the same record. An ended instance of these 14 would be inferred again and then skipped.
- The plan's tests have no supertrait. T-129 would be retired with the hole in place.

**Recommendation.** Fix it first, apart from R0: the record's declared result is read from the contract the operation belongs to (`r.contract`'s trait), and a redeclaration is looked up there. A test per kind of record. The pattern has a count: records whose declared result reads `nothing` (14 of 41 here); a gate holds it at 0.

### 4. R1's bookkeeping (Major)

Each part is small. Together they decide whether R1 is a backstop.

- **(a) No read point after a deletion.** The deletion hook runs before the deletion (`jl_method_table_disable`: `jl_call_deletion_hook`, then the invalidation). The plan reads the list in "the deletion hook". That read is one event early. **Verified** (the code).
- **(b) No read point at a constant.** A constant's redefinition is noted with no kind and no cause (probe P5: `kind=nothing cause=nothing`). No hook of the library runs there. The entry waits for the next definition, declaration or load. **Verified.**
- **(c) More events than four.** The same path (`jl_invalidate_code_instance`, no cause) serves every binding change: a new or replaced binding, an import that resolves differently, a type redefined. `jl_invalidate_code_instances_new_world` and a member's failed check (`member_invalidate_user`) end code too. R1's table needs a row "any other kind", and a rule for when it is read. *Reasoned.*
- **(d) The list has a switch.** It is filled only while `deep_endings_on` is set. `report_pirates!(false)` and `JULIA_TW_PIRATES=0` clear it (`report.jl`). "Kept while the library asks for it, as now" would turn the member's check off with the pirate's report. The class of check instances needs its own switch, always on. **Verified** (the code).
- **(e) While an image is built** the report is not read (`_report_endings!` returns; `_report_at_load!` is skipped), and a method cannot be deleted ("Method deletion is not possible during Module precompile"). R1's refusal there must raise without deleting, and must be read. *Reasoned.*
- **(f) Validation notes the instance whose own edge failed,** not the root that fails through a callee. `jl_note_deep_ending(edge, initial.codeinst)` sits in the loop over one instance's edges; the root gets its worlds in the cleanup stage, with no note (`verify_method`, `reinfer.jl`). A check instance whose helper's edge fails at a load would not be listed. The note for this class belongs in the cleanup stage. **Verified** (the code).
- **(g) The invariant is not stated:** after each read, every checked call has a valid check instance. Three steps break it. *Reasoned.*
  - The hook takes the whole list, then raises at the first instance outside. The others it took are dropped, and nothing infers them again.
  - R1's own deletion of the refused method ends the instance it just made. A hook does not run for a definition a hook makes (compiler §10.1). The plan does not say who infers the call again.
  - While an entry waits unread ((a), (b)), the call has no valid instance. A definition in that time ends nothing.
- **(h) A refusal for an old fault.** After a warned deletion or constant the standing instance is outside the declared result. Any later definition that ends it is inferred outside and deleted, though it changed nothing. The rule needs the ended instance's own result: refuse only where it was within. *Reasoned.*
- **(i) An image's method found after its activation** has no row. Its kind is a definition. Deleting an image's method and raising from `using` is not what traits §5.10 says ("left inactive … with a warning"). *Reasoned.*
- **(j) "That is the inference its next call needs anyway"** is false for a method compiled by facts. Its next call needs the facts instance. The plain instance is extra work at every ending (probe P2: both exist after a call). 34 of 41.

**Recommendation.** One callback from the runtime, after the world is published and outside the lock, where an ended instance of the class exists, whatever ended it. Or the read points named one by one, with a second call of the deletion hook. State the invariant, and a gate that counts records without a valid instance after each case of §5.

### 5. R2: concrete evaluation can refuse a correct method; the judge's policy is not the check's (Major)

**The plan says** (§4): "Concrete evaluation runs the old world's code. It can only make the judge's result the old one, which passed … It never makes the judge refuse."

**It is not all or nothing.** Concrete evaluation gives the old value **at one call**. The rest of the frame sees the new method through the view. The result is a mix of two worlds, and a mix can be outside while each world is within.

**Verified** (probe P3c, the first review's judge):
- `sz(s) = combine(tag(DEFAULT), tag(s))`. Before: `tag(x) = 1`. The new method: `tag(s::S) = s.x > 100 ? 1 : 0.5`.
- Before: `Int64`. Julia after the definition: `Int64` (`tag(DEFAULT)` is `Const(0.5)`, `combine(::Float64, b) = 2`).
- The judge: `tag(DEFAULT)::Const(1)`, the old value; `tag(s)::Union{Float64, Int64}`, the new type; `combine(::Int, ::Float64) = "mixed"`. Result `Union{Int64, String}`: **refused**.
- The same with a field typed `Real` (M4).
- When it bites: the checked call reaches the new method's function at a constant and at a value, and the old value lies within the new method's inferred result there. Where it does not, inference drops the old value (P3, M1 and M2: the judge keeps `Float64`). So the trigger is a result typed by a union or an abstract type.

**The policy.** The plan (§4): "R0 makes the check plain, so the policy of review 3 (a) is the check's own." The check is not plain below its top frame. A callee compiled by facts is inferred under the facts policy, in an inference of its own (`typeinf_edge`, `typeinf_other_policy`; probe P2: the plain caller's edge names the facts instance, result `Any`; the first review's B2).
- That crossing builds its interpreter without the view and with the global cache (`policy_interp`, `Compiler/src/facts.jl`). **Verified** (the code).
- So below the first callee compiled by facts the judge does not see the new method. In a trait module that is every helper. There R2 accepts, and R1 decides, with R1's two limits.
- If the judge infers such callees plainly instead, it accepts what the check refuses (B2). Still no false refusal, but R2 then judges another inference than the check.

**Also** (*reasoned*):
- The view places the method by pairwise specificity. The runtime sorts and drops matches by recorded interferences. A match the runtime would drop makes the judge's result wider. The plan calls that "a bug of the view"; the gate over random method sets is a test of it, not a bound.
- A wrong acceptance has a backstop. A wrong refusal has none: the user cannot define a correct method.

**Recommendation.**
- Withdraw "never refuses". The judge answers "not judged" where its inference evaluated a call concretely or semi-concretely whose callee's cone holds the new method's function. Count how often on the ports before choosing; if often, R2 judges little.
- Build R2 as a reporter first: it judges and logs, R1 decides. It refuses only once the differential gate shows 0 wrong refusals over the ports' files evaluated again, with P3c's cases in the gate.
- Say what the crossing does under the judge: the view and the judge's cache carried across, or "not judged below a callee of the other policy".
- Weigh the first review's third way again (§5 there): a runtime that restores a replaced method. Then R1 serves alone, and R2's remaining gain is one world.

### 6. R0: the entry returns the facts instance; the proof claim overreaches; the choice is not counted (Major)

**(a) Safe: verified.** Probe P2 made R0's instance by hand: a method compiled by facts, its top frame inferred by the plain native interpreter and cached under Julia's own owner with the plain bit.
- A call compiles and runs the facts instance (flags `0x3b`). The plain one never gets code.
- A plain caller's inference names the facts instance as its edge, result `Any`.
- Every lookup of the runtime and of the compiler's cache resolves the policy from the method first (`mi_policy_facts_at`: a method with a policy of its own ignores the reach), then takes only instances of that policy (`ci_policy_is` in `_jl_rettype_inferred`, `jl_method_compiled_callptr`, `jl_method_inferred_with_abi`, `jl_get_method_inferred_policy`, `jl_get_ci_equiv`, the unspecialized fallback).
- K1's definition ends the plain instance and leaves the facts instance valid.
- *Reasoned:* by compiler §2.1 such instances exist already where a module turns the facts option on after its methods ran. So the kind is not new to the runtime.
- *Reasoned from the code:* G2 for code compiled by facts is not weakened. No facts instance gains an edge to the plain one (edges come from the same lookups). Strict mode's walk does not count it (`_winning_fact` asks for code compiled by facts). The runtime's list does not hold it (`is_deep_facts_code`).

**(b) The entry as written returns the facts instance.** "`typeinf_ext` at the plain policy" looks the cache up first. That lookup resolves the policy by the method, so it returns the method's own instance wherever one is cached. **Verified** (P2, step 4): after a call, `typeinf_ext` with the plain interpreter returns flags `0x3b`, result `Any`.
- Before the method's code exists, the same call makes the plain instance. So the verdict would depend on whether the method ran. In a session after its images, all 34 facts methods have their own instance.
- The entry needs a lookup by the instance's own bit or owner, and a path that infers although the method's code is cached. A test: the check instance after the method ran.

**(c) Two readers the plan does not name.** *Verified* (P2, step 5):
- `enqueue_specialization!` (`Compiler/src/precompile.jl`) walks the chain without looking at the policy. A plain instance without source, or not inlineable, queues the method's instance for the image's native code.
- `holds_plain_code` (`typeinfer.jl`) answers true for it.
- Neither runs the plain instance as the method's code. Both add compile requests while an image is built. An owner of its own would be skipped by both.

**(d) "Plain inference's result is a proof of the method's result" is G1, with G1's exception.** Where a value is decided by inference (facts §2.1), the plain frame and the facts instance differ.
- **Verified** (probe P9): `mk(t) = Vector{return_type(h, Tuple{T})}()` in a trait module, `h` with a run-time site. The plain instance's result is `Vector{Any}`. The method's own code returns a `Vector{Int64}`, which is not within it. The plain frame folds the answer from its own inference of `h`, which crosses to facts. The facts instance asks at run time, and that answer infers `h` plainly.
- Today's check has the same property. R0 does not make it worse. But the plan states a proof, and [GT-33](../open-issues.md) proposes to drop run-time checks on T-129's strength.
- Checked, and consistent between the two: asserted effects (facts §8 applies from plain code too), concrete and semi-concrete evaluation of a plain callee, `return_type` inside Base's neutral methods (the same plain instance runs under both), an operation's declared result (read under either policy). *Reasoned from the code.*

**(e) "Plainly" is a mix.** The top frame is plain; each callee is inferred under its own policy. So K1 (an abstract call in the body) passes and B2 (the same call one helper down, in the same module) fails. The plan's reason, "the policy changes the compiled code, not what the method computes", argues for plain all the way down, which is `PlainRTInterp` (compiler §1.4). R0 keeps the mix and does not say so.

**(f) The choice is not counted.** The first review asked for the count before choosing.
- **Verified** (probe P10): of the 27 records with a declared result, the serving method's own instance is within it in 27, outside in 0. Plain reflection gives the same result in all 27.
- On this workload the method's own instance would serve as the check instance: no extra instance, the references' wording unchanged, and check instances that only a stakeholder or a pirate can end.
- The plan's one case against it is TraitMakie's `MappedColors` ([157](../open-issues.md)). `CLAUDE.md`: "Do not design a port around such a point. Record it as an open issue."
- What plain costs is not measured. A plain check instance is ended by any load that adds a method at an abstract call in the body (K1). Then R1 infers it again, and where the result leaves the declared one it refuses or reports a method of a package that is no pirate and may own the type it names. The check passed by "speculation over the methods that match today" (facts §4.2), and a stakeholder's later method becomes the error.

**(g) The first review's (b) was "an owner of its own".** The plan chose Julia's own owner with the plain bit and does not say why. With an owner of its own, "nothing runs it" holds by construction, (b) and (c) fall away, and finding 1's instance is the same object.

**Recommendation.**
- Count the verdicts under the method's own policy on the three ports before fixing R0.
- If plain stays: record it as a tension (finding 7), say "top frame plain, callees under their own policy", state the proof with G1's exception, and count the check instances each unrelated load ends (E-559).
- Give the check instance an owner of its own, and the entry its own lookup.

### 7. The references and §8 (Major)

The plan's §8 is a real list now. What it leaves out:

- **Facts §7.2** says `infer_return_type` and the check see the code that runs. R0 makes the plain frame the rule for a member's check. §8 lists F-24 "narrowed"; the section's own sentence changes.
- **Compiler §2.3** ("One CodeInstance per MethodInstance and policy"; a method of the facts policy has facts code). R0 adds a plain instance beside it. Gate n15 is listed; the section is not. **Compiler §9** (what an image keeps of the checks, and how) changes with finding 2.
- **Facts §11.2 and traits §5.10: "one mechanism".** With the records' intersection, the list and the walk there are three (finding 1). §8 changes the walk's pruning only.
- **Traits §5.10, the sentence on recursion:** "A call it makes to its own function sees the methods in force, so a self-recursive method's recursion is inferred at the method it replaces." The view replaces a method at the same signature, so the recursion is inferred at the new method.
- **Traits §12.3 and §11.3.** The plan reports at a load in every mode; §12.3 is strict mode's. The new messages (found after the definition; the warnings at a deletion and a constant; the fourth method) belong in §11.3.
- **Lowering §11 and §13** (the table of what runs when; what an image keeps; strict mode's backstop).
- **Compiler §10.1 and §10.2:** a hook after a deletion, or a callback (finding 4); the list's own switch.
- **`design/julia-changes.md`** (the bit or the owner, the notes, the entry, the hook), **the glossary** ("check instance"), **`goals.md` §3**.
- **No tension is recorded.** `CLAUDE.md`: a rule or a choice marked mine that sets one goal against another goes to open issues §2 with its cost and a proposal. Two do:
  - R0: a check by plain inference (the ports pass, T-129 closes now) against stable caches and "limited to no downsides" (check instances ended by unrelated loads; a stakeholder's method refused for a speculated call).
  - R1: a refusal after the definition (simple, complete with finding 1's instance) against "does not exist": visible for one world, and a replaced method not restored. §8 puts it in traits §5.10 and a decision row, not among the tensions.
- **GT-33 and GT-2** change with the plan. GT-33's proposal rests on T-129; after R0 and R1 it may rest on it only with the limits of §3 and finding 6 (d). GT-2's load cost changes with finding 2's lookups.
- **The alternatives** need three more entries: an owner of its own for the check instance; the forward index, with the first review's measurement (1.2 ms) and the reason it lost to a walk not yet timed; a runtime that restores a replaced method.

### 8. Cost and order (Minor)

- **E-559 does not count** the check instances an unrelated load ends. That number is what R0's choice costs (finding 6 f). The first review's "0 of 10,186 methods meet an entry" was read from the cones of the facts instances for 34 of 41, which have no edge at a run-time site. Plain cones have more.
- **It does not measure the images:** 34 more instances, the compile requests of finding 6 (c), the build's time.
- **The check itself costs more.** Today the facts method's frame is inferred without the optimizer (`typeinf_frame(interp, mi, false)`). A cached instance is optimized. E-559's first line covers it; say that it is expected to rise, and what rise changes the plan.
- **E-560 times the walk only.** The first review (§4, R2): "time both on one unrelated load", the walk and the index. The walk is unbounded, not pruned, and runs per method of an image in every mode. The index was measured at 1.2 ms and dropped.
- **Settings:** strict mode on, and the setting `all`, each once.
- **The order.** R0, R1, R2 is right. Before R0: finding 3. Inside R0: the instance's root (finding 1) and what an image keeps (finding 2). R2 as a reporter before it refuses (finding 5).

### 9. Smaller points (Minor)

- "`src/julia.h` uses six of eight": right. Two more stores in `gf.c` rebuild the flags from the policy and G2 bits only (the unspecialized fallbacks). They do not touch a check instance today.
- "Read only by the check and by plain reflection": plain reflection does not read it either. `typeinf_type` infers a fresh frame each time (P2, step 3).
- `_kept_check_result` returns the first valid instance of Julia's own owner. With two policies in one chain it must choose by the mark.
- A mark on a plain method's own instance is never taken off when a membership is taken back. Harmless if the library maps an ended instance to its records by signature and ignores one without a record. Say so.
- `Union{}` is within every declared result. A definition below the body that makes the call always throw is accepted by R1 and R2. That matches traits §5.10, which names ambiguity at the operation's own call only.
- The list is one per process. On two threads, one task's hook can take the other's entries and raise in the wrong definition. Facts §14 says threads are untested; R1 adds a place where it shows.
- W-190 is not in the queue yet; E-559 and E-560 are not in the registry yet. Both are due before the first run.

## 3. The five questions

1. **R0: sound and safe?** Safe: verified (finding 6 a). Nothing picks a plain instance of a method compiled by facts as code to run or as a callee's result; G2 is not weakened. An image keeps what its writer finds: the flag is cleared as the code stands, and an external instance is kept by rules that do not know the check (finding 2). **"A proof of the method's result" is right up to G1's exception:** verified counterexample at a value decided by inference (P9). The entry as written returns the facts instance (P2). The image builder reads the plain instance in two places and queues compiles (P2).
2. **R1: complete where Julia's edges are?** No. The dispatch to the serving method is no edge of the marked instance: redefinition, a more specific method, deletion, a session's method at a load (finding 1, P1, P6). A membership is covered: the replay ends the loser's instances (P6 m). A constant ends the instance but has no kind and no read point (P5). A deletion has no read point after it. Validation notes only the instance whose own edge failed. Proofs without edges: only under asserted effects, which is Julia's own contract, and there the facts instance folds the same way. `return_type`'s folds carry edges (`MethodResultPure(ReturnTypeCallInfo(…))`). Semi-concrete evaluation drops its edges, and the first review's reason holds: with inferred effects, each call it refines has an edge at the wider signature. *Reasoned.*
3. **R2: the judge's argument?** Wrong. A mix of the old world's values and the new world's types refuses a correct method (P3c, verified). "Not judged" yields acceptances only; it does not bound refusals. Also wider than Julia's: matches the runtime would drop, and a lookup past the limit that the method would bring back under it (the plan names the second). And the judge does not see the method below a callee compiled by facts.
4. **Cost and order?** §6 is sound in form. It misses the count of ended check instances, the images, the walk against the index, and the settings (finding 8). The order holds with three insertions. §8 misses sections, the tensions and three alternatives (finding 7).
5. **Contradictions not declared?** Facts §7.2; compiler §2.3 and §9; "one mechanism" in facts §11.2 and traits §5.10; the recursion sentence of traits §5.10; traits §12.3 (a report in every mode); compiler §10.1 (a refusal where "no world is allocated", against a refusal after) is named in the plan's §3 but not as a change to §10.1. `CLAUDE.md`'s rule on a port's weak point (finding 6 f) and on tensions.

## 4. A shape that closes the findings

**S0. The declared result of a supertrait's operation** (finding 3). Small, first, with its gate.

**R0. The check instance is an instance of the call.**
- One CodeInstance per checked call, under an owner of its own. Its edge is the serving instance's CodeInstance: the method's own where the count of finding 6 (f) allows it, else the plain top frame. Its backedges are stored. Its result is the checked result.
- Julia ends it at every event of findings 1 and 5 of the first review, and at finding 1 here (P8).
- An image keeps the list of them with the pairs it keeps. A load validates them, and gives a record whose instance another image holds its instance again.
- The library's records become an index from an instance to its member, operation and declared result. They find nothing by themselves.

**R1. The runtime calls back** where an instance of that owner ended: after a definition, a deletion, a membership, a binding change, a validation. The library infers each again, keeps the invariant of finding 4 (g), and acts by the kind and by the ended instance's own result.

**R2. A reporter first.** The walk or the index, whichever E-560 shows cheaper. The judge with "not judged" at an evaluated call and below a crossing. It refuses once the gate is at 0 on the ports.

## 5. What would change this review

- A count that many members of the ports fail under the method's own policy: then the plain top frame is the serving instance of R0, and the tension of finding 7 is recorded with that count.
- A measurement that an unrelated load ends no plain check instance on the ports: then finding 6 (f)'s cost is small, and the choice rests on the port alone.
- A runtime that restores a replaced method, or a definition judged in a world not yet published: then R2 is not needed, and finding 5 falls away.
- Evidence that the image's own code reaches each of the 17 external instances in every build: then finding 2 is the flag mask only. The review found no such rule.

## 6. The probes

Each ran as `julia-next/julia --startup-file=no -t 1` through `tools-local/onnode.sh`. P1, P2, P3, P5, P8 and P9 load no library. P6 and P11 use `--project=TraitWorld`; P7 and P10 use `experiments/implementation/w159/envs/H/demo`. Scripts and logs: `experiments/implementation/w190/review2/`.

**P1, the dispatch to the serving method** (`p1_top.jl`).
```
a before:                          CI#1 flags=0x18 worlds=1:inf rettype=Int64
a after sza(::Sa) = "one":         CI#1 flags=0x18 worlds=1:inf rettype=Int64      sza(Sa()) = "one"   infer now: String
b after the redefinition:          CI#1 flags=0x18 worlds=1:inf rettype=Int64      szb(Sb()) = "one"   infer now: String
c after delete_method:             CI#1 flags=0x18 worlds=1:inf rettype=Int64      szc(Sc()) = "any"   infer now: String
d before:                          CI#1 flags=0x18 worlds=40005:inf   rettype=Int64
d after helperd(::Sd) = "one":     CI#1 flags=0x18 worlds=40005:40008 rettype=Int64
```

**P2, R0's instance by hand** (`p2_r0.jl`). K1's module: `sz4(t::T4) = Lib2.inner(t.v[1])` under `facts=true`.
```
1. typeinf_ext(plain interp): flags=0x8 rettype=Int64   worlds=39984:inf nedges=9 (the table edge at Tuple{typeof(inner), Any} among them)
2. after a call:  CI#1 flags=0x8  facts=false invoke=false rettype=Int64
                  CI#2 flags=0x3b facts=true  invoke=true  rettype=Any nedges=3
3. infer plaincaller: Any    plaincaller's edge: CI of sz4 flags=0x3b facts=true rettype=Any   is the plain instance: false
   Base.infer_return_type(TM.sz4, (T4,)) = Int64
4. typeinf_ext(plain interp) again returns: flags=0x3b facts=true rettype=Any   is the plain instance: false
   jl_rettype_inferred_policy(nothing, mi, w, w, 0 = plain) returns the plain instance: false
5. holds_plain_code(mi) = true     enqueue_specialization!(all = false) queues the instance: true
6. after Lib2.inner(::String) = "s":  CI#1 worlds=39984:40002   CI#2 worlds=39984:inf     sz4(T4(Any["a"])) = "s"
```

**P3, P3c, the judge's mix** (`p3_judge_mix.jl`, `p3c_judge_mix.jl`; the judge is the first review's probe J).
```
M1 tag(DEFAULT) and tag(s); m: tag(::S) = s.x + 0.5      before Int64   judge Int64                  after Int64   accepts
C2 helper(s); m: helper(::S) = "one"                     before Int64   judge String                 after String  refuses, rightly
M3 m: tag(s::S) = s.x > 100 ? 1 : 0.5                    before Int64   judge Union{Int64, String}   after Int64   REFUSES; Julia after is within
M4 m: tag(s::S) = s.r, r::Real                           before Int64   judge Union{Int64, String}   after Int64   REFUSES; Julia after is within
judge, M3:        %4 = tag1(DEFAULT1)::Const(1)     %6 = tag1(s)::Union{Float64, Int64}   %7 = combine1(%4, %6)::Union{Int64, String}
Julia after, M3:  %4 = tag1(DEFAULT1)::Const(0.5)   %6 = tag1(s)::Union{Float64, Int64}   %7 = combine1(%4, %6)::Const(2)
```
M3's methods: `combine1(a::Int, b::Int) = a + b; combine1(a::Float64, b) = 2; combine1(a::Int, b::Float64) = "mixed"`.

**P5, the list's kinds** (`p5_kinds.jl`). Code compiled by facts in the deep class.
```
after `const K = 2`:        kind=nothing     cause=nothing   code=f
after delete_method(g):     kind=:deletion   cause=Method g  code=h
after p(::Int) redefined:   kind=:definition cause=Method p  code=q
```

**P6, the library today** (`p6_library_top.jl`).
```
c: delete_method(szc(::Sc)): accepted    the instance after: worlds=1:inf    szc(Sc()) now = "any"   infer: String   (declared Int)
m: @implement Lab Sm: accepted           the method that served before: worlds=1:40028   szm(Sm()) now = "lab"   infer: String
a: sza(::Sa) = "one": refused: ImplementError
```

**P7, P7b, where the instances live** (`p7_images.jl`, `p7b_images.jl`).
```
checked calls: 41    serving method compiled by facts: 34; not: 7
24  the serving method is the holder's own
17  another package's method; the call names no type of the holder
    Tuple{typeof(setindex!), BitVector, Bool, Int64} | method in Base | trait of TraitWorld | instance in Base
    (getindex, length twice, resize!: instance in Base; firstindex, push!: instance in TraitWorld)
    Tuple{typeof(nrows), Vector{Int64}}              | method in TraitTables | trait of TraitCSV | instance in TraitTables
    (nrows and cell at Vector{Int64}, {Float64}, {Union{Missing, Int64}}, {Union{Missing, Float64}}, {String})
images' kept (member, trait) pairs: 18; activated memberships: 73
```
The holder is the trait's package where the member type is Julia's.

**P8, an instance of the call** (`p8_call_instance.jl`). `Core.CodeInstance(mi, :member_check, rettype, …, edges = svec(serving CodeInstance))`, then `store_backedges`.
```
a  a more specific method:        before 39987:inf   after 39987:39987   the serving instance 1:inf
b  redefined at its signature:    before 39995:inf   after 39995:39995   the serving instance 1:inf
c  the serving method deleted:    before 40004:inf   after 40004:40004   the serving instance 1:inf
d  a method below the body:       before 40014:inf   after 40014:40014   the serving instance 40010:40014
e  an unrelated method:           before 40022:inf   after 40022:inf     the serving instance 1:inf
e  the hand-made instance does not run: owner :member_check, in the cache chain: false
```

**P9, a value decided by inference** (`p9_rt.jl`).
```
the plain instance (R0's check instance): flags=0x18 rettype=Vector{Any}
Base.infer_return_type (today's check):    Vector{Any}
the method's own code returns a value of:  Vector{Int64}   within the plain instance's result: false
the facts instance: flags=0x3b rettype=Any
```

**P10, the verdicts under the method's own policy** (`p10_own_policy.jl`).
```
no declared result now: 14      (nrows, cell at the five CSVColumn members; getindex, firstindex, length at BitVector)
checked calls 41: the method's own instance within the declared result 27, outside 0, no valid instance 0;
                  plain reflection within 27; the two differ at 0
```

**P11, a supertrait's operation** (`p11_supertrait.jl`).
```
record: Tuple{typeof(subop), M} trait Sub   declared result now: Int64
record: Tuple{typeof(supop), M} trait Sub   declared result now: nothing
subop(::M) = "sub" (the trait's own operation):   refused: ImplementError
supop(::M) = "sup" (the supertrait's operation):  ACCEPTED     supop(M()) = "sup"   infer: String   (declared Int)
supop(::M2) = "sup" (a member of Sup directly):   refused: ImplementError
```

## Addendum: the third version

**Asked by the main session (2026-12-06),** after it rewrote the plan as its third version from §4 above. Checked: the third version as it stood at that hour; S0 in TraitWorld's working tree (680a9bb with its uncommitted changes); the same `julia-next` build. Two new probes (P12, P13) and P10, P11 run again; scripts and logs in `experiments/implementation/w190/review2/`. Nothing here is in force.

**Verdict: nothing blocks building R0 and R1.** The third version closes the nine findings in its design. Four points of its text are still wrong and are cheap to fix before the commit they belong to. One of them, removing `_check_membership_calls`, would break the library's own tests.

### What each finding became

| Finding | Closed? |
|---|---|
| 1. The dispatch to the serving method | Yes, by the instance of the call. But for the state where no one method serves it (below, 2) |
| 2. What an image keeps | Yes in design, and **verified feasible** with the runtime as it is (P13) |
| 3. A supertrait's operation | Yes. **Verified** on the working tree (P11, P10 again) |
| 4. R1's bookkeeping | Yes, but for the callback's "own change only" (below, 4) and the test for one serving method (below, 2) |
| 5. R2's argument | Yes: a reporter until its gate is 0. "Not judged" is written too wide (below, 6) |
| 6. R0's entry, proof, count | Yes: the method's own instance, after a count. The count is 0 of 41 on TraitTables with TraitCSV (P10 again) |
| 7. References | Yes, but for traits §5.11 (below, 1) |
| 8. Cost | Yes, but for the ports' own load in the default mode (below, 6) |
| 9. Smaller | Yes |

### What it still gets wrong

1. **`_check_membership_calls` is removed too early** (§3, last line: "its cases are R1's and R2's").
   - Today it refuses a method of the operation **before it exists**, and the old method stays. R1 refuses after, and a refused redefinition leaves no method at that signature (the plan's own GT-b). R2 is a reporter.
   - So the most common edit, the serving method redefined with a wrong result, would leave the member without a serving method. The library's tests expect the opposite: `test/recheck.jl`, "a redefinition" (`latest(msz, MA()) === 1`, "the old method in force") and S0's own test (`latest(supop, MT()) === 1` after the refusal). **Verified** (the tests' text; P11 again: `supop(M()) = 1` after the refusal).
   - It is the judge at depth 0, and there it needs no view: it infers the new method itself at the call (`_infer_new_method`). Keep it as R2's first case, refusing, until R2 refuses in general. Its role as a finder goes to R1, as the plan says.
   - It also carries the **fixed calls** of traits §5.11 (a default, a forwarder, the wrapper's forwarding: `_FixedCall`). The plan gives check instances to checked calls only. Say which: fixed calls get instances of their calls too, or their intersection stays. Traits §5.11 is not in §10.

2. **The state "no one method serves the call" has no check instance** (§3: "Its one edge is the serving instance's CodeInstance").
   - **Verified** (P12 n): after the serving method is deleted with no fallback, the old check instance is ended and no serving instance exists to name. If nothing is made, a method that serves the call again ends nothing, and with `_check_membership_calls` gone nothing checks it. Traits §5.10: "The method that serves it again is checked against the member's check." An instance whose edge is the method table's at the call's signature is ended by that method (`39990:inf` to `39990:39990`).
   - **Verified** (P12 g): a method that makes the call ambiguous at the member ends the check instance. The call then infers `Union{}`, which is within every declared result. R1's step 2 compares results only, so it accepts. Traits §5.10 says such a method is refused, and the library refuses it today.
   - So: the check instance has two forms (the serving instance's edge; the table's edge at the signature where none or several serve), and R1's test is "exactly one method serves the call, and its result is within", not the result alone. A deletion that leaves none stands, as §5.10 says; a definition that makes it ambiguous is refused.

3. **The owner must be the same object in every session and image.** §3 says "`Compiler.CheckOwner()`, one object for the session". An image writes its check instances with their owner. If the next session's owner is another object, no loaded instance is found by its owner, and the runtime's test for the class fails for all of them. A symbol, or the instance of a singleton type of the system image, is the same everywhere (`:plain_rt` is a symbol; P13 used `:member_check`). *Reasoned.*

4. **"The callback takes the entries of its own change only"** (§4, last line) contradicts "every kind". An ending whose change has no callback point (the kind `:other`, a binding change through an entry the hook does not cover) would never be taken, and its record would stay without a valid instance. Take the entries of its own change and every older one. *Reasoned.*

5. **Gate n72 cannot tell a kept instance from one made again.** "Every record has a valid check instance after the ports load" holds also where the image kept none and the load made all 41 again. Count the instances made again at a load. Expect 0 where no serving instance ended.

6. **Smaller.**
   - §5: "not judged where its inference evaluated a call concretely" is every frame that folds a constant. With it R2 reports little. The qualifier of finding 5 is needed: a call whose callee is among the instances the walk found affected. No blocker: R2 is a reporter.
   - §10 names the forward index as lost; §5 says E-560 times it against the walk first.
   - A serving method that takes the policy of the code reaching it (a boundary; a neutral method under `all`) has up to two instances. Say which one the check reads.
   - The fallback of §3 (the plain top frame for one call) has no mechanism. It is not needed while the count is 0.
   - S0 tests the liveness of the operation's trait only. A member of a subtrait redeclared as a new type now keeps its check at the supertrait's operations. Traits §5.10 says the old type's members keep no check. Decide, and test it.
   - The load now makes the records and looks up an instance for each in every mode. E-559 should time the ports' own load in the default mode (E-558's workload), not only the unrelated load.

### Load-bearing, and verified now

- **S0** (P11, P10 on the working tree): `supop(::M) = "sup"` is refused and the old method serves; 0 of 41 records without a declared result.
- **The count of §3 on the first port** (P10): the method's own instance is within the declared result in 41 of 41, and equals plain reflection's result in all 41.
- **An image keeps and validates such an instance, with the runtime as it is** (P13). A CodeInstance under `:member_check` whose edge is the serving instance:
  - in the cache chain of the package's own method: valid after the load; ended in the session by a method below the body, and by the serving method's redefinition;
  - in the chain of Base's `length(::BitVector)`, pushed to the build's newly inferred list: valid after the load, its edge naming the system image's instance. (Which of the image's rules for external code kept it was not traced; not a rule to rely on.)
  - held only by a global of the package, in no cache: valid after the load, and ended by the serving method's redefinition. So any instance the image writes is validated and gets its backedges. The plan's list needs a place to live and a way to hand it to the library, not a new mechanism.

### Load-bearing, and not verified

- **The count on TraitMakie and the ODE port** (E-559 (a)). It decides the serving instance.
- **At a load, a session's method that takes the call ends the image's check instance.** Reasoned from `verify_call` at a callee edge's signature. P13 shows validation and backedges, not this case. The plan's test for it ("an image's member whose call a session method takes") is the verification; run it before R0's reference change.
- **A membership's replay ends the check instance.** It follows from P6 (the loser's instances end) and P8 (an ended serving instance ends its caller). Not probed as one case; the plan's test A6 covers it.
- **The callback's points for binding changes.** The runtime publishes a world at several entries (a constant, an import, `using`, an export change). Each needs the call, or the residue is `:other` and waits (4 above).

### What blocks what

- **Starting R0:** nothing.
- **R0's commit:** 2 (the second form of the instance) and 3 (the owner). The count on the other two ports before the reference says "the method's own instance".
- **Removing `_check_membership_calls`:** 1. Do not remove it with R0 or R1.
- **R1's commit:** 2 (one serving method as the test) and 4.
- **Retiring T-129:** 5, and the load case above run as a test.

### The probes

**P12, no one method serves the call** (`p12_no_method.jl`).
```
n  after the deletion (no method serves): the check instance 39987:39987   infer: Union{}
n  an instance with the table edge at the call's signature: before 39990:inf   after szn(::Sn) = "again": 39990:39990   szn(Sn()) = "again"
g  before 39998:inf   after szg(a, b::Int) = "amb": 39998:39998   infer: Union{}   methods at the call: 0   Union{} <: Int: true
g  szg(Sg(), 1) raises MethodError
```

**P13, an image and the check instance** (`pkg/CheckKeep`, `p13_image_keep.jl`). The package makes the instances while it is precompiled; a fresh session loads its image.
```
A1 after the load: worlds 39974:inf, edge names Core.CodeInstance of sz
A2 after the load: worlds 39974:inf, edge names Core.CodeInstance of sz2
B  after the load: worlds 39973:inf, edge names Core.CodeInstance of length
C  after the load: worlds 39974:inf   (held by a global of the package, in no cache)
A1 after helper(::S) = "one":      worlds 39974:39988
A2 after sz2 redefined:            worlds 39974:39989
C  after szc redefined:            worlds 39974:39990
```

**P11 and P10 on S0's working tree** (`p11_supertrait_s0.log`, `p10_own_policy_s0.log`).
```
record: Tuple{typeof(supop), M} trait Sub declared result now: Int64
supop(::M) = "sup" (the supertrait's operation): refused: ImplementError      supop(M()) = 1   infer: Int64
no declared result now: 0
checked calls 41: the method's own instance within the declared result 41, outside 0, no valid instance 0; plain reflection within 41; the two differ at 0
```
