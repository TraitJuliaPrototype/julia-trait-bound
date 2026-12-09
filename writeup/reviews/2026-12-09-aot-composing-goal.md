# Review: the goal "compiling ahead composes from fully typed packages" (2026-12-09)

**Asked by the main session (2026-12-09),** on the goal the user stated that day: "Compiling ahead should follow from a property of the packages, not from trying the build: A program whose own code is fully typed, and which uses only fully typed packages, builds ahead with 0 errors." The record reviewed: [the goals](../goals.md) (G-6), [open issue 273](../open-issues.md#4-design) and Q-3, [traits §14](../reference/traits.md#14-concreteness-and-fully-typed-mode) and [§16](../reference/traits.md#16-compiling-ahead-closed-programs), [compiler §2.7](../reference/compiler.md#27-fully-typed-mode), [§7.5](../reference/compiler.md#75-io), [§7.6](../reference/compiler.md#76-a-closed-build), the decision row in [the decision log](../record/decisions.md) §18, [alternatives §8](../design/alternatives.md#8-compiling-ahead).

**How it was done.** By one Fable agent, hostile but fair. No further agent was used.
- Read: the documents above; traits §5 to §13; facts §1 to §5 and §13; compiler §6 and §7 and the rows C-86, C-87, C-115, C-156; open issues 156, 179, 181, 218, 243, 269 to 272; the evidence for G-6; the registry rows E-368, E-561, E-566; rows 248 to 275 of [Julia's changes](../design/julia-changes.md); `TraitWorld/src/atbox.jl` and `fullytyped.jl`; `julia-next/Compiler/src/verifytrim.jl`; `TraitTables/src`; [the comparison with other languages](../design/other-languages.md) and its research note.
- Ran five small probe scripts on compute nodes (§6): 52 verdicts of `fully_typed`, the closed build's own check run in a session. No trimmed build was made: the check agrees with the build on 13 of 13 programs (E-561).
- Ran a static count over the ports' sources (§6.7): parsed, nothing loaded, names classified by spelling. It is an estimate, not the audit tool open issue 273 asks for.
- Fetched primary sources on Rust, Swift, Haskell and Mojo (§7).
- The build: `julia-next` 3d43eecdcc, TraitWorld a12c531, TraitTables e1ec1f4; the product setting; strict mode off; one thread; nodes csp14c01 and csp14c02 at load 27 to 46. Single runs.
- Each finding says **verified** (a probe's output, a code line, a registry row) or **reasoned**.
- The probes' scripts and outputs are in `experiments/implementation/aot-review/` (README). §6 holds their cases and outputs. A number taken from here into the evidence needs its registry row and a run of its own.

**Status.** Findings for the main session and the user. Nothing here is in force.

## 1. Verdict

**The goal is right. The rule recorded for it does not give it.** The five patterns are real: two were found again on a demonstrator that "builds with 0 errors" (§6.5). A property of the packages is what Rust, Swift and Haskell have. But rules (a) to (c), as worded, are neither sufficient nor well defined, and the claim's conclusion can hold while the program cannot run.

- **The sentence that carries the proposal is false as built.** Open issue 273 says "code bound by a trait avoids all five". Four probes show trait-bound code that passes its definition-time check and is refused, or can only throw, at a member the package never saw (finding 1).
- **The check that rule (a) asks for does not exist.** At a definition the closed check passes a method that is not fully typed, because a set with no member makes the code after the first operation dead (finding 2).
- **"0 errors" is the wrong conclusion.** A call that can only raise is a warning of the verifier. Four of the probes' entries pass the build's check and can only throw (finding 3).
- **Rule (c) is decided two ways at once.** "Refused, or at least reported" and "the narrowed claim is rejected" cannot both stand (finding 4).
- **The largest part of the claim is Base,** which no rule on packages reaches and which can never meet rule (c) (finding 5).

**What can be had.** A guarantee that is a theorem for code as it runs erased, at the box; for code compiled per type, the same guarantee where a further rule holds (no method below a method at a set outside the contract), and the program's check elsewhere. That is Rust's `dyn` path and Swift's unspecialized path. It follows from the design's own Lemma O. §3 states it.

**What the record gets right, and should keep:**
- The diagnosis. Pattern 1 and pattern 4 are in TraitTables today (§6.5, programs M, B, C).
- The primitives. The box is a real archetype. Ownership is the orphan rule. One instance per member is coherence for memberships. An operation declares its result.
- Concrete cell types compose. Seven of seven programs that hand TraitTables a column type it never saw, with a concrete cell type, pass the build's check (§6.5, D to K). One of them, J, can only throw (finding 3).
- Not narrowing in silence. The user's objection ("a caller cannot see which kind an API is") is correct and should shape the tool, whichever way (c) is decided.

| | Finding | Severity |
|---|---|---|
| 1 | Code bound by a trait does not avoid the five patterns; only the instance at the box does | Critical |
| 2 | Rule (a) names a check that does not exist: the closed check is vacuous at a definition | Critical |
| 3 | "0 errors" does not mean the program runs | Critical |
| 4 | Rule (c) is decided two ways, misses most generic code, and refuses the design's own idiom | Critical |
| 5 | Base is the larger part of the claim, and no rule on packages reaches it | Major |
| 6 | A loop over a value known only as `Iterable{T}` is refused: the contract's state is `Any` | Major |
| 7 | Rule (b) admits what breaks callers, and "declared" binds only operations | Major |
| 8 | The claim is stated against the closed build's rules, which are still found case by case | Major |
| 9 | Further ways composition breaks, beyond the five | Major |
| 10 | Q-3: the recommendation is right, and understates the check's role | Minor |
| 11 | Documents: three statements to correct | Minor |

Severity: **Critical** means the claim as recorded is false, or true only vacuously. **Major** means a rule is wrong, missing or unpriced, and can be fixed inside the proposal.

## 2. Findings

### 1. Code bound by a trait does not avoid the five patterns; only the instance at the box does (Critical)

**The record says** (open issue 273): "Code bound by a trait avoids all five: the method is checked once, at its definition, at the set type; each operation's result is the declared result; a member's methods are its contract's implementations; code at the set never sees the member's structure; dispatch at a set goes through the split."

**Verified.** Each package below passes `check_definitions` with no fault.
- **A free parameter is checked at one sample** (P2). `total2(c::Col2{T}) where {T}` adds cells. Its box signature is `Dynamic{Col2{Float64}}`: the stand-in. It is fully typed at `Vector{Float64}`. It is refused at `Vector{Any}` and at `Vector{Real}` (`+` at a value typed `Any`). The stand-ins are `(Float64, Int, Symbol, String)` (`TraitWorld/src/atbox.jl`, `_STAND_INS`; [traits §7.3](../reference/traits.md#73-bounded-methods)). Pattern 4.
- **A family's own implementation reads the member's parameter** (P6). `area6(f::Fam6) = Float64(f.x)`, `@implement Shp6 Fam6{T} where {T}`. A program with `Fam6{Int}` is fully typed. With `Fam6{Any}` or `Fam6{Real}` it is refused (`Float64(getfield(f, :x)::Any)`). The entry's result still infers `Float64`, within the declared result: a result's type does not show the call left to dispatch. Pattern 4, inside "a member's methods are its contract's implementations".
- **The member's owner adds a method of the trait package's exported function** (P3). `describe3(x::X3)` is no operation. The program defines `describe3(m::M3) = "m3"`, a stakeholder's method. `use3` at the box: fully typed, `Float64`. `use3` at `M3`: 0 refusals, and the result infers `Union{}`: it can only throw. With `describe3(n::N3) = Any[n.v]`: 5 refusals at `N3`. At the wrapper of `N3`: fully typed, `Float64`. So one member's three forms run two different methods. Patterns 1 and 2.
- **Two packages each put a method at their own trait on one function** (P5). A type that joins both gets the membership's warning. `use5` at the member and at its wrapper: 0 refusals, result `Union{}`. At the box: `Float64`. Pattern 5. [Traits §7.4](../reference/traits.md#74-the-two-kept-forms-the-box-and-the-wrapper) already says "the wrapper can meet an ambiguity that the box does not".
- **On a demonstrator** (§6.5): TraitTables is refused with a `Vector{Any}` column (18 refusals) and a `Vector{Real}` column (16). All nine methods at `Column` in `TableCore` leave the cell type free.

**Why (reasoned).** It is the design's own Lemma O ([the proofs](../design/proofs.md); [facts §1](../reference/facts.md#1-terms)).
- A fact at a signature that names the member's type has the member's owner as a stakeholder. The owner may change dispatch there. So no check in the trait's package can answer for the instance at a plain member, or at its wrapper.
- A fact at the box names `Dynamic{X}`. Its stakeholders are the trait's owner, the callee's owner and Julia. The member's owner is none of them.
- So the check at a definition certifies one instance: the one a box runs. The record claims it for all three forms.
- Rust has the property for monomorphized code only because a generic body can use a type solely through its bounds, and impls cannot be specialized ([§4](#4-other-languages-what-they-do-and-what-it-says)). Julia's dispatch at the member's type is specialization.

**Proposals.**
- **State the guarantee for the instance at the box.** For a trait that erases by default it then holds for every caller: the forwarder boxes a plain member ([traits §7.8](../reference/traits.md#78-erasing-by-default-the-forwarder)), so the instance checked is the instance run.
- **Rule (d): what varies by member is an operation.** In a fully typed package, a method at a member's own type, of a function that has a method at a set the member is in, is refused unless the function is an operation of that set, and then it is checked against the declared result. [Traits §7.10](../reference/traits.md#710-costs-and-choosing) already advises it ("a specialization belongs at a subtrait or in an operation"). [§5.11](../reference/traits.md#511-overrides-and-redeclaration) already refuses the same for a default. With (d), a plain member's instance differs from the box's only in types that the contract declares.
- **No stand-in.** A variable the signature leaves free is checked at an archetype that has no method beyond `Any`'s, or the method is not certified (finding 4).
- **Record the tension.** The guarantee is free where code is erased and costs a rule where it is compiled per type: G-6 against G-2 and G-7. It belongs in the open issues §2.

### 2. Rule (a) names a check that does not exist: the closed check is vacuous at a definition (Critical)

**The record says** (open issue 273 (a)): "Every method is checked at its declared signature at its definition." It does not say by which check, or in which setting.

**Verified** (P1, R1). `use1(x::X1) = hole(val1(x))`, where `hole` calls `+` at `Any`.
- At the box, at the set type `X1`, and at `Vector{X1}`, while the trait has no member: `closed: true`, 0 refusals.
- After one member joins: 1 refusal at each (`+(::Any, ::Int64)`).
- The cause is a rule of [compiler §7.6](../reference/compiler.md#76-a-closed-build): "An operation on a set with no member is a 'no method' fact", and "a call that raises hides the code below it". At a package's definition its trait has no member, or only its own.
- The same at a box of a trait instance no value has reached: `total2` at `Dynamic{Col2{Real}}` is `closed: true` (P2).

**Three checks exist. None is the one (a) needs.**
- **The bounded check** asks another question: a call with a value at the box that finds no method or only throws ([traits §7.3](../reference/traits.md#73-bounded-methods)). P1's package passes it and is not fully typed.
- **The closed check** is vacuous at an empty set (above). Its verdicts also change with what other packages add: a call at an abstract type that one method takes, a union within 64, an operation at a value typed `Any` are settled only when closed ([facts §3](../reference/facts.md#3-fact-signatures)). They are properties of a program.
- **The session's sense** (`isfullytyped(report; session = true)`) is the candidate. It reads an operation as its declared result and asks a fact signature of every other call. In P1 it says `false` before any member exists. Facts are what Lemma O makes stable under other packages' loads.

**Proposal.** Define (a) so:
- for each method of the package's surface, the instance at its box signature is fully typed in a session, each variable at an archetype;
- checked at the module's end, as the bounded check waits for it;
- the surface is: exported and `public` functions' methods, methods of other packages' functions, operations' implementations, constructors of exported types. Internal functions are covered through their callers, at the types the callers pass.
- **One extension is needed.** A call that passes a value known only by its set on to a method at the set is a run-time site in a session ([facts §3](../reference/facts.md#3-fact-signatures): "a trait instance as an argument's type, outside the operations"), and is resolved when closed. Under rule (d) of finding 1 only the function's owner and the sets' owners can change it, so it can count as settled for a package. Without (d), a certified package keeps such values in boxes.
- [Traits §14](../reference/traits.md#14-concreteness-and-fully-typed-mode) says code fully typed in a session is fully typed when closed. The theorem rests on that sentence. It needs a gate of its own.

### 3. "0 errors" does not mean the program runs (Critical)

**The record says:** "builds ahead with 0 errors".

**Verified.**
- The verifier downgrades a call that must throw to a warning: `extyp === Union{}` gives `warn = true # downgrade must-throw calls to be only a warning` (`julia-next/Compiler/src/verifytrim.jl`, `verify_codeinstance!`). `fully_typed` drops warnings (`TraitWorld/src/fullytyped.jl`, `warn && continue`).
- P3 at `M3` and P5 at the member: 0 refusals, result `Union{}`. By the build's own check both build. Both can only throw.
- E-561's `family_fail`: a family's member whose check fails. Check 0, build 0 errors ([the registry](../record/experiments.md)).
- TraitTables with a column of a program's own `Real` that has no `Float64` method (§6.5, J): 0 refusals. `Float64(::Cents)` raises `MethodError` in a session, and infers `Union{}`.
- [Compiler C-86](../reference/compiler.md#deviations): a value the build did not count raises `MethodError` where a session returns. The goals name it already.

**What follows (reasoned).**
- If (c) is met by bounds, the usual failure of composition becomes a call that no method takes: a `Vector{Any}` handed to `Column{T} where {T <: Cell}`. That is a must-throw call. The build reports 0 errors.
- So the claim can be made true by making every failure a `MethodError` at run time. Rust reports the same mistake at the caller's line, at compile time.

**Proposals.**
- **The conclusion** becomes: "builds with 0 errors, and no call at concrete types that finds no method or is ambiguous, on a path the program's `main` reaches". An explicit `throw` stays a warning.
- **`fully_typed` lists such a call as a refusal,** at the user's line, as the bounded check lists it for a box ([traits §7.3](../reference/traits.md#73-bounded-methods)).
- **A member's check runs in the build** for every member by use, and a failure fails the build.
- **In a fully typed scope an ambiguity at a membership is an error,** as under strict mode ([traits §6.3](../reference/traits.md#63-ambiguity)).

### 4. Rule (c) is decided two ways, misses most generic code, and refuses the design's own idiom (Critical)

**The record says** (the decision row): "(c) no exported method generic over a variable no set bounds, or at least reported. Narrowing the claim to the API bound by a trait or concrete is rejected."

**The contradiction (reasoned).** The row does not say whether a package with a reported method still counts as fully typed.
- If it does, a call of that method has no guarantee. That is the narrowed claim, which the same row rejects.
- If it does not, "reported" is "refused" with a softer message, and the cost below is the rule's.

**The wording misses the common forms (verified by count, §6.7).** "Generic over a type variable" reads as a `where` variable. Julia's generic code is mostly an untyped argument, or one at an abstract type that is no set: `f(x)`, `f(v::AbstractVector)`, `f(df::AbstractDataFrame)`.

| Surface methods (exported, `public`, or another module's function) | n | with a free `where` variable | with an untyped argument or one at an abstract type that is no trait, or a free variable |
|---|---|---|---|
| the forks' DataFrames | 805 | at most 22 | 525 (65 %) |
| the forks' CSV | 147 | at most 14 | 65 (44 %) |
| the forks' Tables | 122 | at most 28 | 64 (52 %) |
| the ODE port (`lib/`) | 155 | at most 56 | 120 (77 %) |
| TraitMakie | 125 | at most 1 | 68 (54 %) |
| TraitTables | 29 | 0 | 8 (28 %) |

- The count is a lower bound: an abstract type of another package is not recognized, and a trait written without its parameters (`c::Column`) is not counted as free.

**It refuses the design's own idiom (verified by reading).**
- TraitTables: all nine methods at `Column` in `TableCore` leave the cell type free: eight written bare (`c::Column`), one with `where {E}`.
- The reference's examples: `retain!(f::Callable{Tuple{T}, Bool}, xs::…{T}) where {T}`, `byrow(f::Callable{Tuple{T}}, c::Column{T}) where {T}` ([traits §9](../reference/traits.md#9-functions-callable)), `solve(f::RHS{T, P}, u0::Vector{T}, p::P) where {T, P}` ([§7.8](../reference/traits.md#78-erasing-by-default-the-forwarder)).
- A trait parameter is an associated type. In Rust it needs its own bound before code computes with it.

**Where the strict form is prohibitive (reasoned, with the counts above).**
- **Numeric code.** A solver generic over its number type needs a numeric trait whose results are `Self`, and promotion across members. The open issues list this under "to revisit" (item 8: "Definition checking of code that computes with an element type needs a numeric trait for it."). It is not designed.
- **Higher-order functions.** The result type of `map(f, xs)` depends on `f`. A `Callable{Tuple{T}}` with its result left open is compiled per function ([traits §9](../reference/traits.md#9-functions-callable)). No bound closes it.
- **Parametric containers.** `struct Table{T}`, `push!(v::Vector{T}, x::T)`. These are harmless: the code moves values of `T` and calls nothing on them. Strict (c) refuses them all the same.
- **Base.** It can never meet (c) (finding 5).

**Proposal: three classes per method, in place of (c).**
- **Certified.** Every argument is concrete, or at a set whose parameters are closed or bounded by sets. Checked by (a).
- **Parametric.** A variable no set bounds is allowed where the instance at an opaque archetype makes no call on a value of that type, but through the functions with a method at `Any` whose result is declared (`show`, `==`, `hash`, `isequal`). Checked by (a) at the archetype. Rust, Swift and Haskell all allow the unbounded variable for this reason.
- **Uncertified.** Reported, counted per package, and visible to a caller: `operations` and the report of `fully_typed` name it. The package's rule gives no promise for it. The program's own check answers at the caller's signature, by inferring the instance, as it does today.
- **The question this puts to the user.** Strict (c) gives the claim as worded, at the cost above. The classes give: "a program whose check passes builds; the check stops at a certified method and follows an uncertified one". That is the narrowed claim with a tool that tells the caller which kind an API is. The record should say which is meant.

### 5. Base is the larger part of the claim, and no rule on packages reaches it (Major)

**The record says** (open issue 273): "The part of Base that fully typed code reaches is itself fully typed." It is listed as one of four needs beside the packages.

**Verified.**
- E-566: of the whole program's 150 and 202 run-time sites, 103 and 107 are in Base, 89 of them in `show.jl`.
- P9, on the head: `catch e; println(Core.stdout, e)` 4 refusals. `sprint(showerror, ArgumentError("n = $x"))` 5 refusals: `ArgumentError`'s `msg` is an `AbstractString`. `fetch(Threads.@spawn x + 1) + 1`: 1 refusal, `Task`'s result is `Any`.
- E-368's 71.4 % is the session's report on `unified` f6ad3008b4, of 2026-11-12. Its row says it "misses holes a build finds". The size of Base's part on the head, by the build's check, is not measured.
- W-191 patched Base for one program: `show` at `Symbol`, the terminfo lookup, with `@sync` open (open issues 271, 272).

**Reasoned.**
- Base's surface is generic over unbounded types by design: `map`, `sort`, `sum`, `Dict{K, V}`. It cannot meet (c). So "Base is fully typed" can only mean: at every concrete signature a program reaches. That is a statement over all programs. A census samples it; no check proves it.
- A program instantiates Base at its own types. So each new program can meet a new hole. The claim is conditional on Base for good.
- The check and the build read two Bases (open issue 181). The condition must name one.

**Proposals.**
- **State the claim as conditional:** "… builds, where Base has no hole at the signatures the program reaches."
- **The tool** open issue 273 names: E-368's census run again with the build's check, at the signatures the ports' sessions reach, not at twelve broad types.
- **A gate in Base's own tests** for each signature fixed. Without it the holes return with the next Julia.
- **The error path first:** `showerror` and `show` at Base's own exception types. Every program has one.

### 6. A loop over a value known only as `Iterable{T}` is refused: the contract's state is `Any` (Major)

**The record says** (open issue 273): "`IO`'s operations return `Any`, which spreads imprecision." It names `IO` only. Open issue 156 lists the iteration state as a matter of speed.

**Verified** (P4). `tot4(xs::Iterable{Float64}) = (s = 0.0; for x in xs; s += x; end; s)`.
- At `Vector{Float64}`: fully typed.
- At an element of a `Vector{Iterable{Float64}}` that holds a `Vector{Float64}`: refused. `_iterate_abstractarray(xs::Vector{Float64}, getfield(…::Tuple{Float64, Any}, 2)::Any)`.
- The declared result is `Union{Nothing, Tuple{T, Any}}` (`TraitWorld/src/BaseTraits.jl`). The state comes back as `Any`, and Base's `iterate` for an array takes it untyped.
- At a box that holds only a member whose `iterate` types its state: fully typed. So the verdict depends on which members a program has. That is a property of the program.

**Reasoned.** The state's type differs by member and is no parameter of the trait. Rust excludes exactly this from a `dyn` method: a dispatchable function must "[b]e a method that does not use `Self` except in the type of the receiver" ([§7](#7-sources)). Rust's iterator keeps its state in the object.

**Proposals.**
- A contract of a certified trait declares concrete or set-typed further arguments and results. The audit lists each operation that does not: `Iterable`'s two, `Solvable`'s and `LinearOp`'s `AbstractVector{T}`, `IO`'s nine.
- For iteration, one of: a type a member declares and the contract erases, which each branch of the split narrows the state to; or an erased iterator object with one operation, `next!(it)::Union{Nothing, T}`. The first needs a rule. The second is Rust's shape.
- A change to `IO`'s declared results touches Base. It is flagged before it is built.

### 7. Rule (b) admits what breaks callers, and "declared" binds only operations (Major)

**The record says** (open issue 273 (b)): "A result that crosses a package's boundary is concrete or declared: no wide union, abstract type or `Any`."

**Verified.**
- `Vector{Any}` is a concrete type. P3's `describe3(n::N3) = Any[n.v]` meets (b) and gives 5 refusals in the trait package's code. E-566's pattern (c) is the same: specs and metadata in containers of `Any`.
- [Traits §14](../reference/traits.md#14-concreteness-and-fully-typed-mode) defines concrete through parameters. A struct with a field typed `Any` is concrete by it.
- "Declared" has a meaning only for an operation. A function outside a contract has no result that binds another owner's method of it ([compiler §6.8](../reference/compiler.md#68-a-declared-result-on-method): "the record does not claim to cover every member"). P3's `describe3(m::M3) = "m3"` is concrete, and breaks the caller.

**Reasoned.** In Julia a value crosses a package's boundary in more ways than a result: a field read, a global, an exception caught (P9), a task's result (P9), a closure's capture, an element of a container.

**Proposals.**
- "Concrete" for (b) means deeply concrete: every parameter and every field, at any depth, is concrete or typed by a set.
- "Declared" means an operation's declared result. Rule (d) of finding 1 makes it the only way a result varies by member.
- The audit counts results by these two senses.

### 8. The claim is stated against the closed build's rules, which are still found case by case (Major)

**Verified.**
- 27 rows of Julia's changes (248 to 274) name W-191: the compiler changed that often to bring one program toward 0 errors. E-566's logs hold build rounds labelled up to r22; round r19 built `csvdf` with 0 errors, round r22 had 2 errors again.
- [Compiler §7.6](../reference/compiler.md#76-a-closed-build) holds bounds a composed program can cross where no package's own test does: 16 rounds, four depths of named instances, 64 for a product and for a join, 1024 members, and C-86's three levels and 4,096 elements of a constant.
- The product bound was not reached by three probes (R2, R4, R5): at 81 pairs of members the check reported no refusal. The reference says "past either, the call stays dynamic, and the build's verifier refuses it". No program on record meets it on the head.

**Reasoned.**
- A property of a package that promises a build must be stated against rules that hold still. The session's sense (finding 2) rests on facts, which are specified and proved. The closed rules are an implementation that moves.
- Any bound that ends in a refusal makes the claim false for some program, since members and union members add up across packages. So the fallback table is needed for the claim's "every". No case asks for it today.

**Proposals.**
- State the package's property in the session's sense. State the closed build's part as one lemma, "fully typed in a session implies no refusal when closed", with a gate per bound.
- The fallback past a bound: the call stays dynamic, its targets are entry points, the verifier takes it as resolved. `verify_main` lists such targets already ([traits §16](../reference/traits.md#16-compiling-ahead-closed-programs)). Build it when a case appears, or for the theorem.

### 9. Further ways composition breaks, beyond the five (Major)

| The way | Evidence | Covered by (a) to (c)? |
|---|---|---|
| The member's owner specializes a function outside the contract | P3, verified | no: rule (d) |
| A stakeholder's method arrives with a later load: a package extension of a dependency ([facts §2.2](../reference/facts.md#22-g2-stable-caches); [traits §12.3](../reference/traits.md#123-strict-mode): "followed, as its parent's change, with a warning") | reasoned | no: a fully typed scope refuses an extension's method that names no trigger's type |
| A caught exception is typed `Any` | P9, verified | by (a), inside the package; the fix needs Base |
| A task's result is `Any`; `@sync`'s channel | P9, verified; open issue 271 | the fix is Base's |
| Functions with a method at `Any` (`show`, `string`, `==`, `hash`): every type's owner specializes them, and no result is declared | reasoned; R3 shows `string(x)` in a trait method reaching the member's `show` | no: declared results at `Any` for the few functions |
| Generated functions: the generator sees the box at the check and the member's fields in the build | reasoned; 14 uses in the ports' sources | no: not certified at a set or a free variable |
| A global that several packages fill, or that an `__init__` assigns on some paths | open issue 272, "still open"; 243 | partly: a place's values are a program's |
| A type decided by reflection at run time (`hasmethod`, `which`) | E-566 pattern (d), verified there | by (a) |
| The build's bounds | finding 8 | no |
| The contract's own `Any` (`Iterable`, `IO`) | finding 6 | no |

- Not a problem (reasoned): `invokelatest` is the call when closed; a closure passed at a `Callable{A, S}` is a member by use; a captured variable that is boxed is the program's own fault and its own check finds it.

### 10. Q-3: the recommendation is right, and understates the check's role (Minor)

**The recommendation:** keep fully typed mode as the check at a signature, beside the package's rule: options (a) and (c).

**Assessment.**
- **Agree: keep it.** Option (d), "none: the mode becomes the new rule", is not coherent. A build is from a signature. `main` is a signature. The claim's conclusion is the check at `main`.
- **It is not beside the package's rule. It is the rule's mechanism.** Rule (a) is the check at each surface method's box signature (finding 2). The check at a signature is also the only answer for Base, for code compiled per type, for an uncertified method (finding 4) and for the program.
- **Two defects to fix before it carries the rule:**
  - at a signature with a set that has no member, the closed verdict is vacuous (P1, R1). `@enforce_fully_typed @trait_module` then promises what it has not checked;
  - a call that can only throw is no refusal (finding 3).
- **The spelling.** `@enforce_fully_typed` today raises at a run. As the package's rule it would refuse at a definition, in the session's sense. Those are two behaviours. One name for both will mislead. No port uses the mode yet (`grep` over the ports' sources: 0 uses), so a new name costs nothing now.
- **Option (b)** is no use of its own. Agreed.

### 11. Documents: three statements to correct (Minor)

- **Open issue 273,** "code bound by a trait avoids all five": false as built (finding 1). Say: the instance at the box avoids them.
- **The goals, G-6,** cite 71 % of Base's signatures. The number is the session's report on an earlier head (finding 5). Mark it so, or measure again.
- **The goals §1 and [the comparison](../design/other-languages.md) §4** say Mojo checks generic bodies before instantiation. The research note's source for it is the compiler walkthrough. As fetched today, through a tool that returns passages, that page names a pass that "check[s] parameter usage validity" and an elaboration that is "analogous to template instantiation in C++, but more powerful", with "Constraint Checking: Verify static assertions" at elaboration. A passage that says a body is checked against its bounds was not found. Read the page again, and cite what it says.

## 3. The six questions

**1. Is the claim achievable, and under which definition?**
- As recorded: no. (a) to (c) as worded admit counterexamples (P3, P6), and (a) has no check (finding 2).
- Achievable as a theorem under this definition:
  - **A certified method** is one whose instance at its box signature is fully typed in a session, each variable at an archetype (finding 2), in a package that keeps rule (d) and deep (b).
  - **The theorem** (reasoned, not proved: a proof belongs in [the proofs](../design/proofs.md)). In a program with no pirate, a certified method's instance at the box has no call left to dispatch, unless a package it depends on changed one of its facts. By Lemma O no other package can.
  - **Its conditions:** Base has no hole at the signatures reached (finding 5); each operation's implementation at each member by use is certified at the contract's declared argument types, which must be concrete or sets (finding 6); no bound is crossed (finding 8); the lemma from the session's sense to the closed build holds.
  - **Code compiled per type** (a plain member at a trait that does not erase, a wrapper) is covered where rule (d) holds and every declared result is concrete, `Self` or a bounded associated type. Elsewhere the program's check covers it.
- **"A function of the right signature compiles as `main`"** is the easy case: a concrete signature, the program adds no member. It holds where the method is certified and Base has no hole below it.
- **The five patterns are not complete:** finding 9.

**2. Are (a), (b), (c) sufficient? Necessary? A weaker rule?**
- Not sufficient: findings 1, 3, 6, 7.
- (a) is necessary: TraitTables' own `show` for its `Table` is refused, and no program of E-565 calls it (§6.5, M).
- (b) is necessary in its deep form.
- (c) in its strict form is not necessary for parametric code, and is prohibitive for numeric and higher-order code (finding 4).
- The principled weakening is the one the task names: a generic method checked at its definition against its bounds. It is a proof, not a sample, on two conditions: an archetype for each variable, and rule (d).

**3. Other languages:** §4.

**4. Beyond the packages: prerequisite or nice to have, and the cost.**

| Part | Standing | Cost |
|---|---|---|
| Base fully typed where reached | Prerequisite, and never finished | The largest. A census by the build's check; a patch and a gate per hole; the error path first. E-566: 103 of 150 and 107 of 202 of a port's sites |
| Contracts with useful results | Prerequisite for erased code over `Iterable` and `IO` | A design item for per-member types in a contract (finding 6); a change to Base for `IO`, flagged first |
| A fallback table past the bounds | Needed for the claim's "every"; no case on the head | Small: the dynamic call kept, its targets as entry points |
| Session and build rules agree | Prerequisite; the moving part | A lemma with gates (finding 8) |

**5. Q-3:** finding 10. Keep the check; make it the rule's mechanism; fix the two defects; choose a second name.

**6. The smallest experiment:** §5.

## 4. Other languages: what they do, and what it says

**Rust.**
- Generic code is monomorphized: the "compiler stamps out a different copy of the code of a generic function for each concrete type needed" (rustc dev guide).
- That cannot fail for want of a method because of coherence: "A trait implementation is considered incoherent if either the orphan rules check fails or there are overlapping implementation instances." The orphan rule "prevents conflicting trait implementations across different crates and is key to ensuring coherence" (the Reference). Specialization is unstable ([the comparison](../design/other-languages.md) §5).
- Even so the Reference documents failures at instantiation: a const block may read generic parameters, and "[i]f the const block expression is executed at runtime, then the constant is guaranteed to be evaluated" (its example asserts `size_of::<T>() > 0`); `type_length_limit` "sets the maximum number of type substitutions allowed when constructing a concrete type during monomorphization".
- `dyn` restricts the contract: a dispatchable function must "[n]ot have any type parameters" and must "[b]e a method that does not use `Self` except in the type of the receiver"; the trait "must not have any associated types with generics".
- **What it says:** (a) is Rust's definition check. (c) is not Rust's rule: an unbounded `T` is allowed, and is parametric. What (a) to (c) lack is coherence for functions: rule (d). Rust's erased path pays with restrictions on the contract: finding 6.

**Swift.**
- "The Swift compiler emits one block of concrete code that can perform MySwiftFunc<T> for any T. The generated code takes a table of function pointers and a box containing T as additional parameters." Specialization happens "[i]f the generic function's definition is visible to the optimizer and the concrete type is known", and "[t]he optimizer can only perform specialization if the definition of the generic declaration is visible in the current Module" (`docs/OptimizationTips.rst`).
- So composition never depends on a specialization. The unspecialized code is always there.
- Embedded Swift, the mode with no runtime metadata, is the closest relative of a trimmed build. Its vision document: "Specialization is required on all uses of generics and protocols at compile-time"; "library code providing generic types and functions will be required to provide function bodies as serialized SIL"; "This compilation mode will not support separate compilation of generics"; "Existential types (e.g., `any P`) are available, but generic methods cannot be called on them"; "Reflection and Mirrors APIs will not be available"; "Any code of Embedded Swift should always compile in regular Swift and behave the same."
- **What it says:** the box's instance is Swift's unspecialized code, and the place where the guarantee is free. A mode that must specialize everything is a subset of the language, enforced by the compiler. "Fully typed package" is such a subset. Swift states its subset as a list of excluded features, not as "try the build".

**Haskell.**
- "A type may not be declared as an instance of a particular class more than once in the program" (Haskell 2010 §4.3.2).
- A specialized copy is an extra: "you can create extra versions (NB: at the cost of larger code), specialised to specific arguments"; "if a function `f` is given an INLINABLE pragma at its definition site, then it can subsequently be specialised by importing modules" (GHC's guide).
- **What it says:** as Swift. A module that type-checks links. Specialization is an optimization.

**Mojo.**
- "Conformance is explicit." "Traits don't use duck typing." "If a struct claims to conform to `DeflectionSensing` but doesn't implement `fetch_reading()`, it won't compile" (the manual).
- Code is elaborated per program: "Elaboration is analogous to template instantiation in C++, but more powerful", with "Parameter Substitution", "Compile-Time Evaluation" and "Constraint Checking: Verify static assertions" (the compiler walkthrough). So some checks run at instantiation.
- Mojo has no erased form ([the research note](../record/other-languages-research-2026-10-16.md): "Existentials / dynamic traits" not started).
- **What it says:** Mojo is whole-program. It supports the aim "a bound handles generics". It is no precedent for a guarantee per package (finding 11).

**Julia.** The manual on `--trim`: it works "if code is well-typed and does not use reflection"; "[t]he Base global variables `stdin`, `stdout`, and `stderr` are non-constant and so their types are not known." Upstream states a property of a program, and no property of a package.

**In sum.** Every language with the property has three things: generic bodies checked against bounds by a parametric checker; coherence, with no specialization or a bounded one; and either code that runs unspecialized or a monomorphization that parametricity makes total. The design has the first at the box, the second for memberships and not for functions, and the third at the box.

## 5. The smallest experiment

**A first version was run** (§6.5). TraitTables' table program builds with 0 errors (E-565). Twelve programs, each with only concrete calls of its own, hand it column types it never saw. Eight pass the build's check. Four are refused: a `Vector{Any}` column, a `Vector{Real}` column, and two that call the package's own `show(io, MIME"text/plain", t)`.

**The experiment to register** (minutes; the check in a session, then one build per class of verdict):
- **The programs:** for each exported function of a package whose program builds today (TraitTables first, then TraitCSV, the plot's core, ODECore), one call at its own types, and one per member kind: a concrete cell type of the program; `Vector{Any}`; an abstract element type; a member whose owner adds a method of an exported function that is no operation (P3's shape, on `summarize`); a type in two traits that each have a method of one function (P5's shape); a family at a parameter that is an abstract type.
- **The count beside it:** per package, how many surface methods have a box signature with no free variable, and how many of those are fully typed in a session there. That is what (a) and (c) cost.
- **Baseline:** the plain twin's program, and the same calls on vanilla, as E-565 has them.

**Results that would change the design:**
- A refusal at a member with a concrete, deeply concrete type, in a method that is certified: the rule set is incomplete in a way this review did not find.
- A member's owner's method (P3's shape) that turns a certified method's instance into a refusal or a throw in a port: rule (d) is needed in practice, not only in a probe.
- Fewer than half of the ODE port's surface methods certifiable without a numeric trait: strict (c) is not viable, and the classes of finding 4 are the claim.
- Most refusals in Base, as in E-566: the order of work is Base's census, before any rule on packages.
- Every refusal explained by a free parameter at an abstract value, or by a method no program called: (a) and a bound on the cell type suffice for tables, and the next test is the ODE port.

## 6. Probes: cases and outputs

All verdicts are `fully_typed(f, argtypes)`: `closed` is `isfullytyped(r)`, `session` is `isfullytyped(r; session = true)`, `result` is the session walk's inferred result. Each package is a module under `Main` with `@trait_module`. `check_definitions` returned no fault for P1, P2, P3 and R3.

### 6.1 P1, R1: the closed check where the set has no member

```julia
# P1; R1 has the same shapes under the names XR, valr, user
@trait X1 begin; val1(x::X1)::Float64; end
hole(v) = Base.inferencebarrier(v) + 1          # a call at Any
use1(x::X1) = hole(val1(x))
userv(v::Vector{XR}) = hole(valr(v[1]))         # R1 only
```

| Entry | No member | One member |
|---|---|---|
| `use1` at `Dynamic{X1}` | closed: true, session: false, 0 refusals | closed: false, 1 refusal: `+(compilerbarrier(:type, v::Any)::Any, 1::Int64)` |
| `user` at the set type `XR` | closed: true, 0 | closed: false, 1 |
| `userv` at `Vector{XR}` | closed: true, 0 | closed: false, 1 |
| `use1` at the member `M1` | | closed: false, 1 |

### 6.2 P2, P6: a parameter the package never saw

```julia
@trait Col2{T} begin; T = eltype(Self); clen2(c::Col2)::Int; cget2(c::Col2{T}, i::Int)::T; end
@implement Col2{T} Vector{T} where {T}          # clen2 = length, cget2 = getindex
total2(c::Col2{T}) where {T} = (s = cget2(c, 1); for i in 2:clen2(c); s = s + cget2(c, i); end; s)
```

- `box_signature`: `Tuple{typeof(total2), Dynamic{Col2{Float64}}}`.
- At `Vector{Float64}`: closed: true, session: true, result `Float64`.
- At `Vector{Any}`: closed: false, 1 refusal, `+(φ::Any, memoryrefget(…)::Any)`.
- At `Vector{Real}`: closed: false, 1 refusal.
- At `Dynamic{Col2{Float64}}`: closed: true, session: true. At `Dynamic{Col2{Real}}`: closed: true, session: false (no value reaches that instance: vacuous).

```julia
@trait Shp6 begin; area6(s::Shp6)::Float64; end
struct Fam6{T}; x::T; end;  area6(f::Fam6) = Float64(f.x);  @implement Shp6 Fam6{T} where {T}
total6(v::Vector{Shp6}) = area6(v[1])
main6(args) = total6(Shp6[Fam6{…}(length(args))])
```

- `Fam6{Int}`: closed: true. `Fam6{Any}`: closed: false, 1 refusal, `Float64(getfield(f, :x)::Any)`. `Fam6{Real}`: closed: false, 1 refusal.

### 6.3 P3, P5: a method at the member's type, and an ambiguity

```julia
# package: @trait X3 with val3(x::X3)::Float64
describe3(x::X3) = val3(x);  use3(x::X3) = describe3(x) + 1.0;  use3b(x::X3) = sum(describe3(x))
# program: M3 and N3 join X3
P3.describe3(m::M3) = "m3";  P3.describe3(n::N3) = Any[n.v]
```

| Entry | Verdict |
|---|---|
| `use3` at `Dynamic{X3}` | closed: true, session: true, result `Float64` |
| `use3` at `M3` | closed: true, session: true, 0 refusals, result `Union{}` |
| `use3b` at `Dynamic{X3}` | closed: true, result `Float64` |
| `use3b` at `N3` | closed: false, 5 refusals, `add_sum(::Any, ::Any)` |
| `use3b` at `Compiled{N3}` | closed: true, session: true, result `Float64` |

```julia
# package A: @trait X5, g5(x::X5) = v5(x), use5(x::X5) = g5(x) + 1.0
# package B: @trait Y5, A.g5(y::Y5) = w5(y) * 2
# program: M5 joins X5 and Y5
```

- At the second membership: `WARNING: method g5 at g5(P5B.Y5) is ambiguous for P5Prog.M5, a member of P5B.Y5, with the method at g5(P5A.X5); a method at g5(All{P5A.X5, P5B.Y5}) would resolve it`.
- `use5` at `Dynamic{X5}`: closed: true, result `Float64`. At `M5`: closed: true, 0 refusals, result `Union{}`. At `Compiled{M5}`: the same, `Union{}`.

### 6.4 P4, P9: the contract's `Any`, and Base

```julia
tot4(xs::Iterable{Float64}) = (s = 0.0; for x in xs; s += x; end; s)
struct Countdown4; n::Int; end      # iterate with a state typed Tuple{Int, Symbol}; @implement Iterable{Float64} Countdown4
```

| Program | Verdict |
|---|---|
| `tot4([1.0, 2.0])` | closed: true |
| `v = Iterable{Float64}[[1.0, 2.0]]; tot4(v[1])` | closed: false, 1 refusal: `_iterate_abstractarray(xs::Vector{Float64}, getfield(φ::Tuple{Float64, Any}, 2)::Any)` |
| the same with `Countdown4(3)` beside it | closed: false, the same refusal |
| `tot4(Dynamic{Iterable{Float64}}(Countdown4(n)))` | closed: true, session: false |

| Function at `(Int,)` | Verdict |
|---|---|
| `try …; catch e; println(Core.stdout, e); 0; end` | closed: false, 4 refusals (`sizeof(x::Any)`, `show(::IOContext{Core.CoreSTDOUT}, ::Any)`, …) |
| `fetch(Threads.@spawn x + 1) + 1` | closed: false, 1 refusal: `+(getfield(…::Task, :result)::Any, 1)` |
| `sprint(showerror, ArgumentError("n = $x"))` | closed: false, 5 refusals (`Core.invoke_in_world` below `ansi_write`; `iterate(s::AbstractString)`; `print(io::IOBuffer, ::Any)`) |

### 6.5 TraitTables with columns it never saw

`base()` is a table with a `Vector{Float64}` and a `Vector{String}` column. Each `main` adds one column with `addcolumn!` and returns `length(summary_text(t))`, but L and M.

| | Program | Verdict |
|---|---|---|
| A | the package's own column types | closed: true |
| B | + `Any[1, 2.0]` | closed: false, 18 refusals (`hash(::Any, ::UInt64)`, `isequal(::Any, ::Any)`, …) |
| C | + `Real[1, 2.0]` | closed: false, 16 refusals (`Float64(::Real)`, `+(::Any, ::Any)`, …) |
| D | + `Union{Missing, Float64}[…]` | closed: true |
| E | + `BigFloat[…]` | closed: true |
| F | + `Complex{Float64}[…]` | closed: true |
| H | + the program's own column type, joined by a block | closed: true |
| I | + a vector of the program's own struct | closed: true |
| J | + a vector of the program's own `Real`, with no `Float64` method | closed: true |
| K | + a vector of vectors | closed: true |
| L | + a vector of tuples; `sprint(show, MIME"text/plain"(), t)` | closed: false, 2 refusals: `string(φ::Any)`, `String(string(φ::Any))` |
| M | no new type; `sprint(show, MIME"text/plain"(), sortby(t, "x"))` | closed: false, the same 2 refusals |

- M's refusals are in `cellstring(c::Column, i) = String(string(cell(c, i)))`, called by the package's `show` at `t.cols[k]`, a `Column` with its parameter open. `describe` hands each column over as `compiled_for(c)`; `show` does not. E-565's table program calls `summary_text`, `floats` and `colnames` only.

### 6.6 R2, R4, R5, R3: the product bound; `string` in a trait method

- `comb(a::Sh, b::Sh)` beside a method `comb(a::Uk, b::Uk)` for each member, called at two elements of a `Vector{Sh}`: closed: true at 8 members (64 pairs) and at 9 (81 pairs), also where the result is used (`+ 1.0`). The bound's refusal was not reached.
- `label(x::XS) = string("v=", vals(x), " ", sizeof(string(x)))`, with a member whose `show` prints a field typed `Any`: 1 refusal at the box and at the member. The refused statement prints a tuple `(String, Any, String)`, the shape of the member's `show`. The trait method reaches it through Base's `string` at `Any`. The fault is the member's own.

### 6.7 The static count

- Each `.jl` file under a package's `src` is parsed (`Meta.parseall`). A method definition at the top level is read for its function name, its arguments' annotations and its `where` variables.
- **Surface:** the function's name is exported or `public` in that package, or the definition names another module's function (`Base.show`).
- **Counted as free:** an argument with no annotation or `::Any`; an argument at one of about forty abstract names of Base, or at an `abstract type` the sources declare; an argument typed by a `where` variable whose bound is no trait; a `where` variable with no trait bound that appears inside an argument's type.
- **Traits** are the names `@trait` declares in any of the directories, and BaseTraits'.
- Not seen: a trait written bare (`c::Column`), another package's abstract type, a method made by a macro. So each count of free arguments is a lower bound.
- A name is a trait where any directory declares it one: TraitTables' struct `Table` counts as TraitReport's trait `Table`. So the script's count of arguments at a trait is not used here.
- 53 traits and 7 abstract types in the directories counted. TraitWorld's own surface: 57 of 77.

## 7. Sources

Fetched 2026-12-09. The quotations in §4 are from these pages.
- Rust: [the Reference, implementations (coherence, orphan rules)](https://doc.rust-lang.org/reference/items/implementations.html); [traits, dyn compatibility](https://doc.rust-lang.org/reference/items/traits.html); [block expressions, const blocks](https://doc.rust-lang.org/reference/expressions/block-expr.html); [limits](https://doc.rust-lang.org/reference/attributes/limits.html); [the rustc dev guide, monomorphization](https://rustc-dev-guide.rust-lang.org/backend/monomorph.html).
- Swift: [`docs/OptimizationTips.rst`, Generics](https://github.com/swiftlang/swift/blob/main/docs/OptimizationTips.rst); [the vision for Embedded Swift](https://github.com/swiftlang/swift-evolution/blob/main/visions/embedded-swift.md).
- Haskell: [the Haskell 2010 report, §4.3.2](https://www.haskell.org/onlinereport/haskell2010/haskellch4.html); [GHC's guide, pragmas](https://ghc.gitlab.haskell.org/ghc/doc/users_guide/exts/pragmas.html).
- Mojo: [the manual, traits](https://mojolang.org/docs/manual/traits); [the compiler walkthrough](https://github.com/modular/modular/blob/main/Mojo/docs/compiler/MojoCompilerWalkthrough.md).
- Julia: [the manual's page on system images and `--trim`](https://docs.julialang.org/en/v1/devdocs/sysimg/).
- The pages were read through a fetch tool that returns the passages asked for. A quotation taken into another document should be checked against its page.

## Addendum (2026-12-09, the main session): where each finding went

The question the review calls Q-3 is Q-4: the ID Q-3 was taken by an earlier, answered question. The user answered it and discussed the findings. The answer and the rules that came of it are [the proposed design](../plans/2026-12-09-fully-typed-packages.md), a proposal, not built.

1. **The box, not the member:** open issue 273 now says the instance at the box avoids the five patterns, and names what breaks at a member. The design's rules 7 (each variable bounded or parametric), 13 (a call at a set's value only to an operation, a declared or an owner-only function; the review's rule (d)) and 17 (an ambiguity reported at load).
2. **The vacuous check:** rule 16.
3. **"0 errors" is not "runs":** rule 15, a "no method" a failure.
4. **Rule (c):** replaced by rules 5 to 7, declared signatures on the public surface, a variable open where no function is called on it (the user). Refused under `@enforce_fully_typed`, reported under `@warn_not_fully_typed` (rules 1, 2). The port's cost is §3 of the design, and rule 20, `TraitPkg` beside `OldPkg`, is the path.
5. **Base:** rules 21 to 23: declarations on Base's own functions, traits only where several functions must agree, fixes in Base's untyped code.
6. **`Iterable`'s state:** rule 23, a trait whose parameters relate the protocol's calls.
7. **Rule (b):** rules 6 and 8, parameters bound at every depth, exported types' fields included.
8. **The closed build's rules still moving:** rule 25.
9. **Further patterns:** rules 9 (every method checked at its signature), 14 and 19 (generic code over a parametric variable, the check where behaviour is added); the others are with Base (rule 21).
10. **Q-3 (now Q-4):** answered as the review recommends, the check at a signature kept (rule 4); its two defects are rules 15 and 16.
11. **Documents:** open issue 273's sentence corrected (finding 1). The 71 % of Base and the claim about Mojo are not yet corrected: they wait for the design to be taken up (its §6).
