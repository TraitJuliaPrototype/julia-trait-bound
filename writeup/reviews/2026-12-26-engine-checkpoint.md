# Checkpoint: the bounds engine as the only check, and its shape (E-1010, second part)

2026-12-26. A Fable checkpoint on [the review of the engine](../../experiments/implementation/engrev/REVIEW.md). It judges; it built nothing. Heads: Julia a15ed941b3, TraitWorld bf7c70a, experiments b4d17280b. Three runs of its own, scripts and logs in `wt/engjudge-tmp/` (`run.sh` with `tab.py`, `tab2.py`; `census-rows.sh`; `own.sh`), on a node under load: times are rough. Each statement is marked **log**, **code**, **source** or **judgement**.

## Verdict

1. "Yes, after two repairs" is not right as it stands. 1115 and 1116 are not two faults: they are the two places where the engine answers from Julia's code as it reads it, and not from something a later package is held to. Repair 2 reaches at most 18 of the 116 programs that still raise after repair 1.
2. The different shape is the right design, and it is the adopted plan's own (rules 13, 14, 22, 26): a call at an open value is answered by a declaration, a call at known types by the build's question. Then P2 is rule 10, and a kept verdict rests on nothing that another fully typed package can change.
3. The engine may be the only check now, and the present check may go, under an honest name: a pass that rests on read calls says so wherever a verdict is shown. Nothing new is built on the reading. It goes as Base declares the twelve functions that carry 88 % of it.

## 1. Two faults, or a premise that fails more widely?

- **1116 is the mechanism, not a fault of it** (log). A verdict made by reading rests on a lookup under the bound, and the kept verdict asks it again. So UniqB's method ends UniqA's pass: "its pass does not hold with what was defined since" (`three-uniq-on.log`). The promise excludes exactly this, and the code did what it was built to do.
- **The plan names the class as open** (source: [the fully typed packages](../plans/2026-12-09-fully-typed-packages.md) §5): "rule 14's residual until Base declares its container functions", and "two packages that know nothing of each other".
- **Repair 2 closes cases** (log, my count over `logs/override-on-ahead/`). The 116 are methods of `getproperty` 23, `memoryref` 18, `getindex` 17, `checkbounds` 9, and so on; predicates of any kind are at most 18. 91 are B's method at another owner's type with B's type as a parameter (`Vector{P9}`, `Box1{P9}`).
- **Repair 1 is right. Its limits** (code):
  - `ask_build` passes over a "no method" (`bounds_builds.jl:81`): the 66 `MethodError`s are invisible to it by construction.
  - It answers "unbacked" at every call that holds a variable (`bounds_builds.jl:49`): a generic package still passes alone and fails at its user.
  - `_build_base()` is `nothing` while an image is written (`buildbase.jl:434`): a precompile asks without the build's Base. Test this first.
- **Do 1115 and 1116 close by the shape?** 1116 does, with no repair of its own. 1115 is the shape's second half and has to be built: it is repair 1. Its second limit goes with the shape, since no code is read and a caller stops at the declaration. The other two stay.

## 2. The different shape, with Julia, Base and the library counted as one

- **Rust and Swift** (source, from memory: the Rust Reference on bounds, the orphan rules and "local type"; Swift's generics). A generic body is checked once against its bounds. A callee is known by its signature, never by its body. Coherence settles which implementation runs: `Vec<Local>` is not local.
- **Reading infers a signature from a body, and gets neither half exactly** (judgement). Which method: a lookup that later methods change (P2). What it asks of `T`: the `lacks`, 17 for one `sort`, so they can only be notes (1119, 1120). `sort(v::Vector{T})::Vector{T} where {T<:Comparable}` states both, and its refusal says "write `T <: Comparable`".
- **Lines and rules, together.** Out: the reading (1,000 to 1,300 lines), the `lacks` and their second check at the caller, `read_again!`, the kept questions that are lookups of Julia's functions, rule 14's residual, rule 19's net. In: one rule, and one row per form of call. The twelve modules' checks take 86 s with reading and 35 s without (log; fewer entries end). Lab keeps its 35 verdicts: 19.2 s to 3.6 s.
- **What must be declared** (log, `tab.py`). Without reading, 187 of 651 passing entries are lost: 77 of 361 in the ports' six modules, 110 of 290 in comp's six packages. Reading answers 533 distinct calls there, of 81 functions. Twelve carry 469: `push!` 191, `convert` 113, `getindex` 44, `iterate` 31, `append!` 18, `indexed_iterate` 16, `length` 13, `setindex!` 11, `setproperty!` 11, `Generator` 8, `sum` 7, `_array_for` 6. The tail does not converge: the ports name 36 functions, comp 65, 20 in common. The tail is `@assume`'s.
- **What a row costs a plain package** (log, `census-rows.log`: upstream's 69,891 methods, v1.13.2).
  - **Rows at Julia's own containers cost nothing.** Of 19 rows tried at `Vector{T}`, `Array{T,N}` and `Dict{K,V}` (`push!`, `append!`, `pop!`, `getindex`, `setindex!`, `iterate`, `length`, `first`, `last`, `sort`, `similar`, `get`, `haskey` and others), no upstream method lies within any.
  - **Rows over every value bind upstream.** Within the row: `length` 193 methods, `isempty` 54, `in` 48, `<` 42. Certainly outside: `length` 2 (`TranscodingStreams.Memory` a `UInt64`, `DelaunayTriangulation.BoundingInterval` a `Float64`), `<` 6 (all `Tables.Col`, a lazy `Tables.Cmp`). Wider: `any` and `all` at FillArrays give `Union{Missing,Bool}`, as Base's own do at a tuple. So repair 2's `any(f, c)::Bool` cannot be stated. It is `Bool` at `Equatable` items and `BoolLike` elsewhere, as `==` is.
  - **What the plain package's user sees:** nothing in a session. A typed caller asserts, and gets a `TypeError` at its call. A build refuses a disjoint result (rule 18).
- **Base's own methods that break a row (607)** (log: `arch2/logs/breaks-1.log`). Each break is at a row stated for any container: `setindex!` and `push!` at `ENV`, `push!` at a `CompositeException`, `string` at an own string type, `>` at a symbolic order, `in` at `missing`. None is at `Vector`, `Array` or `Dict`. So: state the row at the family that keeps it; state the result Base gives (`BoolLike`); change Base where the method is an accident.
  - Not statable: `map`, `collect`, `step`, a tuple by position. A tuple's read is Julia's own by stage `own`, typed as the builtin it is. A comprehension needs its element type from the check: a change of lowering or of Base. These are 30 of the 533 (`indexed_iterate`, `Generator`, `_array_for`).
- **An undeclared function of a plain package.** At known types the user writes nothing: the build's question asks that code as it asks Base's. At an open value: `@assume f(x)::R` at the call, or the same line once in a function of one's own. The package's author can `@declare` without being fully typed (E-962: 10 of 12 callers pass). None of this makes a plain package build where its own code dispatches: that is rule 20's line.
- **Ownership by argument is the other half** (log, `tab2.py`). In 370 of 441 read calls the open type sits only inside a parameter (`Vector{S}`, `Pair{S,S}`). Ownership says which method runs; the row says its result and bound. One line per form should state both. The check needs the row only.
- **What the shape does not prove** (judgement). A declared function's body at a new member is first compiled by the program's build. Base's gate, without the reading, is a test at listed types plus rule 22's assertion.

## 3. Before, with or after the deletion

- **The deletion does not hang on the shape** (log: `compare.txt`). The present check passes 100 of the 498 holes too, refuses A in 213 because it is coarser, and passes none of the three user packages. Delete it with the switch. Keep `override.sh`: its count of holes is the number to bring to 0.
- **The test that decides the timing:** declare the twelve, run `wt/engjudge-tmp/run.sh` again (6 minutes). If 90 % of the 187 return, reading is off at the switch. If fewer, switch with reading on and listed, and take it out function by function.
- **What would change my mind:** a head function that no row, builtin or lowering can state. Reading is not right there either: the engine refuses `pair(sum(v), v[1])` at `T <: Arithmetic`, the right program at floats too (log: `probe-own.log`).

## 4. 1118: a variable at a union

- **Why it fails** (log: `three-cell3-on.log`). At a union a value read at `T` has the type of one part. A type made from a value (`Dict(v[1] => 0)`, `[x]`) is then another than the check saw. Plain Julia has the same fault.
- **Rust and Swift** (source, from memory). An optional column is `Vec<Option<f64>>` or `[Double?]`: one type with its own memberships. `Option<T>` is ordered where `T` is; Swift's `Optional` is equatable where its content is (SE-0143) and has no order. A sum of an optional column is refused at the call.
- **The rule I recommend** (judgement, not run): a variable stands for one concrete type, unless the entry also passes a second reading in which each value read at `T` has a fresh type under `T`. The engine has that reading for a trait's parameter at a place. An entry that passes both takes any `T`. Any other refuses a union at the caller's line, in typed code and in a build, as `Vector{Any}` is refused (rule 18, 908). §14.2's small union stays a declared type where it is written (`Vector{Union{Missing,T}}`).
- **The CSV session.** The schema keeps `Union{Missing,Float64}`. It is no member of `FloatLike`, so numeric code refuses the column and names `dropmissing`. `Column{T}` binds `T` to the union today (`TableCore.jl:30`): count TableCore's entries under the second reading before the refusal is built.

## 5. Simplifications 2 to 5

- **3 with repair 1.** It needs 1120 decided: a "no method" at known types is a fault where every arm raises; 362 stands.
- **4 after 1:** with `isless` and `sort` declared nothing is left to read again (`sortedit.sh`). **2 last:** count which kinds of `Ask` remain; they may be Julia's edges alone.
- **5, not.** The tripwire makes a statement typed by Julia's inference, and by no rule, a "not yet" (`bounds.jl:4837`). An only check that rides on Julia's inference keeps it in every check.

## 6. What the review missed

- **Shown:** 1116 as the mechanism; repair 1's limits; the cost in the ports and comp (it counted one-line bodies); the census.
- **Shown** (code, log): rule 19's net names 321 of the 498 holes where B's precompile sees A. Its branch at known types calls the package half of `fully_typed` (`composing.jl:275`), which the deletion takes.
- **Shown** (code): after repair 1, a verdict at precompile and one in a session can differ.
- **My reading, not shown:** "none runs wrong" of 313 passes holds at the generator's types only.
- **Not looked at by either of us:** keywords, generated methods, extensions.

## The order of work

1. **Repair 1 as the one question at known types.** Test first: the same answer while an image is written and in a session, for `config`, `wide` and the three user packages. Gate n373.
2. **The report says what a pass rests on:** "fully typed, given N calls read from Julia's code", in `fully_typed(main)`, `check_fully_typed(M)` (1080) and the build's line. Test: `cond2`, `uniq`, `rank2` print it; n376.
3. **The switch, the deletion, 1117's line.** Test: stage `turn`'s conditions, n375, the holes of `override.sh` as the base.
4. **The rows of the twelve at Julia's containers,** each with its result and the argument that counts, with stage `own`; `any`, `all`, `in` in two rows. Test: `run.sh`'s 187; `census-rows.sh` still 0 within; n374 (B refused where defined); Base's own breaks.
5. **Reading off, then deleted** with the `lacks` and `read_again!`; the tail by proposed `@assume`. Test: the ports' and comp's verdicts, lines before and after, `sortedit.sh`.
6. **1118:** the second reading counted over the twelve modules, then the refusal. Test: `cell3`.
7. **The kept verdict by Julia's edges,** if questions remain.
