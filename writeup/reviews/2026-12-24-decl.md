# Review of stage `decl`: what Base states at open numbers and containers

**Reviewed:** julia 50efc20728, TraitWorld 5757180, experiments a4b3ceaf. **Base:** julia 308e704cce, TraitWorld 8a2a157.
**Asked:** is each of five choices right, and does a package that passes stay right whatever other passing packages add.

**In short.** All five choices are right in direction. Three need a change. Two findings stop the merge, 886 and 889. In both, package A, package B and their user all pass, and the call raises.

**How to read the outcomes.** A is the generic package, B adds a type or a method, U is a checked module that calls A at B's type.
- *All pass, raises*: nobody is refused. The worst outcome.
- *Only U is refused*: A and B pass and do not work together. No wrong program is accepted, but composition is broken.

# The choices

| | Verdict | Why, and the change |
|---|---|---|
| 1. A declaration of Julia's states a part of its function | **Keep, with a change** | The old refusal ("lies in no declared signature") also caught methods that lie *partly* over the declared part. It is gone and nothing took its place (886). Change: judge a method wherever it meets a declared signature, which is what traits §6.8 says. Also, `copy` is stated for every abstract array, and a package can break that without a method of `copy` (888) |
| 2. `Floatable` apart; conversions; `Union{T, Float64}` | **Keep, with a change** | The sets are right. What a family of numbers owes is checked at one of its types and can be false at another (889). Change: check it at the open family |
| 3. A conversion that nothing states is a fault, in Julia's code too | **Keep** | It closes 13 wrong acceptances of my 124 engine programs and adds none there. Price: 3 of 63 ordinary programs that passed are refused now, 2 of them right (893) |
| 4. Reads of Julia's abstract containers use the contracts | **Keep, with a change** | Good enough for Julia's own types: the verdict names what it rests on. Not for a package's own type that says it is an array and has no `size` or `getindex`: no check looks at it (887) |
| 5. The narrowing, the splits, the chain, a call read before it is a fault | **Keep** | None of 124 programs is newly accepted and wrong. 27 right ones pass that did not. The chain rests on something no check holds (891) |

**What would show choice 1 wrong:** a method of B that A's declared call reaches and that no rule judges. I found two ways: a partial overlap (886, repairable) and a callee (888).

**On choice 2, for a user:**
- `sum(v) / length(v)`, a variance, a trapezoid rule, Horner, `0.5 * x + y` stored or returned: all pass at `FloatLike`.
- Arithmetic *and* `Float64(x)`: `T <: All{FloatLike, Floatable}` is refused for `x + x`, `zero(T)` and `0.5 * x` (T-200, older). A named set works: `@trait MachineFloat <: (FloatLike, Floatable)`, with its members listed. The guidance should say so.
- A `Union{T, Float64}` can be used in further arithmetic, `sqrt`, `abs`, comparisons, and stored or returned. It cannot be given to a helper `k(x::T) where {T <: FloatLike}`, squared by `^2`, or put in an array literal (894).
- No cost where the type is known: `y[i] = a * x[i] + y[i]` over 10^5 items takes 18.4 to 19.6 us typed and 18.8 to 19.6 us plain at `Float32`, 16.4 and 16.2 to 16.4 us at `Float64`, no allocation (`logs/cost-new.log`).
- A dual number or a `Measurement` whose promotion follows the usual rule (`Du{Float32}` with a `Float64` is a `Du{Float64}`) is no `FloatLike` at `Float32`. That is a real price. I would still keep the statement, since `0.5 * x` is what users write.

# Findings

## Stop the merge

**886. A method that lies partly over a declared signature is not judged when the engine is on.**
- A: `isempty(h.v) ? 1 : 2` at a field `v::AbstractVector{T}`. B: `Base.isempty(v::Union{Vec{Int}, Own}) = v isa Own ? true : missing`.
- Check: A, B and U pass, in both orders. Run: `TypeError: non-boolean (Missing) used in boolean context`. The build refuses the call.
- `Base.copy(v::Union{Vec{T}, Tuple{Vec{T}}}) = Any[1]` passes in the same way. The run happens to return 1, from a `Vector{Any}` where the check has a `Vector{Int}`. The build refuses.
- `Base.get(io::MyIO, k::Symbol, d::D) where {D} = nothing` passes too. There only U is refused, and `ask_build` says "builds". (With both as modules of one session and A first, B is refused; as packages it is not.)
- The same with real packages, precompiled apart, in both load orders (`pkgs.sh`: `partly`, `iopart`).
- The ordinary mistake of an untyped argument is no longer caught at B: `Base.hash(x::Own, h) = 1`, `Base.write(io::MyIO, x) = nothing`, `Base.show(io, x::Own) = 1`. B passes, and every such call raises an ambiguity error.
- **The base:** refuses A or B in every one of these cases.
- **Cause:** the module's end asks `declared_function_result` at the method's whole signature, which gives nothing for a partial overlap (`bounds.jl`, `drts`). `check_declared(L)` calls the `get` method disjoint, and the library with the engine off refuses both the `isempty` and the `get` package. So the two checks disagree.
- **Repair, tried:** `partly.patch`, 11 lines, runs the existing judgement (`_declared_verdicts`) where the whole signature has no declaration. On `pairs1`, `pairs2` and `pairs5` it refuses B in every case above.
- It also refuses two right cases, `trait-copy-ok` and `trait-not-ok`: A's method at its own open trait meets the declared part only in types that nobody has. The repair must leave those meetings out. I did not run the gates on it.

**889. A family of numbers joins `FloatLike` on the strength of one of its types.**
- The project's own test package shows it. `comp/typed/Uncertain` has `promote_rule(::Type{Measurement{T}}, ::Type{T})`. A: `half(x::T)::T where {T <: FloatLike} = 0.5 * x`.
- Check: Uncertain, A and U all pass. Run: right at `Measurement{Float64}`; at `Measurement{Float32}` "promotion of types Float64 and Measurement{Float32} failed to change any arguments" (`meas.jl`).
- A second form: the rule gives `Du{Float64}` for `Du{Float32}`. With `x < 0.5 ? x : x` all pass, and the first use raises `ImplementError: Du{Float32} cannot be a member`.
- **The base:** refuses A, for `0.5 * x` was not stated.
- With a false promotion with an `Int` (a rule for `Du{Float64}` only) the base refused B, through the derived `sign`. Now all pass and the call raises. So a fault that was said before is hidden. I did not locate why.
- **Cause:** `_promoted_with` (`derive.jl`) asks `promote_type` at the first type it finds for the family, `Float64`, the one type at which the rule holds.
- **Repair, not tried:** ask at the family's stand-in, or at every known type of the parameter. Where no rule covers the family, write the method from `oftype`, as is done now where there is no promotion at all (those families pass and run right).

## Do not stop it, but belong in the findings list with an owner

**887. A type that says it is an array and is none.**
- B: `struct Vec{T} <: AbstractVector{T}` with no `size`, or with `size` and no `getindex`. A: `length(h.v)`, or `h.v[1]`, at a field `v::AbstractVector{T}`.
- Check: A, B and U pass, both orders, real packages too. Run: `MethodError` on `size`, or `CanonicalIndexError`. The build refuses.
- **The base:** refuses A. With a trait argument (`v::Indexable{T}`) A and B pass on both, and U is refused.
- **Proposal:** at a module's end, check each of its concrete types under one of Julia's abstract containers against the contract that the library declares for all of them. Then "as every such type is" has someone who answers for it.
- I do not stop the merge for it, because the verdict of A names this reliance and a build refuses the call. The main session may weigh it otherwise: it is a wrong acceptance that the base does not have.

**888. `copy` of an abstract array, broken through `similar`.**
- B: `Base.similar(v::Vec{T}) where {T} = Vector{String}(undef, length(v.a))`, no method of `copy`. A: `copy(h.v)[1]`.
- Check: all pass, both orders, real packages too. Run: `MethodError: Cannot convert an Int64 to a String`. The build refuses. **The base:** refuses A.
- **Proposal:** state `copy` for `Array` only, or state `similar(::AbstractArray{T,N})::AbstractArray{T,N}` beside it, so that B is judged. ODECore's `save_discretes!` now uses `deepcopy`. I did not check which other entries need the abstract form.

**890. A package's `convert` may return anything.**
- B: `Base.convert(::Type{Vector{Union{Own, Missing}}}, v::Vector{Own})::String`. A: `convert(Vector{Union{T, Missing}}, v)`, accepted item by item.
- Check: A and B pass, only U is refused. The same for a tuple and for `Vector{My}` from `Vector{Int}`. **The base:** refuses B.
- **Proposal:** hold every method of `convert(::Type{T}, x)` to a result of type `T`. It is `convert`'s meaning, and one cheap rule.

**891. `x * y * z` is taken as two products.**
- B: `Base.:*(a::My, b::My, c::My)::String`. A and B pass, only U is refused. **The base:** the same for `x + x + x`; for `x * x * x` and `0.5 * x * y` it refuses A.
- **Proposal:** judge a package's method of `+` or `*` of three or more against the chain's result.

**892. A's own method at its own trait does not bind the trait's members.**
- A: `Base.write(io::IO, x::X)::Int` and a call of it. B's member: `Base.write(io::IO, x::Own)::String`. A and B pass, only U is refused. The same for `!` and `&`.
- **The base:** refuses A for these three, and has the same fault for `copy`, `length` and `get`. So choice 1 widens an older fault.
- **Proposal:** a package's method of another owner's function at the package's own trait is a declaration for the trait's members.

**893. Two right stores are refused now.**
- `o[i] = v[i]` with `v::Vector{T}, T <: IntegerLike`, into a `Vector{Float64}` and into a `Vector{Int}`. Both passed on the base. `Float64(x)` and `Int(x)` are stated there, so the conversions hold too.
- The third, `T <: FloatLike` into a `Vector{Float64}`, is refused rightly: a `FloatLike` need not have a `Float64`.
- So the README's criterion 3 ("the one right twin refused is `R:map-right`") holds for its files, not in general. The message does say what to write.
- **Proposal:** state `convert(Int, x)` and `convert(Float64, x)` at `IntegerLike`. T-198's reason concerns the kept forms of `ConvertsTo`; whether it applies here must be tried.

**894. The message at a `Union{T, Float64}` does not help.** `k(0.5 * x)` says "take a value of the type"; `(0.5 * x)^2` names `Float16`. It should say `oftype(x, 0.5) * x`, which passes.

**895. "The read raises" is not so.** `length(h.v)` at `UInt(1):UInt(3)` or `Int128(1):Int128(3)` gives a `UInt64` or an `Int128`, and the read goes through. A later call `k(::Int)` raises. A and B pass, only U is refused, with a message that does not name the length. The README's choice-4 row should say this; these ranges are ordinary.

## One line each

- Older, on both arms, all pass and raise: `isempty((x, 1))` with B's method at `Tuple{Own, Int}`; A's `isempty(x::X)::Bool` with a member's method that returns an `Int`.
- Older, on both arms, accepted and wrong: `get!(() -> "a", Dict(1 => 2), 3)`; `mapreduce(b -> "a", +, v; init = 0)`.
- In one session, a right `get` or `haskey` at B's own `IO` is refused if A was defined first, and accepted if B was. The base does the same for `displaysize`. Precompiled packages are right in both orders.
- `ncodeunits(::AbstractString)` is declared and still refused at a value of that type: no method covers it.
- `y::Float64` at a `Union{T, Float64}` is accepted and raises at a `BigFloat`: an assertion the author wrote.

# The counts

| Files | What | New | Base |
|---|---|---|---|
| `eng.jl` | 124 programs, choices 3 and 5 | 104 as wanted, 2 wrong acceptances, 12 right refused, 6 not valid as written | 64, 15, 39, 6 |
| `ord.jl` | 63 ordinary right programs that store or convert | 41 pass, 21 refused, 1 not valid | 38, 18, 7 (6 of them name `Floatable`) |
| `nums.jl` | 32 programs at the number sets | 22 as wanted, 9 right refused, 1 the assertion above | 5, 21, 6 name `Floatable` |
| `pairs1.jl` to `pairs6.jl` | A, B and U, most in both orders | 886 to 892 | |
| `pkgs/` | 6 pairs of real packages, both orders | 886, 887, 888 | A refused |

For choice 3 over real code I read the builder's logs and did not run them again: no entry of the four ports is lost (217 to 236 pass), and the five packages of `comp` keep their verdicts.

# What I did not look at

- The oracles, the gates, the corpus, the cost of the image and of loading.
- Trimmed binaries: "the build" above is `ask_build`'s answer, not a binary that ran.
- An unchecked B, but for one case: with a plain package's `get` that returns `nothing`, A's verdict turns to "not yet" and the call raises a `TypeError`.
- `@info` (884), `unstated_item` past five levels, dictionaries with abstract keys.
- Whether A's verdict names its reliance in 891 and 892.
- The known fault of `numsummary` in TraitTables, left alone as asked.

# How to run

On a node, from the workspace: `tools-local/onnode.sh -c 48 -m 200G -t 1:00:00 -- bash wt/decl-rv-exp/implementation/decl-review/<script>`.

| | |
|---|---|
| `twins.sh eng.jl ord.jl nums.jl cont.jl`, then `cmp.py <file> [regex]` | one module each, both arms |
| `pairs.sh pairs1.jl …`, then `show.py <file> [regex] [v or b]` | A, B, U in their orders, both arms |
| `pkgs.sh [case…]` | real packages; `pkgs.py` writes the environment |
| `meas.jl`, `cost.jl`, `off.jl` | the package Uncertain; the cost of the union; the engine off |
| `ARMS=fix`, `arms.py new fix <file…>` | the trial of `partly.patch`, in `wt/decl-rv-fix` (5757180 with the patch) |
