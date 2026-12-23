# The build that consumes the bounds check's verdict

**Status:** stage 1 built; the rest is a proposal, corrected after [its review](../reviews/2026-12-23-build-on-the-verdict.md). The design of move 5 of [the architecture moves](2026-12-13-architecture-moves.md), with a probe (E-921 to E-923). Not normative.

- The rules named here are those of [the fully typed packages](2026-12-09-fully-typed-packages.md).
- *Verified* names a log of the probe's directory, `experiments/implementation/b5/` (branch `b5`). *Reasoned* means no run shows it.
- "Mine" marks a choice of this document's author.

## 1. Recommendation

**Do not replace the rounds. Move 5 as adopted is refuted by its own criterion (section 11). Make the verdict say first what it knows about a build.** (Mine; the review agrees.)

1. **The verdict must say whether Julia's code builds.** Today an entry passes while the Julia code it calls dispatches at run time. 11 of 28 written entries pass and do not build (*verified*, `gaps-r1`). So the claim of rule 18 does not follow from the verdicts.
2. **The check must settle a call at a value known only by its bound.** The engine refuses `compiled_for(x)` handed to the module's own function, where the same call with a box passes (*verified*, the review's E-931). It is one rule with the callbacks (section 12), and comes after a package written without the engine has been classified.
3. **The build keeps today's rounds** and reports any error in a passed entry as a defect of the check.
4. **The count after one inference is a hypothesis, for fully typed code only.** As stated it failed on the ODE. On `csvdf`, a program move 5 was adopted for, it needs 9 times the instances and still misses 271 (*verified*, `csvdf-open2`). A rule added after the failure reached every instance of the programs it was fitted to; section 2 says what was run and what that does not show.
5. **It would buy little today.** Rounds 2 to 4 of the ODE are 7 % of its inferred code instances. All its inference takes 2.9 s warm, in a build of 89 s. And the rounds could not be deleted while any program uses a plain package, so there would be two builds to keep.

**The verdict is no premise of today's builds:** 18 of the 29 ODECore entries the ODE program reaches do not pass, and 4 of the table's 11. Both programs build with 0 errors (*verified*, the review's E-929).

## 2. The opening rule

- **The problem.** `core = compiled_for(f)` gives a value of type `Compiled{X} where X<:Callable{…}`. A record around it has the type `CoreProblem{Float64,F} where F<:…`. A callee inferred at that family knows nothing about `F`, and gives `Any` from there on.
- **The rule.** A call whose argument's type hides a member's form is not inferred at that type. It is *opened*:
  - **the check** reads the callee once, with the hidden type at one fresh stand-in. The callee's result must not name the stand-in, or a declaration must state it;
  - **the build** leaves the call open and lets the count answer it, once per member.
- **It is known elsewhere:** opening an existential, as Swift does at a call that takes `some P`.
- **What the probe ran is weaker than this rule** (`onepass.jl`):
  - an opened call's result is `Any`, not its declared type;
  - a call with an argument at `Any` in code that is not Julia's is opened too;
  - so the program's `tmain` is untyped from its first opening: `solve(…)::Any`, `println(…, ::Any)`;
  - the one pass's code was never given to the verifier. Its errors are not known.
- **What it shows:** reading the present build's flow tables, that pass reaches every instance the rounds reach, on the programs it was fitted to. The ODE goes from 7,822 instances and 408 unanswered calls to 375 and 2 (`ode-r2`, `ode-open2`; the present build has 321). The rule as stated is a hypothesis.
- **What would verify it:** a fully typed program not used so far, declared results in place of `Any`, 0 errors from the verifier on the one pass's code, and no call without an answer.
- **The check's half is not a new rule.** Rule 7 holds it already: a method at the trait opens the value once (section 12).
- **Its limit:** only fully typed code. In plain code the hidden type is often `Any`, and opening there is wrong: `csvdf`'s calls then reach about 4,000 types each.

## 3. What would show this wrong

- **The recommendation to wait** is wrong if a fully typed program spends much of its build in rounds. My threshold: rounds after the first take a quarter of the build's time, or a set is still growing after 16 rounds while its types do not grow. Then build the count.
- **The first stage** is wrong if few entries stay "builds" once Julia's code is asked. In the two cores it is all 40 obligations asked (*verified*, `obligations-r1`). In a package that prints and sorts open values it may be few.
- **The opening rule** is wrong if the callees of `compiled_for` in the ports mostly return a value that names the hidden type. Then the stand-in escapes, and the check would refuse the barrier for another reason.
- **The whole claim** is wrong if a binary behaves otherwise than its session in a program whose entries all pass and build. Nothing here tests that; gate n240 is the first test.

## 4. Question 1: what the build takes, and what it still works out

**It takes, per entry of a package:**

| Item | State today |
|---|---|
| the verdict, with what it read (versions, methods) | exists |
| the declared signature: the type a call to it has in a caller | exists |
| obligations on Julia's code and other owners' code, with the caller | exists |
| **for each obligation at concrete types, "builds with 0 errors" or the first call that does not** | missing |
| **the openings: calls at a hidden member's form, with the callee** | missing |
| **the callbacks handed on:** which function, to whom, at which types it is called | missing for D2 (section 6) |

**It still works out:**
- the code of every reachable instance at the program's concrete types. A verdict is about stand-ins; it holds no code;
- the members of each set, which only the whole program knows;
- obligations whose types become concrete only in the program;
- types that grow, which need a bound (section 5).

**What a package's image must hold beside the verdict:**
- the answers to its concrete obligations. They depend on the build of Julia and on the signature alone, so the session's store can share them (*reasoned*);
- for the count, if it is built: per body, the places its values flow between, and its open calls. Without them the count reads every body again. The probe did so: 0.09 s warm on the ODE (`ode-warm`), so I would not store them (mine).

**What the build does with a failed premise:**
- An entry the program reaches is not yet or refused: today's closed build runs, and its report names the entry. The program may still build. Rule 18 promises nothing for it.
- An entry that passes and "builds", but the build finds an error in it: the check has a defect. The report says so in those words.

## 5. Question 2: where members come from

**From flow: a type is a member of a set at a place if a value of it can reach the place.** Not from the types that exist.

- **Types made, met with the memberships, over-count** (the review's §5.4 proposed it). `Column` has 5 members by flow and 22 by types made; two `Callable` sets have 2 and 16, 2 and 15 (*verified*, `table-r1`, `ode-r2`). Any vector is a column and any closure is a `Callable`. In Rust an `impl` names its type; here a family joins at once.
- **The order:** infer `main` and what it calls, once each. Find the open calls. For each, take the types that reach its arguments, look up the method, infer it once, and let its result flow to the call's place. Repeat for what is new.
- **Why one inference of each instance is enough:** a caller sees a call through its declared type, or leaves it open. Neither depends on the members. So no caller changes when a member appears.
- **Why it ends:** sets only grow, and the types a program can write are finitely many. **This fails for types that grow:** `s = wrap(s)` in a loop is right code, and the count does not end (*verified*, `grow-r1`). A bound is needed, and the build refuses past it, naming the loop. The present build refuses it too, after 17 rounds and 58 s.

| Case | Where its member comes from | Verified |
|---|---|---|
| a value of an abstract place | the values stored to the place | `callback-r2` |
| a container of members | what is pushed to a container of that type; one place per container type | `callback-r2` (`through_dict`), `table-open2` |
| a member made by a computed type | a new type in the branch that makes it, if the type is known there | `callback-r2` (`computed`) |
| a type computed as a value (`similar(a, T)`) | **no answer:** a type value is not a counted member, unless its trait lists it | `gapsone-r1`: calls stay open |
| a callback stored for later | the place it is stored in; its call reads the place | `callback-r2` (`later`) |
| a call with several arguments of no known type | **no answer past the bound:** the count loses which go together | `ode-open2`: 8,712 combinations |

The last is a rule for package authors: a helper that takes several values of no known type declares its result, or is called behind one opening.

## 6. Question 3: the entries that do not pass

The classes come from the engine's messages by pattern (`classify-r1`). An entry counts under each of its causes; "alone" has no other cause. **They count entries, not code** (the review's finding 578): a helper that fails counts once for each entry that reaches it, every D1 or D2 entry of ODECore is also P1, and 121 of P1's 192 distinct calls are at `Any` already.

| Cause | TableCore, 9 (alone) | ODECore, 74 (alone) | Verdict on it |
|---|---|---|---|
| Base's container functions, `convert`, numbers and text undeclared at an open value | S1 2 (1), S2 1, S3 4 (3) | S1 42 (13), S2 36 (1), S3 1 (1) | **unfinished:** the surface |
| a contract's bare operation, too many arms, another package's check not kept | E3 2 | E1 8 (8), E2 33, E3 18 | **unfinished:** the engine |
| another package's undeclared function; a test that is no `Bool` | — | P3 16 (3), P2 12 | **the port** changes |
| helpers chosen by type, none for some type under the bound | — | P1 40 (4) | the port, **or the rule** |
| **a member's form handed on** | D1 4 (3) | D1 12, of which one line, `_by_duals(u0, jk)`, hands a wrapper on; the rest are constructions at an open function type | **the engine lacks a fact** |
| **the package's function given to another owner's function** | — | D2 27, an upper count | **the rule excludes it** |

**Ordinary idioms the rules exclude, ranked by judgement (mine), not by the counts above:**

1. **One's own function given to another package or to Julia:** `solve(f)`, `map(f, xs)`, a `do` block (finding 545).
   - *Proposal:* where the callee's argument is a `Callable` trait, read the function there, at the trait's argument types and against its result. For Julia's `map` and its like, a declaration of Base's says at which types it calls its argument.
2. **`compiled_for(x)` over members.** It is the design's own way to full speed, and three of TableCore's nine have no other cause.
   - *Proposal:* the one rule of section 12.
3. **Helpers chosen by an argument's type, without a method for every type.** Julia's habit is to let the `MethodError` speak.
   - *Proposal:* keep the rule. The author adds a fallback that throws, or narrows the bound. The message should give that line.
4. **A function kept to run later:** a `Task`, a finalizer. The engine says not yet for `Threads.@spawn`; the program builds (`gaps-r1`, `spawns`).
   - *Proposal:* read it where it is made. Its argument types are known there.
5. **`@info`.** No rule excludes it; the engine refuses it falsely, for a method `shouldlog(::Nothing, …)` that no run needs (finding 571).

`string(x)`, `Float64(x)` and `push!` at an open value are as ordinary, and are only unfinished.

## 7. Question 4: Julia's own code

- **The build infers it as today,** at the program's concrete types, to the same trim check. It holds no stand-ins and has no verdict.
- **What passes and builds** (*verified*, `gaps-r1`): `println`, `string`, `parse`, `repr`, `sort` by a key, regular expressions, an empty `@sync`, `sleep`, a finalizer, a lock, `try`.
- **What passes and does not build:** `sort`, `==`, `hash`, `join` and broadcasting over `Vector{Any}`, a `Dict{Any}`, `sprint(showerror, e)`, `readlines(path)`, `show` of a struct with an `Any` field, `run(cmd)`.
- **Could the count answer these?** For 7 of the 11, yes. `run` then grows from 259 to 1,087 instances (*verified*, `gapsone-r1`).
- **My choice:** no. A dispatch inside Julia's code is answered "does not build", with the call that causes it. The exceptions are fixed in Julia's code, one by one: `readlines` and `showerror` first.

**Do rounds come back by the back door?** For fully typed code, no: a member found in Julia's code opens no caller again. But if Julia's code is also split over members in inference, as now, a grown set changes its callers, and the rounds are back. The count needs that split off everywhere, or it is no count.

- **Tasks and finalizers** must be starts of the count. The present build handles them (`gaps-r1`). The probe's pass does not follow a finalizer: 28 such calls are left on `csvdf` (`csvdf-open2`).
- **`ccall` callbacks** are not covered: C calls the function at a place no flow reaches. Each `@cfunction` must be a start of the count (*reasoned*).

## 8. Question 5: the guarantee

**The claim:** a program builds with 0 errors and behaves as its session, if

1. its own entry is fully typed;
2. every package entry it reaches has passed, with the versions the build uses;
3. every obligation on Julia's code builds, at the program's types;
4. every place a value can flow through is known to the build;
5. no type grows without a bound;
6. the session and the build choose the same method for each call.

| Premise | What breaks it today |
|---|---|
| 2 | finding 544: a wrong acceptance at two keywords; the engine's open findings before it is switched on |
| 3 | finding 567: the verdict does not ask. In the program's build it is asked, so the result is a refusal, not wrong code |
| 4 | `ccall` callbacks; a builtin whose result has no known type. **The worst one:** a member missed is a call without a target in the binary |
| 5 | `grow-r1`; refused past the bound |
| 6 | finding 540: code compiled before a membership keeps its old answer in the session |

- Premises 1, 2, 3 and 5 fail safely: the build refuses.
- **Premise 4 must be made to fail safely.** A call with no target for a value raises the session's `MethodError` only where no method exists. Where one exists and was not counted, the binary must stop with a message that names the type (mine).

## 9. Question 6: what it buys

| Program | Present: rounds, instances, code instances inferred | One pass with the opening rule | Warm inference, present and one pass |
|---|---|---|---|
| table | 1, 295, 3,532 | 311, 3,554 | 0.81 s; 0.73 + 0.03 s |
| ODE | 4, 321, 7,995 | 375, 4,588 | 2.91 s; 1.18 + 0.09 s |
| csvdf (plain) | 3, 4,258, 45,224 | 40,346, 93,229 | not run |

Logs: `table-warm`, `ode-warm`, `csvdf-open2`; one run each, in a session. The same counts in a second run after the probe's last change (`ode-open3`, `table-open3`).

- **The one pass's numbers are those of the pass the probe ran** (section 2), with `tmain` untyped. They are no numbers of a build.
- **Compile time:** at most 1.6 s of the ODE's 89 s. Nothing on the table. Where the other 86 s go is not profiled.
- **Code size:** not measured. The one pass has 5 to 17 % more instances, part of them from the untyped `tmain`, part because a member's method is not inlined into its call. A step after the count must inline them again, or run time suffers (*reasoned*).
- **Where rounds do cost,** 55 % of `csvdf`'s inferred code instances, the code is plain and the one pass does not serve it.
- **Against plain `juliac --trim`:** not measured anew. It refuses `csvdf` with hundreds of errors (E-566). For fully typed code the gain is the 0 errors, not the time.

## 10. Question 7: the alternatives

| Alternative | Keeps | Loses | Taken |
|---|---|---|---|
| **A. Rounds, with the verdict as premise** | one build for plain and fully typed code; inlined members; no new code generator | inference again when a set grows; members known only after the last round | **now** |
| **B. A count over the whole program after one inference** | no caller inferred twice; members decided by one rule; an error has one cause | a second build beside A for plain code; a new step to inline members | **when section 3's threshold is met** |
| B′. The same with types made instead of flow | no flow tables | 4 to 8 times the members (K3) | no |
| **C. A table of members by use, as Rust's `dyn`** (rule 24) | code grows with members, not with combinations; a set of any size builds | inlining, and unboxed results at the call | past the bound of 1,024 members, in A or B alike |

- C answers a set that is too large. It does not say which members exist, so it needs A or B for the count.
- C does not answer the ODE's 8,712 combinations either: a method chosen by several arguments needs a table per combination.

## 11. The probe against its kill criterion

**Move 5 as adopted is refuted.** K1 is met on the ODE and on `csvdf`, and `csvdf` is one of the two programs the move was adopted for.

The criterion was committed before the first run (`b5`'s first commit).

| Criterion | Result |
|---|---|
| **K1:** a member or instance the present build needs and one inference cannot reach | **Met.** The ODE missed 33 instances, 4 of them at methods never reached (`events_after!`, `fd_jacobian!`, `_ad_jacobian!`, `lorenz!`), and 2 members. With the rule added afterwards, in the weaker form of section 2: 0 on the ODE, the table and the callback programs. **Met on `csvdf`** with it too |
| **K2:** more than one in ten obligations of passed entries do not build | **Not met** in the cores, 0 of 40. The written entries show the premise is still false: 11 of 28 |
| **K3:** types made give more than twice the members | **Met** |

As the criterion says, K1 changes the design. The count is no longer proposed; the rule that might bring it back is a hypothesis with its own test (section 2).

**The holes that remain, by name:**
- `solve_ode`'s `with_problem(Any, ODEProblem, Any, …)`: 2 calls past the bound.
- `csvdf`: 271 instances, 151 of them at methods never reached (among the 60 listed: `parsecells!`, `parsecell!`, `_narrowsource!`, `_unwrapfailure`), behind 64 calls without an answer.
- Growing types; types computed as values.

## 12. The first stage, with its gates

**Stage 1: the verdict says whether it builds** (built: TraitWorld branch `b5s1`; `experiments/implementation/b5s1/README.md`; both gates pass).
- For each distinct obligation at concrete types, run the closed check on it alone. Keep the answer with the verdict.
  - The answer needs the build's replacements of Base's methods, which a process that writes an image does not read. So it is made in a session, once in a world; an image keeps the verdict without it.
  - An obligation at an open type is reported as unbacked.
- A passed entry whose obligation does not build is reported as "passes; does not build ahead", with the call. It stays fully typed in a session.
- The build reads the entries `main` reaches and states whether rule 18's claim holds for this program.
- **Gate n239:** on the 31 written entries of `gaps.jl`, "passes and builds" agrees with the closed check on all. On the two cores, every such entry that can be asked at concrete types builds with 0 errors.
- **Gate n240:** the table's and the ODE's programs, as trimmed binaries: the report names every entry they reach with its verdict, no passed entry has an error, and each binary prints its session's output.

**Stage 2: a package written without the engine** (`Statistics`), checked as it is and classified entry by entry, nothing fixed. Beside it, the must-refuse rows against three catchers: the engine, a build at the membership, the program's build. The first shows whether the rules shut out ordinary code; the second whether the engine catches what the builds do not. The thresholds are the review's (§3, §6).

**Stage 3: one rule for `compiled_for` and for callbacks** (the review's §4). A call at a value known only by its bound is settled by the callee's declared signature. The caller shows the argument is a member:
- a wrapper of a member is one by construction;
- a function is one after it is read at the trait's argument types against its result.

The callee is checked once, at its own stand-in. **Open:** the result of TableCore's `take`, `Vector{eltype(c)}`, is not declared, and `rows`, `head` and `sortby` all go through it. A box in place of the wrapper is refused there too, and passes once the result is declared at the trait (E-931). Either the port declares it, or a rule packs a result to its bound. A third port decides.

**Then** a profile of the ODE's 89 s. The count comes back only through section 2's test and section 3's threshold.

**Where I differ from the review:** in no recommendation. One qualification on finding 568: its count for the check is overstated, as the review says. Its other half is a different fact: "infer once" broke at records of a member's form (`CoreProblem{Float64,F} where F`), which the check does not refuse and stage 3 does not touch.

## 13. Not checked

- The rule of section 2 as stated, and the verifier on the one pass's code.
- No binary was built or run with the count. Its speed, its size and its equality with the session are not known.
- That the flow tables are complete. The probe read the present build's, so a flow both miss is not seen.
- 27 passed ODECore entries at a box, and obligations at open types or on other owners' code.
- The classes of section 6 were not read entry by entry.
- One run of each, on one build: julia c7ca8b0cfd, TraitWorld b67e710.
