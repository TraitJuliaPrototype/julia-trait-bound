# Review: the build that consumes the bounds check's verdict

- **Reviewed:** the proposal [`plans/2026-12-23-build-on-the-verdict.md`](../plans/2026-12-23-build-on-the-verdict.md) (branch `b5-design`, 79dc832) and its probe `experiments/implementation/b5/` (branch `b5`, a36c4c51). Julia c7ca8b0cfd, TraitWorld b67e710.
- **Kind:** an independent review of an architectural choice (`CLAUDE.md`, "What gets a review"). It judges the choice. It looks for no older defects.
- **My runs:** `experiments/implementation/b5c/` (branch `b5-critic`), E-929 to E-931, one run each, in a session.
- **Marks:** *verified* names a log of `b5c/logs/`; *read* names code, a document or a log of b5; *reasoned* has no run. "Mine" marks my own choice.

## 1. The verdict

1. **The recommendation is right: do not replace the rounds now.** Move 5 as adopted is refuted by its own criterion. The proposal should say "refuted", not "when the numbers change".
2. **The rescue is not verified.** The opening rule the probe ran is not the rule the proposal states: an opened call returns `Any`, every later call at `Any` in package code is opened too, and the one pass's code was never given to the verifier. "A sound shape (verified)" should not enter the record.
3. **The verdict is not yet a premise for anything.** Of the 29 ODECore entries the ODE program reaches, 18 do not pass, and the program builds with 0 errors (E-929). Today's 0 errors come from the whole-program build alone.
4. **The two rules that shut out ordinary code are one gap, and the plans already hold the rule.** A box handed to a checked method passes today; the same call with `compiled_for` is refused (E-931). The answer is rule 26's stop at a declaration, with two memberships. It needs no count.
5. **None of the three stages can show the package check to be the wrong architecture.** A package written without knowledge of the engine, classified before anything is fixed, can. It belongs right after stage 1.

## 2. Question 1: the conclusion, and how it is drawn

**The conclusion holds, for stronger reasons than the proposal gives.**
- Move 5 was adopted "on `csvdf` and the city report" (the moves' order, step 8; *read*). On `csvdf` the one pass makes 9 times the instances and misses 271 (*read*, `csvdf-open2`). The proposal then puts `csvdf` outside the premise. That is the goalpost that moved. It does no harm only because the conclusion is not to build.
- The gain is at most 1.6 s of 89 s (*read*, `ode-warm`). It is an upper bound: the one pass leaves `main` untyped (below), so a real one needs a further step.

**The kill criterion.** K1 was met, and the README says so plainly. A rule added afterwards is a legitimate new hypothesis. Its re-run is not a verification:
- **The rule run is not the rule stated** (*read*, `b5/onepass.jl`). `declared_result_type_at_call` is defined as `Any`. A call with an `Any` argument in code that is not Julia's is opened too (`b5_any`). Section 2 of the proposal states neither; it says the callee's result "must not name the stand-in, or a declaration must state it".
- **So the program is untyped from its first opening** (*read*, `ode-open2`). `tmain` holds `solve(…, ::Any, ::Tsit5)::Any`, `last1(::Any)`, `round(::Any)`, `println(::CoreSTDOUT, ::String, ::Any)`. The present build types each of them.
- **The one pass's code was not verified.** `compare` reports errors for the present build only (*read*). "0 errors" is not known for the one pass, in a session either.
- **The rule was fitted on the programs it then passed.** None was held out. The table has 1 round and 7 open calls. The 11 callback programs are the prober's own.
- **Two call sites of the ODE itself stay without an answer** (`with_problem`, 8,712 combinations). Their targets are reached from other sites, so no instance is missing. In a binary such a site is a call without a target: section 8's worst case.

**What survives the probe's method** (it reads the present build's flow tables, in a session):

| Survives | Does not |
|---|---|
| K1 met; K3 met | "misses nothing" as a statement about a binary |
| 0 of 40, and 11 of 28 (finding 567) | 375 instances, 4,588 code instances, 1.18 s as the proposed build's numbers |
| the blow-up at `Any` on `csvdf` | "5 to 17 % more instances because a member is not inlined": part is the untyped `main` |
| rounds 2 to 4 as 7 %, an upper bound on the gain | |

- **Are the table, the ODE and 11 programs enough for "misses nothing"? No.** They support this much: reading the same tables, the one pass reaches every instance the rounds reach, on the programs it was fitted to.

## 3. Question 2: what the package check is for

**What each part gives without the engine** (*reasoned*):

| Part | Gives | Does not give |
|---|---|---|
| the build's rounds | every error at the program's types | an error before a program exists |
| declared signatures (rules 5, 10, 26) | a caller typed by the declaration: separate inference, no caller inferred again when a member joins; sound by the assertion at the result | that the body does not raise |
| a build of the trait's entries at each member, where the member is declared (rule 19; it exists for memberships) | each entry at each member, reported at the membership | two members of two packages that never met |
| **the engine** | the promise for every member not yet written; the blame at the generic code's own line | |

- **So the engine buys one thing:** Rust's and Swift's check at the bound. Julia's code can tell types apart (dispatch by specificity, `isa`, `typeof`); Rust's generic code cannot. The engine's size comes from denying that at a stand-in: `bounds.jl` alone is 3,843 lines (*read*), and wrong acceptances are still found in it (544).

**What the numbers say now:**
- **The verdict does not separate what builds.**
  - ODE: 29 entry methods reached; 11 pass, 17 are not yet, 1 is refused. Table: 11 reached; 7 pass, 4 are not yet. Both programs: 0 errors (*verified*, `reach-r1`, E-929).
  - At example types, 49 of the 50 entries that do not pass and can be asked build with 0 errors; so do 65 of 65 passed ones (*verified*, `reach-r1`, E-930, and b5's `obligations-r1`). The protocol is b5's and weak: `Float64` for every stand-in.
- **A quarter of ODECore's entries carry a cause by rule, as an upper count:** P1 at 40 of 154; every entry with D1 or D2 is among them (*read*, `classify-r1`).
- **In the other direction, 11 of 28** (finding 567). Stage 1 repairs it by building each concrete obligation. That is a check at instances, inside the verdict.

**What would show the check to be the wrong architecture** (mine; none is measured):
1. **Acceptance.** With the container and `convert` tiers in, the entries of a port refused by a rule, read entry by entry, stay above one in ten.
2. **Information.** On the composing failures of open issue 273 and the must-refuse rows a real package can hold, the build at a membership and the program's build catch nearly all, at a line its author can act on. Then the engine is a lint.
3. **Saturation.** The second package needs about as many new declarations of Base as the first.

**Are we near it?** It is not shown wrong. Nothing shows it right either. The one-directional gate (every must-refuse row refused, every package that passes builds) compares the engine with nothing.

**The alternative, stated fairly: declared signatures, and each entry built at each member where the member is declared.** It is C++'s and `--trim`'s check at instances, moved to the `impl`.
- **Keeps:** the rounds; rule 19 as built; no refusal of code that builds; its builds are the package's compiled code.
- **Loses:** the promise for unseen members; the error names the member's line, not the generic line that assumed too much; products of two packages' members.
- **I do not recommend switching now.** I recommend measuring test 2 before more of the engine is built. Stage 1 already moves Julia's half of the verdict to instances.

## 4. Question 3: callbacks and `compiled_for`

**`compiled_for`: the check's half is no new rule.** Rule 7 has it: a method at the trait "opens it once", "as Java's capture conversion and Swift's existentials do" (*read*).
- `count1(c)` with `c` a box passes. `count1(compiled_for(c))` is refused: "left to dispatch at the module's own function". Callee, declared result and caller are the same (*verified*, `open-r1`, E-931).
- So the engine lacks one fact: a wrapper of a member is a value of the trait. The call is then settled by the callee's declared signature (rule 26).
- **The build's half needs nothing while the rounds stay.** They split this call today.

**What the rule asks of a callee's result, and what the ports' callees return** (*read*):

| Call | Result | Meets it |
|---|---|---|
| `take(compiled_for(c), idx)`, TableCore | `Vector{eltype(c)}`, not declared | **no** |
| `sortperm_col(…)::Vector{Int}`, `summarize(…)::ColSummary`, `floats(…)::Vector{Float64}` | concrete, asserted at the call | yes, by the assertion |
| `fillcolumn(compiled_for(e), …)`, CSVCore | `Bool` | yes |
| `solve` of a problem made with `compiled_for(f)`, ODECore | `ODESolution{T,P}`, `CoreSolution{T}`: no parameter for the function | yes |

- **`rows`, `head` and `sortby` all go through `take`,** and stage 2's gate names these three. With a box in place of the wrapper the same caller is still refused. With `take`'s result declared at the trait it passes (*verified*, `open-r1`: `rowsbox`, `rowsdecl`).
- So the gate needs the port to declare `take`'s result, or a rule that packs a result to its bound (`Vector{<:CellType}`; Julia's types can say it).
- **ODECore's 12 entries under D1 are mostly no openings.** Most of their messages are constructions at an open function type: `Compiled(PartialFn(unwrap(k), p))`, `ODEProblem{T,P,typeof(r),typeof(jk)}(…)`. One of the class's 10 lines hands a wrapper to the module's own function (`_by_duals(u0, jk)`) (*read*, `obligations-r1`, a sample; `sites-r1`). So the opening rule reaches TableCore's 4 entries and that line. Finding 568's "16 of 83" overstates it.

**Callbacks: the proposal is the right rule. It is a membership check.**
- `f` given where the callee declares `Callable{A,S}`: read `f` at `A` against `S`.
- It is sound where the callee passed its own check: the callee can then call `f` only at `A` (*reasoned*).
- For Base's `map` it rests on a declaration no check reads. As `Vector{S}` that declaration is false: `map` narrows the element type by the values it meets (*reasoned*, plain Julia).

**One rule for both** (mine): a call at a value known only by its bound is settled by the callee's declared signature. The caller shows the argument is a member: a wrapper is one by construction, a function by being read at the trait's types. The callee is checked once, at its own stand-in.

**Against Swift and Rust** (from memory of the languages, no source looked up now):
- **Rust's `impl Fn(T) -> S`:** the same check. Rust infers `S` from the closure into the result. Here the caller passes `Type{S}` (rule 7's `mymap`), since a function's type does not carry its result.
- **Rust's `dyn Fn`:** the box `Dynamic{Callable{…}}`. Equal.
- **Swift** opens `any P` at a generic call and erases the result to its bound; an invariant position stops the opening. The packing above is that erasure.
- **The loss:** Swift's callee runs for any member through a witness table, compiled once and apart. Here full speed means code per member, so the build must know the members. The opening is not separately compilable; rule 24's table is the nearest answer.

## 5. Question 4: helpers chosen by type, with no fallback

- **The count does not measure the idiom.** P1 is at 83 lines, in 192 distinct calls; 121 of them have an argument already at `Any` (*verified*, `sites-r1`). `push!(::Any, …)` and `_core_function(::Any, …)` are cascades. P2's 12 entries are one line.
- **The cases that are the idiom** (`_state(u0)`, `_promote_state`, `_enter_callback!`; *read*): a public argument without a type, whose helper's methods are its real type. The rule asks the author to write that type. That is rule 5, the design itself.
- **It needs more than a message:** the audit should propose the bound from the helper's methods, as rule 5's audit proposes results.
- **Where it would be at odds with Julia:** if the bounds so proposed are mostly abstract types that are no traits (`AbstractVector`). Each is then a gap in the surface, to be counted as one. Not measured.

## 6. Question 5: the order

- **Stage 1 first: yes, as an instrument.** It makes the verdict say what it knows, and reports what a program reaches. It cannot show the architecture wrong.
- **Then not stage 2.** One package written by people who do not know the engine, checked as it is, read entry by entry, nothing fixed. A day or two.
  - **Which:** `Statistics`, in the tree under `julia-next/stdlib/`: `mean`, `var`, `std`, `median`, `quantile`, a few hundred lines. By what I know of it, not read here: functions given to Base's reductions, helpers by type, types computed from values.
  - **What it decides:** whether callbacks and `compiled_for` are the two idioms to take first; the first numbers for tests 1 and 3.
  - **Against the design:** the unfinished surface set aside, more than a quarter of its public methods need a change of the API or of the code's shape, not a signature, a fallback line or a declared result. Or fewer than half pass with signatures alone.
- **Then stages 2 and 3 as the one rule of §4,** and TableCore to 21 of 21, its program's binary against its session.

## 7. Question 6: what the proposal does not tell

1. **Where the other 86 s of the 89 s go.** Inference is 2.9 s. The cost of a build is elsewhere, and no profile is cited.
2. **How many reached entries pass.** Premise 2 of section 8 fails on both demonstrators.
3. **That the rule probed returns `Any`,** and opens every call at `Any`.
4. **That rule 7 holds the opening,** and that a box passes where the wrapper does not.
5. **That section 6 counts entries, not code.** One failing helper counts once for each entry that reaches it. All of D2's 27 entries are also P1's, and 26 are E2's (*read*, `classify-r1`): the entries that reach the callback tables and the front end. The ranking of idioms rests on finding 545 and on judgement, not on these counts.
6. **An alternative to the check.** Section 10's four rows are all builds. The recommendation makes the verdict the main work, and compares it with nothing.
7. **A test of "behaves as its session".** Section 3 points to section 9 for it; section 9 is the cost table. Gate n240 is the first.
8. **What backs an obligation at an open type.** Stage 1 asks concrete obligations only. The 27 passed ODECore entries at a box stay unbacked.

## 8. What I would do next, ranked

| # | Step | The result that would change my mind |
|---|---|---|
| 1 | Record move 5 as refuted. The opening rule's build half: a hypothesis | a held-out fully typed program, declared results in place of `Any`, the one pass's code verified with 0 errors and no site without an answer |
| 2 | Stage 1 as proposed, with the reach report (E-929's table) for both programs | none needed; it is cheap. If few entries stay "passes and builds", test 1 is failing early |
| 3 | The blind package, classified, nothing fixed | the thresholds of §6 |
| 4 | Test 2: the composing failures and the must-refuse rows against three catchers (the engine, a build at the membership, the program's build) | the engine alone catches a third or more of the rows a real package can hold, or names a clearly better line: then the engine is justified and the alternative is closed |
| 5 | The one rule of §4, with the packing or with `take` declared; TableCore to 21 of 21 | a third port whose callees of a handed-on wrapper mostly return a type built from the member: then the packing is required, not a choice |
| 6 | A profile of the ODE's 89 s | — |

## 9. Findings (for the findings list)

- **575.** The opening rule's build half was run in a weaker form than stated: opened results are `Any`, calls at `Any` in package code are opened, the program's `main` is untyped from its first opening, and the one pass's code was not verified. `b5/onepass.jl`, `b5/logs/ode-open2.log`.
- **576.** The verdict is no premise of today's builds: of the entry methods the ODE program reaches, 18 of 29 do not pass; of the table's, 4 of 11; both build with 0 errors. At example types 49 of 50 asked entries that do not pass build. E-929, E-930.
- **577.** `compiled_for` is refused where the same call with a box passes; a callee whose undeclared result is built from the member's cell type (TableCore's `take`) is refused with a box too, and passes once its result is declared at the trait. Stage 2's gate depends on it. E-931.
- **578.** E-923's classes count entries, not code, and D1, D2 and P1 do not measure the idioms they are named for: ODECore's D1 is mostly construction at an open function type; every D1 or D2 entry is also P1; 121 of P1's 192 distinct calls are at `Any`. `b5c/logs/sites-r1.log`.

## 10. Not checked

- No binary was built or run. The engine's code was not read.
- E-929 matches entries by method: a keyword method's body is another method, so "reached" is a lower count.
- E-930 uses b5's example types. A path that only raises counts as built.
- ODECore's D1, D2 and P1 were read by a sample of their messages, not entry by entry.
- The must-refuse corpus and open issue 273's patterns were not run against the alternative. Test 2 is proposed, not done.
- Swift's and Rust's rules are from memory. `Statistics`' source was not read.
- One run of each, one build.
