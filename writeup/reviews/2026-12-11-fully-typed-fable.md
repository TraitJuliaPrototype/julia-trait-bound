# Review (Fable): fully typed packages, FT-0 to FT-6d (2026-12-11)

**Progress:** complete: §1 to §7 are written.

**Asked by the main session (2026-12-11):** an independent, hostile-but-fair review of all the work on fully typed packages (W-192), stages FT-0 to FT-6d, on julia `next` 8bc956f80f and TraitWorld `unified` 3d2513c.

**Status.** Findings for the main session. Nothing here is in force. No reference, decision row or issue was edited.

## 1. How it was done

By one Fable agent, in the main checkout. No further agent.
- **Read:** `CLAUDE.md`; [the design](../plans/2026-12-09-fully-typed-packages.md) (25 rules) and [its implementation plan](../plans/2026-12-09-fully-typed-packages-implementation.md) §3; [traits](../reference/traits.md) §6.5, §6.8, §10.4, §14 to §14.4 and rows T-170 to T-187; [compiler](../reference/compiler.md) §2.7, §7.5, §7.6 and rows C-175 to C-190; [the open issues](../open-issues.md) GT-37 to GT-39, 273 to 277; the decision rows of 2026-12-09 to 2026-12-11; `state.md`; the session note of FT-6d; `experiments/implementation/ft6d/README.md`; gates n82, n83, n84, n86, n97.
- **Read the code:** TraitWorld 3d2513c: `src/standin.jl` (the stand-ins, `_walk_tests`), `src/package.jl` (`_boundary!`, `_boundary_abstract!`, `_check_methods`, `_walk_and_narrow!`, `_package_check_at_end`, `_package_check_edit`), `src/declared.jl` (`_declared_verdicts`, `_judge_at_check_signature`, `_act_on`, `_check_declared_method`), `src/implement.jl` (`_infer_new_method`), the diff of 3d2513c. julia 8bc956f80f: `Compiler/src/abstractinterpretation.jl` 296-330, 470-535, 1625-1670; `Compiler/src/ssair/inlining.jl` 2052-2090; `Compiler/src/verifytrim.jl` 880-900; `base/declared.jl`; the diff of c799ff701d (`src/task.c`, `src/method.c`).
- **Ran three probe scripts** on a compute node (`tools-local/onnode.sh -c 4`, QoS standby, each one to three minutes). The scripts and their output are in §7, which is their only home.
- Each finding is marked **verified** (a probe's output or a line of code) or **reasoned**.
- **Not examined:** C-179's rule beyond the two Opus reviews of it; the lowering; `facts.md` §3 beyond what the references cite; the stage READMEs before FT-6d; the ports.

## 2. Does the work deliver the claim?

**No, not yet, in either direction.** The claim (G-6, rule 18): a program whose own code is fully typed, and which uses only packages that pass the check, builds ahead with 0 errors and meets no "no method" in code a fully typed package owns.
- **The check passes packages whose code a program's build then refuses** (findings 1 and 2, verified; finding 5, reasoned), and methods whose declared result is false (findings 3 and 4, verified). Each was found by a probe of a few lines.
- **The check refuses the generic code the design exists to admit** (finding 6): a declared function called at a `where` variable.
- 134 gates pass on these heads. The probes below took an hour. The gates confirm the design; none attacks it (§5).

**One pattern runs through findings 1 to 5: the stand-in is a sample, and the check trusts what inference does at the sample.** A fresh concrete type shows what the code does at one type that has no methods. The claim is about every type the variable may take. Anything in Julia that tells types apart turns the sample into a wrong answer: an explicit test (rule 7 narrows it), dispatch (finding 1), a builtin that reads layout (finding 5), the state of the method table when the sample was taken (finding 3). Rule 7 lists the explicit tests one kind at a time. The principled rule is the converse: **at an open value, the code is checked to behave the same at the stand-in and at the variable's bound, and wherever it does not, the difference is a test: narrowed, or a fault.** The library has the tool for it (`_generalize`, `_may_return_at_bound`); it uses it for one question only.

### Finding 1. Dispatch in an owner-only function is a type test the stand-in does not see

**Severity: blocks the claim. Verified** (probes A1, A2).

- **The case.** A module in `@enforce_fully_typed` with an internal helper that has a generic method and a more specific one, and a public function over a parametric variable that calls it:
  ```julia
  norm1(x) = x
  norm1(x::AbstractString) = length(x)
  function firsttwice!(v::Vector{T})::Vector{T} where {T}
      push!(v, norm1(v[1]))
      return v
  end
  ```
- **What happens.** The package check reports the module fully typed. A program whose own code is one line, `main(args::Vector{String}) = length(firsttwice!(args))`, is refused by `fully_typed`: "no method `push!(::Vector{String}, ::Int64)`", owner the package. It raises `MethodError` when run. A1 is the same with a method at `Int` and a written result `::T`.
- **Why.** The boundary pass lets a call at an open value go to an owner-only function and "follows it at the open type" (`package.jl:161-163`, `CC.is_owner_only(…) && return`). The walk follows the one method that takes the call at the stand-in (`standin.jl:765-769`). The stand-in is no `AbstractString`, so `norm1(::AbstractString)` is never met in the caller's context. Rule 9 says every method of the module is checked at its signature. As built, an internal method is no entry ([traits §14.3](../reference/traits.md#143-the-package-check)): it is checked only through its callers, at the types they pass. So `norm1(::AbstractString)` is checked nowhere, and nothing checks the caller's code after it at the result it gives.
- **The composing argument is wrong at this step** ([the implementation plan](../plans/2026-12-09-fully-typed-packages-implementation.md) §3.1): "the third [an owner-only function] has no method but its owner's. So an instance at a member differs from the checked one only in results that are narrower than declared." That only the owner adds methods says nothing about which of the owner's methods a type selects. The internal `_f(x)` beside `_f(x::AbstractArray)` is among the most common idioms of Julia code. Every port will have it.
- **The same hole, reasoned:**
  - an owner-only function called with `typeof(x)` or a static parameter (`g(::Type{T})` beside `g(::Type{Int})`);
  - a box's object after `unwrap`, passed to an owner-only function (rule 13's third target);
  - an internal method added after the module's end, or by a package extension: `_package_check_edit` checks a new method only where it is an entry, alone (`package.jl:720-727`), and no entry that calls it is checked again;
  - rule 10's judgement, which uses the same sample (probe B could not be run end to end, because of finding 6; its first half is finding 4's verified case).
- **Recommendation.** [Traits §14.1](../reference/traits.md#141-the-opaque-stand-in) should say: *"A call in the module's own code that takes an open value is uniform where the methods that take it at the stand-in are the methods that may take it at the variable's bound. Where a further method may take it at the bound, the call is a type test by dispatch: the method is checked again with the variable at a stand-in under that method's argument type (the type itself where it is concrete), as for `isa`. A call the check cannot narrow so is a fault."* In code: in `_walk_tests`, for each followed call compare `_methods_by_ftype` at the call's types and at `_generalize` of them; each extra method is a row of `res.tests`. The composing argument in the plan, and the proof to come (FT-8), take uniform dispatch as a lemma.

### Finding 2. A builtin that raises at the stand-in hides the code after it

**Severity: should fix. Verified** (probe E).

- **The case.** `function firstf(x::T)::Int where {T}; y = getfield(x, 1); return only_this(y, y); end`, with `only_this(a::Int, b::String)` the only method.
- **What happens.** The stand-in has no field, so `getfield` raises there and the rest is dead. The package check reports the module fully typed. The program `firstf((1, 2))` is refused with "no method `only_this(::Int64, ::Int64)`", owner the package.
- **Why.** The walk asks "only raises at the stand-in and may return at the bound" of functions, and skips builtins (`standin.jl:751`, `f isa Core.Builtin && continue`). Rule 7 says "builtins resolve at every type and pass". A builtin resolves; it does not return at every type.
- **Recommendation.** §14.1's fault "a call at an open value that only raises at the stand-in and may return at the variable's bound" holds for builtins too (`getfield`, `fieldtype`, `nfields` used as a value, `Core.sizeof`, `arrayref` family). In code: the `_may_return_at_bound` test before the `Builtin` skip, where the statement's type is `Union{}`.

### Finding 3. Rule 10's verdict is taken once, at the definition, from the method table as it then is

**Severity: should fix (soundness, and a false refusal). Verified** (probes C, C2).

- **Too lax (C2).** In a module in `@enforce_fully_typed`:
  ```julia
  fmt(x) = "s"
  @declare describe(x::Sq)::String
  describe(x::Sq) = fmt(x)       # judged here: within
  fmt(x::Sq) = 1                 # the owner's later, more specific method
  ```
  The module's end reports it fully typed. `describe(Sq(1.0))` returns `1`. `check_declared(PC2)`, called afterwards, says "disjoint: returns Int64, outside String". So the library can see the fault and does not look.
- **Too strict (C).** With `fmt` defined below `describe`, and no method above it, the definition is refused: "`describe(x::Sq)` infers its result as Any, wider than String". A callee defined later in the file is the usual order of a Julia source file.
- **Why.** Rule 10 runs in the definition hook only (`implement.jl:512`, `_check_declared_method`). `_package_check_at_end` runs `check_fully_typed`, which does not judge results against declarations again. A verdict is no cached code with edges; nothing ends it.
- **Recommendation.** [Traits §6.8](../reference/traits.md#68-who-may-add-a-method) should say: *"A method's result is judged against the declarations at the end of its module, with the package check, in the world of that end; a method defined after the end is judged at its definition, and so is every method of the module whose result rested on a function it adds a method to. At a definition only the cheap rules run: the method lies within a declared signature, and who may define it."* `check_declared(M)` is that pass. For a plain module the pass runs at the end of its precompile. [Traits §14](../reference/traits.md#14-concreteness-and-fully-typed-mode) already says the cheap rules run at a definition; rule 10's inference is no cheap rule.

### Finding 4. Rule 10 at a stand-in accepts a method that returns outside its declaration

**Severity: should fix (soundness). Verified** (probe D; gate n97 pins one case as expected).

- **A narrowed branch that reads wider is passed** (FT-6d's choice 2; §3). Declared `keepd(x::T)::T where {T}`; another fully typed module defines
  ```julia
  OwnD.keepd(x::T) where {T <: U} = x isa Wrap ? x.inner : x      # struct Wrap <: U; inner::U; end
  OwnD.keepe(x::T) where {T <: U} = x isa Imp ? (time() > 0.0 ? M(1.0) : x) : x
  ```
  Both define in `@enforce_fully_typed`; `check_declared` says 2 within, 0 faults; the package check says fully typed. `keepd(Wrap(M(1.0)))` returns an `M` where the declaration says `Wrap`; `keepe(F(1.0))` returns an `M` where it says `F`. At the narrowed stand-in the result is `U`, or `Union{M, T}`: wider than `T`. That is no imprecision of inference. It is what the code returns.
- **A result of `Union{}` is within** (`_verdict_kind`, `declared.jl:329-330`: `rt <: declared`). A method that only raises at the stand-in passes vacuously. Gate n97 expects it: `D.conv(::Type{T}, y::Yours) where {T} = convert(T, y)` is the one method it counts as within (`r.within == 1`), and it is within because `convert(::Type{Opaque}, ::Yours)` has no method. In a fully typed module the package check catches a raise at a function (not at a builtin, finding 2). In a plain module nothing does.
- **A variable bounded by an abstract type that is no trait is checked at one fresh subtype** (§14.1). Rule 7 of the design has two kinds of variable: bounded by a trait, or parametric. The plan (§3.2) calls `T <: Real` a violation of rule 6 in a declared signature. The reference admits a third kind, and probe D's module passes with entries at `T <: U`. A fresh `mutable struct <: S` has `S`'s generic methods only: the code is checked against the fallbacks at `S`, which is what no real subtype runs. An abstract type promises nothing; this is where the sample is least like the population.
- **Recommendation.**
  - §6.8: *"At a narrowed stand-in the verdict is read as at the check signature: a result not within the declared one is refused under `@enforce_fully_typed` and reported under `@warn_not_fully_typed`. A method that only raises at the stand-in and may return at the bound is not within."* The author's remedy is the one the message already gives: write the result.
  - §14.1: a variable of an entry bounded by an abstract type that is no trait and has no contract is a fault under `@enforce_fully_typed` (the design's rule 7 as written), or the reference states why a fresh subtype stands for every subtype.
  - Rule 10's judgement where the declared result names a variable is the package check's walk of that one method (narrowing, finding 1's dispatch tests, the raise rule), with the result compared at each branch: one machinery, not two. T-187 is the symptom of two.

### Finding 5. Rule 10's gap reaches an innocent package (the cross-package form of finding 1)

**Severity: blocks the claim once finding 6 is fixed. Reasoned;** each half is verified apart (finding 1's dispatch, finding 4's acceptance).

- **The case** (probe B2's source): `Own` declares `keep(x::T)::T`. `Units`, fully typed, defines `Own.keep(x::T) where {T <: Unit} = tom(x)` with `tom(x) = x` and `tom(x::Feet) = Meters(…)`. Rule 10 judges it within at a fresh subtype of `Unit`. `G`, fully typed, calls `Own.keep` at its own variable and stores the result as a `T`. A program that uses `G` at `Feet` meets `convert(::Type{Feet}, ::Meters)`, a "no method" lifted to `G`'s line.
- **What it shows.** Three packages pass; the fault is reported in the one that did nothing wrong. Rule 19's narrow reach ([traits §14.4](../reference/traits.md#144-packages-loaded-together): "every other point another package can change is settled where it is changed") is exactly as strong as rule 10. While rule 10 has holes, the second net's reach is too narrow by those holes.

### Finding 6. A declared function called at a `where` variable is refused by the package check

**Severity: blocks the claim's use (FT-7 cannot start on generic code). Verified** (probes V1 to V7).

- **The cases,** each a one-method module in `@enforce_fully_typed`, each refused at the module's end with "unresolved call: `_declared_result(…)`":
  - V1 another package's `@declare tag(x)::String`, called as `tag(v[1])` with `v::Vector{T}`;
  - V2 the module's own declared function;
  - V3 Base's `hash(v[1], UInt(0))` and `repr(v[1])`;
  - V4 a declared result that names the variable, `keepv(x::T)::T`;
  - V6 `isequal(y, x)` at two values of `T`; V7 `y == x`.
  - V5 `where {T <: Base.Equatable}`: "no check signature". A variable bounded by the design's own set for `==` cannot be checked at all.
- **So today a fully typed generic method cannot compare, hash, print or `repr` a value of its variable,** nor call any declared function at it. The same calls one frame down, in Base's code (`Dict{K, V}`'s `hash`), pass and are listed "rests on Base's `setindex!`". The check is stricter on the author's direct call than on the same call through Base.
- **The references disagree with the build, and the design with itself.**
  - [Traits §14.3](../reference/traits.md#143-the-package-check): a call that takes an open value goes to "an operation or a declared function, each combination of its argument types within one declared signature". The boundary pass does accept it (`package.jl:152-160`).
  - Rule 14: such a call "goes to a function whose result is declared in terms of the variable". Rule 22: `show(stdout, x)`, `println(x)` "are typed in the caller, with no trait"; a declared function is one where "every value has a method (a fallback covers every type)".
  - Rule 7, second bullet: "a `Dict{K, V}` with `K` open calls `hash` at `K` and fails once Base declares `hash`". That reads as Rust's rule: an unbounded variable calls nothing.
  - The build: inference types the call by its declaration and the inliner emits `Core._declared_result(call, T, f, args…)` as a plain call with no flag (`inlining.jl:2060-2073`). The verifier takes the flagged inner call as resolved (`verifytrim.jl:892-897`) and the unflagged outer one as "unresolved call". So the refusal is an accident of the verifier, not a rule: its message names a compiler internal and no remedy.
- **No gate has the case.** Gate n82 tests the *result type* of a declared call at a stand-in (`return_types`), not that the package check accepts it. Gate n83's P5A calls a declared function at a trait argument, which is a box, a concrete type. Gate n84's toy calls nothing at a variable but Base's `getindex` and `setindex!`.
- **Recommendation.** Decide which rule it is, and write it in rule 7, rule 14, rule 22 and §14.3 in the same words:
  - **(b), which I recommend:** a declared signature whose argument is untyped, with a fallback that covers every type, takes a value of an unbounded variable; the call has the declared result, and the verifier takes `Core._declared_result` as resolved in a package's check. Rule 7's sentence about `hash` goes. It is sound at a concrete instance: the build resolves the call, and rule 10 holds the method to the declaration. At an abstract instance (`T = Any`) it rests on C-180, and rule 18 should say whose fault that is: *"a program that puts a type that is no declared type (rule 6) for a package's variable answers for the calls at it, named at the program's line."*
  - **(a):** an unbounded variable calls no function at all. Then §14.3 and rule 22 are corrected, the fault is the boundary pass's with its remedy ("bound `T` by …"), and Base supplies the bounds, each with a check signature: `Equatable`, a set for hashing, and so on.
  - Either way: `Base.Equatable` as a variable's bound gets a check signature, and gates n82 and n84 get a generic method that compares, hashes and prints.

### Finding 7. `Number` in `Equatable` shuts out the types rule 22 names as its reason

**Severity: should fix (a decision marked mine; §4). Verified** (probes F, 3).

- **The case.** `struct Num <: Real; ex; end` with `==(a::Num, b::Num)` returning an expression, as Symbolics' `Num <: Real` does.
- **What happens.** `Num <: Base.Equatable` is `true`: every subtype of `Number` is a member. The method gets two verdicts, both disjoint: outside `Bool` (the `Equatable` signature) and outside `BoolLike`. In a plain module it warns where the author sees it; in `@enforce_fully_typed` the definition is refused.
- **Why it matters.** Rule 22 gives `==(a, b)::BoolLike` as the home of "`Missing`'s three values, Symbolics' expressions, elementwise results". A package can make its result type a member of `BoolLike`. It cannot leave `Equatable`: a membership at an abstract type takes every subtype, present and future. So the design's own example cannot comply, and SciML's symbolic layer can never be a fully typed package while it subtypes `Real`. The same holds for any `AbstractString` or `AbstractChar` of a package.
- **Recommendation.** [Traits §10.4](../reference/traits.md#104-bases-declared-signatures): the members of `Equatable` are Base's concrete types and closed families (`Int8` … `BigFloat`, `Rational` and `Complex` of members, `String`, `SubString{String}`, `Char`, `Symbol`, `Nothing`); a package's number type joins by `@implement Base.Equatable T`. Generic code over `T <: Number` that branches on `==` bounds `T` by `Equatable` as well, which is the design's own principle: a bound where the code uses the values.

### Finding 8. What "no 'no method'" promises, and inference's limits at composed types

**Severity: note. Reasoned.**

- **A union's arm.** Rule 15 counts a call that can only raise; "a call where one member of a union has a method" is none. So a package can pass, and a program can build with 0 errors, and a member's branch still raises `MethodError` at run time where another member's does not. The claim as worded in G-6 ("no 'no method'") reads stronger than that. [The goals](../goals.md) should say "no call that can only raise".
- **Open issue 273's pattern 3 has no rule.** A body resolved at a stand-in, the simplest type there is, need not be resolved at a composed type: a long tuple, a deeply nested parameter, a union of four for each of two variables. Inference's limits (tuple length, type complexity, recursion over growing types, the constant-propagation budget) are functions of the instance. Rule 25 hands this to "the compiler's work"; nothing in FT-0 to FT-6d measures it. FT-8's gate needs programs that instantiate each generic entry at such types, not only at a struct of one field.

## 3. FT-6d's unreviewed choices

| | Choice | Verdict |
|---|---|---|
| 1 | Rule 10 uses stand-ins only where the declared result names a variable; elsewhere it judges with the variables free | **Endorse the free-variable judgement; the split leaves the weak check where it matters most.** |
| 2 | A narrowed branch can only make a verdict disjoint; a wider reading there is inference's imprecision | **Overturn.** Verified unsound (finding 4, probe D). |
| 3 | Narrowing looks only at the method's own body (T-187) | **Accept as a recorded deviation; close it with finding 1, by one machinery.** |
| 4a | The library's in-progress mark is the task's; another task waits | **Endorse the aim; the wait can spin forever.** Reasoned. |
| 4b | `jl_switch` refuses a switch while a runtime lock is held, in all builds | **Endorse.** |

**Choice 1.**
- *The argument holds* (reasoned). Inference of a method at the meeting, with its variables free, reads a result that holds every instance's result, in the world it ran in. So "within" there is within at every instance, and "disjoint" is disjoint at every instance. "Wider" proves nothing, and under `@enforce_fully_typed` it refuses a method that is precise at each concrete instance; the remedy (write the result) is cheap and local. That is a fair price for a strict mode.
- *Its two limits.* It is a snapshot (finding 3): a callee's later method, the method's own recursion through a method not yet in the table, and a second method of a mutually recursive pair are all read as the table then stood. And the sound judgement now covers the declarations with a closed result (`show`, `hash`, `isless`), while the declarations whose result names a variable (`convert`, `similar`, `map`, the container functions rule 14 waits for) get the stand-in's judgement, which findings 1 and 4 show is not sound for "within". The 13 minutes of gate n86 are a fact about inferring Base's methods at fresh stand-ins, where no callee is inferred yet, not about the rule.
- *Recommendation.* Keep the split as an interim. §6.8 should not call the stand-in judgement sound until finding 4's recommendation is built. Where the result names a variable, "within" needs both: within at the check signature by the package check's own walk, and no call in the method's module that is not uniform (finding 1).

**Choice 2.** Overturn it.
- Probe D: `x isa Wrap ? x.inner : x` under `keepd(x::T)::T` is accepted in `@enforce_fully_typed` and returns outside `T` at `T = Wrap`. Narrowed to a concrete type there is no abstract bound to blame: the result `U` is the field's declared type.
- The choice and choice 1 read the same verdict two ways. At the meeting with variables free, "wider" refuses in enforce mode. At a narrowed stand-in, "wider" passes. The first is the design's rule 1 (strict means refused unless shown); the second was taken to make gate n86 pass on Base's methods. Base's own methods are listed by that gate, not refused by a mode; a package in enforce mode is the case the rule is for.
- *What §6.8 should say:* finding 4's first bullet. If Base's methods then read wider at many narrowed branches, they go to gate n86's list with their reason, as its wider methods at the meeting do.

**Choice 3.** T-187 is honest as a row. It is also finding 1 seen from rule 10: a test in a callee, and a callee chosen by dispatch, are the same thing to the caller. Two walks (the package check's, rule 10's with `bound = 1`) will keep diverging. One walk, read from the closed check's own inference ([GT-39](../open-issues.md#gt-39-the-package-check-multiplies-a-packages-precompile-time), proposal (a)), closes T-187, finding 1 and most of GT-39's cost together.
- *A row to look at again:* T-183. The reference wants a value of an abstract type that is no set "checked at the boundary as a stand-in under that type". The build reads it as written, at the abstract type. Inference at an abstract type sees every method that may take the call; a fresh subtype sees the fallbacks only. The deviation is the sounder side. Retire the rule, not the row.

**Choice 4a** (`check_first_use`, `implement.jl:939-978`; gate n98).
- Within one task, a check that reaches its own member again raises `ImplementError`. Across two tasks, task A checking `(T1, X1)` and reaching `(T2, X2)`, which task B is checking, waits in `while … yield() … end`; if B's check reaches `(T1, X1)`, B waits for A. Both spin. The same pair of memberships is an error on one task and a hang on two. Gate n98 has one member and no cycle.
- The wait is a busy loop. Where a switch is refused (a generated function's body, a finalizer, under a runtime lock), the waiter raises "task switch not allowed" instead of an answer.
- *Recommendation.* [Compiler §10.4](../reference/compiler.md#104-the-member-hook) should say: *"A check in progress is the task's. A task that needs a member another task is checking waits for it, unless that task waits, directly or through others, for a member this task is checking: then the member is reported as reaching itself, as on one task."* In code: a wait-for edge per waiting task, read under `_CHECKED_LOCK` before each wait; or one reentrant lock held across a check, which serializes checks and has no cycle. A gate: two members whose checks need each other, first used from two tasks.

**Choice 4b** (`src/task.c:684-687`).
- It makes an invariant Julia already has (`ctx_switch` asserts `ptls->locks.len == 0`, `task.c:438`, which a release build does not check) a checked error in every build. A switch under a runtime lock corrupts the thread's lock frames or hangs its waiters; an error is the better failure. The measured cost, 543 to 565 ns per switch, is within noise for one branch.
- *One thing to check* (reasoned): Julia code the runtime runs while it holds a lock, and that may print. A write to a pipe or a terminal waits, and a wait is a switch. The design's own hooks run outside locks now (compiler §10.4). A tracer or a logger called under a method table's lock would now raise where it used to work by luck. One gate that defines methods with a hook that warns to a pipe, at two threads, would settle it.
- It is useful without traits: a candidate for the patches upstream ([the inventory](../design/julia-changes.md)).

## 4. The decisions marked mine

| Decision | Verdict |
|---|---|
| GT-40: `IO`'s declared results are read where declarations are read; the contract promises plain code no result | **Keep.** It gives a session's plain code back plain Julia's results. |
| A closed build reads Base's declarations in plain code; a disjoint member is refused, a wider one asserted | **Keep the typing; change what the build reports.** |
| C-179's rule (a member's use is noted with the code that rests on it) | **Not examined** beyond the two Opus reviews. No objection. |
| Open issue 275 rejected (a `Callable`'s `S` is bound by no equation) | **Keep.** An equation `S = return_type(…)` would make a run-time type follow inference, which Julia forbids for good reason. |
| Open issue 278, the narrow reading of rule 19 | **Keep the reach; strike its premise** until rule 10 is whole (finding 5). |
| Rule 15 by owner | **Keep.** Say what it promises (finding 8). |
| `==` at `Equatable` and `BoolLike`; `Equatable`'s members | **Overturn the members** (finding 7). Keep the two signatures. |
| `length` as `HasTLength{L}` | **Keep, with one wart to state.** |

- **The closed build and Base's declarations.** The typing is needed: without it `print(stdout, x)` sums results typed `Any` and does not build. It is also the one place where a binary may behave differently from the session that checked it: a stream whose `write` returns outside `Int` returns its value in the session and raises `TypeError` in the binary ([compiler §7.6](../reference/compiler.md#76-a-closed-build)). The build knows every member by use when it runs. So §7.6 should say: *"A member by use whose method's result the build cannot show within an operation's declared result is named in the build's report, with the method and the declaration, whether the build refuses it (disjoint) or asserts it (wider)."* Then the difference is never first seen at run time. A plain build prints it as a warning.
- **`Equatable`.** Finding 7. Membership at an abstract type is a promise about every type anyone will ever declare under it. `Number`, `AbstractString` and `AbstractChar` are open abstract types with no contract; Base cannot make that promise for them, and Symbolics shows it false.
- **`length`.** "Base's ranges of wide integers … are members of `HasTLength{Int}` through `AbstractArray`, and their check fails at first use." A type of Base that is a member by a blanket membership and fails its member check at first use is a run-time error in a session for code that was checked. State it as a deviation of [traits §10.1](../reference/traits.md#101-basetraits) with its count, or exclude those ranges from the membership, so that the failure is at the bound.
- **Rule 19's narrow reading.** Its sentence "every other point another package can change is settled where it is changed" rests on rule 10 holding every method to its declaration. Findings 3, 4 and 5 show three ways it does not. The reach is right once they are closed; until then §14.4 should carry them as its deviations, as it carries T-186.

## 5. Process and evidence

**Gates that test less than their names claim.**
- `n84_package_composes`: one toy package, four programs. The toy's generic methods call nothing at a variable but `getindex` and `setindex!`. No helper with two methods, no declared function at a variable, no package that must be refused. It shows that this toy composes.
- `n82_opaque_stand_in`, "a declared function's call at a stand-in has its declared result": it tests `return_types`. The package check refuses the same call (finding 6).
- `n97_rule10_check_signature`: its one "within" of module `H` is a method that only raises at the stand-in (finding 4). The gate pins a vacuous pass.
- `n83_package_check` P5A: a declared function at a trait argument, which is a box. No case at a variable.
- `n98_member_check_tasks`: one member, no cycle (§3, 4a).
- **The pattern.** The gates are examples that pass, written by the builder of the rule, at the cases the builder had in mind. The claim is "for every package that passes". The probes of §7, a few lines each, found four ways through and two false refusals in about an hour, on heads where 134 of 134 gates pass and "none carries an expected-failure check". **A tool for the pattern** (CLAUDE.md, "a failure names a pattern"): a must-refuse corpus in `experiments/implementation/`, one small package per way a type can be told apart (dispatch, a builtin on layout, reflection, a later method, a narrowed branch, an abstract bound), each with the program that breaks it. The package check must refuse each, or the program's check must pass. Probes A1, A2, C2, D and E are its first rows; today each is an expected failure, and the Deviations tables should carry them.
- **Status lines.** [Traits §14.1](../reference/traits.md#141-the-opaque-stand-in) and §6.8 say "Implemented", but for T-172, T-181 and T-187. Findings 1 to 4 and 6 are deviations of those sections that no row names.

**The cadence.** The Opus reviews of 2026-12-11 found, on the merged heads, code that departed from a stated rule (the review of FT-6c's choices says so of its items 1 and 3). Each was fixed and merged within hours, with new choices; this review finds two of those unsound or incomplete (§3). A rule's change is reviewed before its merge, not after; the user's rule for W-192 ("have an Opus agent review that suggestion") reads that way too.

**The costs.**
- [GT-39](../open-issues.md#gt-39-the-package-check-multiplies-a-packages-precompile-time): ×7.3 and ×13 on two packages, two runs each (E-577). 87 % of the check's samples are rule 7's walk, a second plain inference with a fresh cache per reading. So the measured factor is the implementation's, not the design's; a check that reads its tests from one inference per entry should cost a small multiple of the package's own inference. That is payable: Rust pays a type check per crate per build.
- The fixes this review asks for add readings: one per method that dispatch can select at the bound (finding 1), one per narrowed branch of rule 10 (finding 4). On the present walk they multiply GT-39. So proposal (a) of GT-39 comes with finding 1's fix, not after it.
- Proposal (c), the check in the package's tests and not at its precompile, gives the claim up: an image would exist that no check passed with these versions of its dependencies. Not that one.
- Every user's precompile of a fully typed package runs the check again. That is right (the dependencies' versions differ), and it makes the factor a cost to every user, not to the author alone. It belongs in GT-39's text.

**What the remaining stages will meet.**
- **FT-7 (the porting path).** Finding 6 on the first generic method that compares, hashes or prints a value of its variable. Finding 1's fix on every internal function with a method at an abstract type: each becomes a narrowing, or a fault to rewrite as a trait. An untyped or abstract-typed argument on 525 of 805 surface methods of the DataFrames fork (the design §5): finding 4's third bullet decides whether a variable bounded by an abstract type passes at a fresh subtype or is refused. And "rests on Base's `getindex`, `iterate`, `push!`" on nearly every generic method: until Base declares its container functions (rules 22, 23), rule 14's residual is the normal case, and rule 19's net carries all of it.
- **C-180.** Finding 6's reading (b) at an abstract instance, `showerror` at a caught exception, and gate n95's `bump` case all wait on it. It is the same mechanism as W-191's runaway (a place that collects the whole program), so it needs its own bound and report before it is trusted on `city_report`.
- **C-190.** A member check that never runs (a call at a family's type, or at `Any` split by `isa`) is a hole in the membership net itself. It is a soundness item, ahead of C-180, which is a capability.
- **FT-8 (the claim's gate, the proof).** The composing argument cannot be written into [the proofs](../design/proofs.md) as it stands (finding 1). It needs three lemmas stated: uniform dispatch at open values; rule 10 complete (every method's result within its declaration at every instance, in the world of the build); instantiation only at declared types (finding 6's sentence for rule 18). The gate needs the must-refuse corpus beside its programs that pass, and instances at composed types (finding 8).
- **Rule 24.** Not built, in no stage. The city report's `Column` had 107 to 516 members by use; two arguments at a set pass the product bound of 64 at nine members each. "0 errors" at a port's scale needs the table. And a table by use is run-time dispatch the program did not write: G-6's "no runtime dispatch it did not ask for" should say what a build may add past the bounds.

**The order.** The queue has C-180 and E-573, C-190, T-186, T-187, FT-7, FT-8. I would put first what changes the meaning of "passes", since every later measurement rests on it:
1. the soundness fixes at the rule (findings 1 to 4), with the must-refuse corpus, on one walk read from the check's own inference (GT-39 (a), T-187);
2. finding 6 decided and built, with `Equatable`'s check signature and its members (finding 7);
3. C-190, then C-180 and E-573;
4. FT-7 on one small package before the ports; then T-186, rule 24, FT-8.

## 6. Verdict

**The mechanism is the right shape, and the claim is not delivered: the check as built is unsound for it in four verified ways and too strict in two, and the gates could not have told.** Three days built a great deal that is sound and worth keeping: the check at a declaration, declared signatures with rule 10, ownership as what settles a call, the package and program modes of one closed check, the second net, Base's declarations in place. What fails is one idea used past its strength. A fresh concrete type is a sample of the types a variable may take, and the check believes inference at the sample. Julia tells types apart in more ways than the tests rule 7 lists, dispatch first among them, so a package passes whose internal helper has a second method, whose builtin raises at the sample, whose callee gained a method after the verdict, or whose narrowed branch returns its field. Each is a few lines; each is refused in the program, in the package's code, or returns outside a declaration that callers trust. In the other direction the package check refuses any declared function at a variable and any method whose callee is defined below it, so the generic code the claim is about cannot yet be written, and `Equatable`'s members shut out the types rule 22 was written for. None of this needs a new design. It needs the one rule that the sample must be shown to stand for the population (uniform dispatch, uniform builtins, verdicts taken at the module's end), one walk instead of two, a decision on what an unbounded variable may call, and gates that attack. Until then §14.1, §6.8 and §14.3 should not say "Implemented", and FT-7 should not start on a port.

**The top five actions, ranked.**
1. **Enforce uniformity at open values** (findings 1, 2): in the module's own code, a call at an open value whose methods at the variable's bound are more than its methods at the stand-in is a test by dispatch, narrowed per method or a fault; a builtin that only raises at the stand-in and may return at the bound is a fault. Write it in traits §14.1 and in the composing argument. Probes A1, A2 and E become gates that must refuse.
2. **Judge rule 10 at the module's end, by the package check's walk** (findings 3, 4; choices 2 and 3): `Union{}` at the stand-in is not within where the method may return at the bound; a wider narrowed branch is refused in enforce mode; an entry's variable bounded by an abstract type with no contract is a fault or is justified. Closes T-187 and probes C, C2 and D.
3. **Decide what an unbounded variable may call, and make the build agree** (finding 6): I recommend that a declared signature with an untyped argument takes it, with `Core._declared_result` resolved in the package check and rule 18 naming the program as answerable for an instantiation that is no declared type. Give `Base.Equatable` a check signature. Add generic methods that compare, hash and print to gates n82 and n84.
4. **Take the open abstract types out of `Equatable`** (finding 7), and have a closed build name every member whose result it cannot show within a declaration (§4), so that a binary never differs from its session unannounced.
5. **Change how the work is tested and ordered** (§5): a must-refuse corpus as a tool with a README; a rule's change reviewed before it is merged; one walk read from the check's own inference before more narrowing is added (GT-39 (a)); C-190 before C-180; FT-7 on one small package only after actions 1 to 3.

## 7. The probes

All on julia `next` 8bc956f80f with TraitWorld `unified` 3d2513c, `julia --startup-file=no --project=TraitWorld`, on a compute node, 4 cores. Each module below was evaluated at top level (`include_string(Main, …)`); `check_fully_typed(M; own = true)` is the package check, `fully_typed(P.main, (Vector{String},))` the program's.

**Probe 1 (A1, A2, D, E, F), output:**
```
=== A1 owner-only helper with a method at Int, result converted to T
    package check: FULLY TYPED
    program ProgA: fully typed false; refusals 1; no method refused 2, reported 0, elsewhere 0
      no method convert(::Type{Int64}, ::String) at string:8 owner Main.PA
      no method pick(::Int64) at string:13 owner Main.ProgA
    raises at run time: MethodError: Cannot `convert` an object of type String to an object of type Int64
=== A2 owner-only helper with a method at AbstractString, result pushed
    package check: FULLY TYPED
    program ProgA2: fully typed false; refusals 1; no method refused 1, reported 0, elsewhere 0
      no method push!(::Vector{String}, ::Int64) at string:8 owner Main.PA2
    raises at run time: MethodError: Cannot `convert` an object of type Int64 to an object of type String
=== D rule 10, a narrowed branch that returns outside T at some instances
  UnitsD:    package check: FULLY TYPED
    check_declared(UnitsD): within 2, faults 0
    keepd(Wrap(M(1.0))) = Main.UnitsD.M(1.0)   (declared keepd(x::T)::T, T = Wrap)
    keepe(F(1.0)) = Main.UnitsD.M(1.0)   (declared keepe(x::T)::T, T = F)
=== E getfield at the stand-in
    package check: FULLY TYPED
    program ProgE: fully typed false; refusals 1; no method refused 2, reported 0, elsewhere 0
      no method only_this(::Int64, ::Int64) at string:8 owner Main.PE
      no method firstf(::Tuple{Int64, Int64}) at string:13 owner Main.ProgE
    raises at run time: MethodError: no method matching only_this(::Int64, ::Int64)
=== C rule 10 with a callee defined after the method
    ERROR: LoadError: DeclarationError: `describe(x::Main.PC.Sq)` at string:7 (Main.PC) infers its result as Any, wider than String, the declared result of `describe(::Main.PC.Sq)::String` (Main.PC, string:6). Write the method's result (`::String`), or fix the inference (traits §6.8)
```
The sources:
```julia
module PA                                   # A1
using TraitWorld
@enforce_fully_typed @trait_module
export pick
helper(x) = x
helper(x::Int) = "an int"
function pick(x::T)::T where {T}
    return helper(x)
end
end
module ProgA; using ..PA; main(args::Vector{String}) = pick(length(args)); end

module PA2                                  # A2
using TraitWorld
@enforce_fully_typed @trait_module
export firsttwice!
norm1(x) = x
norm1(x::AbstractString) = length(x)
function firsttwice!(v::Vector{T})::Vector{T} where {T}
    push!(v, norm1(v[1]))
    return v
end
end
module ProgA2; using ..PA2; main(args::Vector{String}) = length(firsttwice!(args)); end

module OwnD                                 # D
using TraitWorld
@enforce_fully_typed @trait_module
export keepd, keepe
@declare keepd(x::T)::T where {T}
keepd(x::T) where {T} = x
@declare keepe(x::T)::T where {T}
keepe(x::T) where {T} = x
end
module UnitsD
using TraitWorld
import ..OwnD
@enforce_fully_typed @trait_module
abstract type U end
abstract type Imp <: U end
struct M <: U; v::Float64; end
struct F <: Imp; v::Float64; end
struct Wrap <: U; inner::U; end
OwnD.keepd(x::T) where {T <: U} = x isa Wrap ? x.inner : x
OwnD.keepe(x::T) where {T <: U} = x isa Imp ? (time() > 0.0 ? M(1.0) : x) : x
end

module PE                                   # E
using TraitWorld
@enforce_fully_typed @trait_module
export firstf
only_this(a::Int, b::String) = 1
function firstf(x::T)::Int where {T}
    y = getfield(x, 1)
    return only_this(y, y)
end
end
module ProgE; using ..PE; main(args::Vector{String}) = firstf((length(args), 2)); end

module PC                                   # C
using TraitWorld
@enforce_fully_typed @trait_module
export describe, Sq
struct Sq; s::Float64; end
@declare describe(x::Sq)::String
describe(x::Sq) = fmt(x)
fmt(x::Sq) = 1
end
```

**Probe 2 (V1 to V7, C2, B2), output** (each V module refused at its end; the report's first fault shown):
```
=== V1 another package's declared function, result String
  rule 7: tagfirst(::Array{T, 1}) where {T}      T (open): fault
      refusal: unresolved call: _declared_result(Main.OwnV.tag((…)::TraitWorld.Opaque{1})::Any, String::Type{String}, Main.OwnV.tag::typeof(Main.OwnV.tag), (…)::TraitWorld.Opaque{1})::String at string:16 below tagfirst (string:16)
=== V2 the module's own declared function
      refusal: unresolved call: _declared_result(tag2((…)::TraitWorld.Opaque{1})::Any, String::Type{String}, …)::String
=== V3 Base's declared hash and repr
      refusal: unresolved call: _declared_result(hash((…)::TraitWorld.Opaque{1}, 0x0000000000000000::UInt64)::Any, UInt64::Type{UInt64}, …)::UInt64
      refusal: unresolved call: _declared_result(repr((…)::TraitWorld.Opaque{1})::Any, String::Type{String}, …)::String
=== V4 a declared result that names the variable
      refusal: unresolved call: _declared_result(Main.OwnV.keepv((…)::TraitWorld.Opaque{1})::Any, TraitWorld.Opaque{1}::Type{TraitWorld.Opaque{1}}, …)::TraitWorld.Opaque{1}
=== V5 == at a variable bounded by Base.Equatable
  rule 7: counteq(::Array{T<:Equatable, 1}, ::T<:Equatable) where {T<:Base.Equatable}: no check signature ()
      T (trait): bounded
=== V6 isequal at an unbounded variable
      refusal: unresolved call: _declared_result(isequal(…::TraitWorld.Opaque{1}, x::TraitWorld.Opaque{1})::Any, Bool::Type{Bool}, …)::Bool
=== V7 == at an unbounded variable
      refusal: unresolved call: _declared_result(==(…::TraitWorld.Opaque{1}, x::TraitWorld.Opaque{1})::Any, Base.BoolLike::Type{Base.BoolLike}, …)::Base.BoolLike
=== C2 rule 10, a callee's more specific method defined after
    package check: FULLY TYPED
    describe(Sq(1.0)) = 1   (declared ::String)
    check_declared(PC2) after the module's end: within 0, faults 1
      disjoint  `describe(x::Main.PC2.Sq)` at string:8 (Main.PC2) returns Int64, outside String, the declared result of `describe(::Main.PC2.Sq)::String` (Main.PC2, string:7). Return within String (traits §6.8)
=== B2 rule 10 at a bounded variable, the caller a third package
    ERROR: PackageCheckError: the module Main.G … refusal: unresolved call: _declared_result(Main.Own.keep((…)::TraitWorld.Opaque{1})::Any, …)   (finding 6 stops it)
```
The sources (the V modules each in `@enforce_fully_typed @trait_module`, `using TraitWorld`):
```julia
# OwnV: @declare tag(x)::String; tag(x) = "a"; @declare keepv(x::T)::T where {T}; keepv(x::T) where {T} = x
function tagfirst(v::Vector{T})::String where {T}; return OwnV.tag(v[1]); end                  # V1
@declare tag2(x)::String; tag2(x) = "a"
function tagfirst2(v::Vector{T})::String where {T}; return tag2(v[1]); end                     # V2
function hashfirst(v::Vector{T})::UInt where {T}; return hash(v[1], UInt(0)); end              # V3
function reprfirst(v::Vector{T})::String where {T}; return repr(v[1]); end                     # V3
function renew4!(v::Vector{T})::Vector{T} where {T}; v[1] = OwnV.keepv(v[1]); return v; end    # V4
function counteq(v::Vector{T}, x::T)::Int where {T <: Base.Equatable}                          # V5; V7 without the bound
    n = 0; for y in v; y == x && (n += 1); end; return n
end
function countis(v::Vector{T}, x::T)::Int where {T}                                            # V6
    n = 0; for y in v; isequal(y, x) && (n += 1); end; return n
end

module PC2                                  # C2
using TraitWorld
@enforce_fully_typed @trait_module
export describe, Sq
struct Sq; s::Float64; end
fmt(x) = "s"
@declare describe(x::Sq)::String
describe(x::Sq) = fmt(x)
fmt(x::Sq) = 1
end

# B2: Own as OwnD with `keep`; then
module G
using TraitWorld
import ..Own
@enforce_fully_typed @trait_module
export renew!
function renew!(v::Vector{T})::Vector{T} where {T}
    y = Own.keep(v[1]); push!(v, y); return v
end
end
module Units
using TraitWorld
import ..Own
@enforce_fully_typed @trait_module
abstract type Unit end
struct Meters <: Unit; v::Float64; end
struct Feet <: Unit; v::Float64; end
tom(x) = x
tom(x::Feet) = Meters(x.v / 3.28)
Own.keep(x::T) where {T <: Unit} = tom(x)
end
```

**Probe 3 (F), output:**
```
Num <: Base.Equatable: true; Int <: Base.Equatable: true
  declared: Tuple{typeof(==), Any, Any} :: Base.BoolLike
  declared: Tuple{typeof(==), A, B} where {A<:Base.Equatable, B<:Base.Equatable} :: Bool
  verdict: disjoint rt Main.Sym.Num declared Base.BoolLike at Tuple{typeof(==), Main.Sym.Num, Main.Sym.Num}
  verdict: disjoint rt Main.Sym.Num declared Bool at Tuple{typeof(==), Main.Sym.Num, Main.Sym.Num}
SymFT: LoadError: DeclarationError: `==(a::Main.SymFT.Num2, b::Main.SymFT.Num2)` at string:5 (Main.SymFT) returns Main.SymFT.Num2, outside Base.BoolLike, the declared result of `==(::Any, ::Any)::Base.BoolLike` (Base, declared.jl:89). Return within Base.BoolLike (traits §6.8)
```
The source: `module Sym; struct Num <: Real; ex::Any; end; Base.:(==)(a::Num, b::Num) = Num(:($(a.ex) == $(b.ex))); end`, and the same in a module in `@enforce_fully_typed`.

---

## Addendum (2026-12-12)

The user accepted the review in full (2026-12-12: "All of that sounds fair."), and on finding 7 added: "if we want an open type for the concept Number, which combines a bunch of properties like Equatable, we have to define it ourselves. This is an unavoidable price of backwards compatibility, and the fact that Number doesn't mean anything is exactly the problem that we're fixing."

- **Finding 7 and §4's `Equatable`:** decided. [Traits §10.4](../reference/traits.md#104-bases-declared-signatures) states the members (Base's concrete types and closed families; no open abstract type); T-188 until built; the decision row (§18 of the decision log); the alternatives.
- **The order of §5 and the top five actions:** the work queue's W-192 row follows it.
- **Findings 1 to 6, 8, the choices of §3, and §4's closed build:** taken by the next stages in that order; each addendum line below names where it went as it is built.
- **Findings 1 to 5 and §3** (W-192 FT-S1, after [the Opus review of FT-S1](2026-12-12-fts1.md); julia `next` f961bb34bd, TraitWorld `unified` d0428e1):
  - Finding 1 (dispatch) and finding 5: built. [Traits §14.1](../reference/traits.md#141-the-opaque-stand-in) states uniform dispatch and the walk's default deny; the composing argument's lemma is in [the design note](../plans/2026-12-09-fully-typed-packages.md#lemma-uniform-dispatch). Corpus rows A1 to A6, L1, B2 and the FT-S1 review's X1 to X10, X12, X15 to X18, X21. T-189 retired; Base's undeclared functions stay rule 14's residual, T-193 (row X14).
  - Finding 2 (builtins): built (§14.1). Rows E, V1. T-190 retired.
  - Finding 3 (rule 10 at the definition): built; rule 10 is judged at the module's end ([traits §6.8](../reference/traits.md#68-who-may-add-a-method)). Rows C, C-ok, C2. T-191 retired.
  - Finding 4: built. A wider narrowed branch is refused in enforce mode, `Union{}` at a reading is within only where it raises on purpose (`:vacuous`), and the abstract bound stays allowed by the lemma of uniform dispatch. Rows D1 to D3, V1 to V3. T-192 retired.
  - §3: choice 2 overturned and built; choice 3 closed by one walk (T-187 retired); choice 1 kept. Choices 4a and 4b were not part of this stage.
  - §5: the must-refuse corpus is a tool with a README (`experiments/implementation/must-refuse/`), and GT-39's proposal (a) is built (E-578).
- **Finding 6, finding 7, §4 and action 3** (W-192 FT-S2, after [the Opus review of FT-S2](2026-12-12-fts2.md); julia `next` 60bfafe97e, TraitWorld `unified` 3e28b1c):
  - Finding 6: reading (b) built with its condition. A declared signature with an untyped argument takes an unbounded variable where a method covers every type ([traits §6.5](../reference/traits.md#65-results), [§14.3](../reference/traits.md#143-the-package-check)); a branch on `==` at an unbounded variable is a fault ([§14.1](../reference/traits.md#141-the-opaque-stand-in); GT-41); rule 18 names the program's line for an instance at a type that is no declared type ([§14](../reference/traits.md#14-concreteness-and-fully-typed-mode)). Rule 7's sentence on `hash` replaced; rules 14, 15, 18, 22 in the same words. Rows F6A, F6B, YK pass; Y1 to Y4 refused. Gates n82 and n84 hold generic methods that compare, hash and print.
  - Finding 7: built. `Equatable`'s members are Base's concrete types and closed families; its box is checked, with the equality family at its kept forms ([traits §10.4](../reference/traits.md#104-bases-declared-signatures)). Rows F7A, F7B, Y5. T-188 retired.
  - §4: built. A closed build names every member by use whose result it cannot show within an operation's declaration, the asserted ones counted as warnings ([compiler §7.6](../reference/compiler.md#76-a-closed-build)); gates n89, n99. A pirate's disjoint method at a call the build resolves by concrete types is reported where it is defined and not refused by the build: compiler C-184.
