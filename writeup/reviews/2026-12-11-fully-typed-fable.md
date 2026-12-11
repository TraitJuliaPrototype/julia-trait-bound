# Review (Fable): fully typed packages, FT-0 to FT-6d (2026-12-11)

**Progress:** §1 (how it was done), §2 (does the work deliver the claim) and §7 (the probes) are written. Next: §3 (FT-6d's unreviewed choices), §4 (the decisions marked mine), §5 (process and evidence), §6 (verdict and the top five actions).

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
- **The check passes packages whose code a program's build then refuses** (findings 1, 2, 5), and methods whose declared result is false (findings 3, 4). Each was found by a probe of a few lines.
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
- **Why.** The boundary pass lets a call at an open value go to an owner-only function and "follows it at the open type" (`package.jl:161-163`, `CC.is_owner_only(…) && return`). The walk follows the one method that takes the call at the stand-in (`standin.jl:764-769`). The stand-in is no `AbstractString`, so `norm1(::AbstractString)` is never met in the caller's context. Rule 9 checks that method at its own signature; nothing checks the caller's code after it at the result it gives.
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
- **Why.** The walk asks "only raises at the stand-in and may return at the bound" of functions, and skips builtins (`standin.jl:747`, `f isa Core.Builtin && continue`). Rule 7 says "builtins resolve at every type and pass". A builtin resolves; it does not return at every type.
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
- **A result of `Union{}` is within** (`_verdict_kind`, `declared.jl:330-331`: `rt <: declared`). A method that only raises at the stand-in passes vacuously. Gate n97 expects it: `D.conv(::Type{T}, y::Yours) where {T} = convert(T, y)` is the one method it counts as within (`r.within == 1`), and it is within because `convert(::Type{Opaque}, ::Yours)` has no method. In a fully typed module the package check catches a raise at a function (not at a builtin, finding 2). In a plain module nothing does.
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
