# Review: the six places where FT-6 found the design not holding for Base (2026-12-09)

**Asked by the main session (2026-12-09),** under the user's standing word: "Do not consider the decisions documented in the design as absolutely unmutable, if something comes up that causes you to alter them, have an Opus agent review that suggestion and make decisions yourself." The suggestions reviewed: the six findings of stage FT-6 (Base, the design's rules 21 to 23) and their proposals, and the flaky gate n70. The decision row: [the decision log](../record/decisions.md), the row "Base made fully typed in place (FT-6), the choices of building it".

**How it was done.** By one Opus agent. No further agent.
- Read: `CLAUDE.md`; [the design](../plans/2026-12-09-fully-typed-packages.md), rules 5 to 23; [compiler](../reference/compiler.md) §6.3, §6.8, §6.9, §7.1 to §7.6, §10.4 and rows C-31, C-177 to C-179; [traits](../reference/traits.md) §3.2, §3.4, §5.8 to §5.13, §9b, §10.1, §10.4, §14; [facts](../reference/facts.md) §2.2; [open issues](../open-issues.md) GT-37; the reviews of the same day ([G-6's composing claim](2026-12-09-aot-composing-goal.md), [rule 15's scope](2026-12-09-rule15-scope.md), [FT-2's findings](2026-12-09-ft2-findings.md)).
- Read the work: `experiments/implementation/ft6/README.md`, `prog/*.jl`, `logs/gates-ft6{a,d,e}.log`, `logs/n70-repeat.log`, `logs/x7-ft6c-rank.txt`; `experiments/implementation/e566/buildtime/README.md` (W-191); `experiments/implementation/gates/n70_member_threads.jl`.
- Read the code: julia `ft6` at 3a79f46749 (`wt/ft3-julia`: `base/initdefs.jl`, `base/iotrait.jl`, `base/io.jl`, `base/boot.jl`, `base/iostream.jl`, `base/stream.jl`, `base/filesystem.jl`, `src/gf.c` 7900-8000, and the diffs of f1552a5d90, c3d27e8592, 3a79f46749); TraitWorld `ft6` at 6a87511 (`src/BaseTraits.jl`, the diffs of 79302fb and 6a87511).
- Ran one small probe on a compute node (csp14c01, 2 cores, under a minute, twice): the result types of `length` at Base's ranges and of `write` and `unsafe_write` at Base's streams, on vanilla 1.13.2 and on julia `ft6` 3a79f46749. The script and its output are in §5: this review is their only home.
- Each finding says **verified** (a probe's output, a log line, a code line) or **reasoned**.

**Status.** Findings for the main session. Nothing here is in force.

## 1. Verdict

**Accept items 2, 5 and 6, item 6 widened. Accept item 4's proposal (a), with `length`'s trait moved with it. Accept item 1's diagnosis and the rule it proposes only with three conditions, the first of which W-191 makes necessary. Reject item 3's proposal and correct the claim instead. n70 is a real defect, not noise.**

| | Item | FT-6's proposal | Verdict |
|---|---|---|---|
| 1 | Rule 22's "`showerror(io, e)` in a catch and `println(x)` are fully typed with no trait" is wrong for a build | in a closed build, a place typed by an abstract type that is no set is a set by use; the error hints kept as `Callable`s | **Correct the rule's text; accept the set by use with three conditions.** (a) Only a *closed* site is a set by use: one whose every value comes from a flow the build follows; a site with any other inflow stays as today, refused. On the head, whose §7.6 still counts an unfollowed value as "every value of its type", the proposal as written would rebuild W-191's runaway at every abstract call. (b) A site saturates (past 1024 types, or at a type more complex than one already counted there) and is then refused, not truncated. (c) Measured on `csvdf` and `city_report` before it is adopted. Values the runtime makes (a `MethodError`'s candidates, `Expr.args`) are no flow at all: printed reduced in a build, a stated deviation. |
| 2 | `print(stdout, x)` of a struct fails in `write(io::IO, ::Char)` | `write(io, ::UInt8)::Int` in `IO`'s contract, flagged | **Accept, widen, and the flag is smaller than stated.** Every stream of Base already returns an `Int` from `write(io, ::UInt8)` (verified, 13 types; `Process` infers `Any` only by forwarding through `pipe_writer(io)::IO`). Core's streams and `Filesystem.File` return a `UInt` from `unsafe_write`, not from `write`. Declare the whole contract by rule 22 now; §7.5's "no result is promised" no longer holds once rule 10 checks every method where it is defined. |
| 3 | A `BigInt` range is not `HasLength` | an equation `L = lengthtype(Self)` read at each member's first use, for a membership at an abstract type | **Reject; correct rule 22's claim.** Parameters are structural so that subtyping reads no method (traits §3.2, §5.8). A parameter computed at first use leaves `Vector{Int} <: HasTLength{Int}` unknown to inference before the first use: the common case loses its fold. And it is wider than `BigInt`: `UnitRange{UInt64}`, `UnitRange{Int128}` have their element type as length (verified). These ranges break `AbstractArray`'s own interface; they stay members that fail their check at first use, as Rust leaves the wide ranges out of `ExactSizeIterator`. |
| 4 | `IntegerLike` with `oftype`, `<=`, `*`, `isless` ended 373 plain instances at the library's late load | (a) traits whose operations are Base's multi-argument functions are declared in Base's image, with their kept forms' forwarders | **Accept (a), and move `HasTLength` with `IntegerLike`.** It is ownership, not a workaround: the operations are Base's functions and the members Base's types, and only `length`'s owner can declare `length`'s signature (compiler §6.8: a declaration on a function another image holds is refused). (b) is not viable: without comparison, code at `HasLength` cannot write `i <= length(x)` or `1:length(x)`. Condition: flag row and control (a), since a kept form's method adds a match to plain calls of few-method functions (`oftype`). |
| 5 | A forwarder's further argument typed `Self` is left untyped, tying with `isless(::Any, ::Missing)` | type it by the trait | **Accept.** The forwarder's signature is the operation's declared signature, `Self` replaced by the kept forms at the receiver and by the set at every further argument. It removes the tie, and narrows what the method intersects; it does not remove item 4's ends (`Int` is an `IntegerLike`). |
| 6 | The `atexit` hooks typed by the bare `Core.Callable` count every `Callable` of the program | a place typed by an instance with free inputs counts only what is stored there | **Accept, widened to every instance of a set with inputs.** Two instances that differ only in an input share every member (every function is a member of every `Callable{A, S}`, compiler §7.4), so "shares a value" pools every signature's places, free or bound. For such a set, a place's members by use are what flows there. |
| n70 | Gate n70 (C-31's threads part) passed 3 of 8 runs with the hooks as `Core.Callable`s in Base | the hooks typed in the build's Base only; C-179 at compiler §5.5 | **A real defect: record it at §10.4 with C-31, and run the gate eight times.** The failing runs print `RESULT true false 2`: the second task returned the value of code that rests on the member whose check was in progress, the property the gate states. One build fails it 8 of 8. The fix in the build's Base hides the trigger; the window stays. |

**A pattern runs through items 1 and 6, and W-191: count a place by the values that flow there, not by its type.** W-191's runaway came from a type-keyed fallback ("every value of its type"). Item 6's waste comes from a type-keyed pooling ("a set that shares a value"). Item 1's proposal is safe exactly where it is flow-keyed. One sentence in §7.6 can state the principle for what is new (§3, item 1); for the sets that build today, W-191's open choice stays the main session's.

**A second pattern runs through items 2, 3, 4 and 5: a promise belongs in the contract of the one who owns it.** `IO`'s results (item 2) and the numeric traits (item 4) are Base's to declare. A forwarder lies within its operation's declaration (item 5). A trait's parameter is a structural fact of the membership, not a function the runtime calls (item 3).

## 2. Findings

### 1. A declaration types a call's result, not what the callee's body reaches (Major)

**What FT-6 found (verified,** `README.md`, the probes; `logs/x7-ft6c-rank.txt`).
- `errmsg.jl`: 80 errors, all at `print(io, ::AbstractString)`, from `ArgumentError.msg::AbstractString`.
- `caught_typed.jl`: 116 errors, all below `showerror(::IO, ::DomainError)`: `msg::AbstractString`, `val::Any`, the error hints' `Vector{Any}`.
- X-7 at stand-ins: 94 sites in `showerror` of Base's exceptions, 71 of them `MethodError`'s.
- X-7's ranking: of `MethodError`'s, `show_method_candidates` (8), `show_unquoted` (12), `show_list` (13). Their values are `Method.sig`, `Expr.args::Vector{Any}`, `Core.SimpleVector`s: what the runtime and lowering made, not what the program's code stored.

**Rule 22's sentence is wrong (reasoned).**
- A declaration (§7.1) types the caller's call. The caller's code then passes the check in a session.
- Rule 18 claims "0 errors" for the build. The build compiles the callee's body, Base's code, with Base's data.
- So the sentence mixes the caller's half with the callee's. The callee's half is rule 21's ("fixes where Base's own code is untyped"), which already lists "an exception caught and printed".

**What the proposal changes against today (reasoned, from compiler §7.6 and W-191's README).**
- Today a place typed by an abstract type that is no set is a *site* already. Values read from it feed sets' members by use (they flow on to a place typed by a set). A call at such a value stays dynamic, unless one method takes it; the verifier refuses it.
- The proposal makes that call branch over the types counted at its sites. So it adds code per counted type, at every abstract call the build reaches.
- That code can forget new types at sites. W-191's loop had this shape: members' code (per member) threw `BoundsError` at its own views, new arrays at `BoundsError.a`, new members. The proposal puts the same loop behind every abstract call, not only behind the sets.

**Would it reintroduce W-191's runaway? On the head, yes; with W-191's fix, it trades it for silent errors (reasoned).**
- The head's §7.6 still says: "a value whose site the build cannot follow ... counts every value of its type". W-191's fix (f0f34141a6, "counts no value") lives on `w191-prof`, not pushed and not in the references.
- With the head's rule, one unfollowed value stored at `DomainError.val` (a `foreigncall`'s `Any`, a tuple element at an unknown index) makes the site's set "every value of type `Any`": the whole program. `showerror(io, ::DomainError)` would branch over every type, and compile `show` for each.
- With W-191's fix, the site's set misses that value. The binary raises `MethodError` at the branch where the session prints. G1 allows it formally; rule 18 promises "the binary behaves as the session does", and today the build refuses such a call loudly. The proposal would turn a build error into a run-time difference.
- So: **only a closed site is a set by use.** A site that receives any value the build does not follow stays as today: the call is dynamic and the verifier lists it. No regression: those calls are refused now.

**Does it bound itself? No: a bound is needed (reasoned).**
- Per round, the counted types are finite: each instance's inferred code names finitely many types.
- Across rounds they can grow: code compiled for `T` may store `W{T}` at the same site, then `W{W{T}}`. Only the 16 rounds stop it, and §7.6 does not say what happens to a set still growing at the 16th.
- GraalVM Native Image's closed-world points-to analysis does the same counting, a type flow per field and call site, and "saturates" a flow with too many types to its declared type (a recollection, not checked against a primary source). Java's erased generics keep its types finite. Julia's are not erased.
- So a site **saturates** past 1024 types (`MAX_CLOSED_MEMBERS`), or where a counted type is more complex than a type counted there before it (inference's limit on recursion over growing types, which §7.6 already uses for named instances). A saturated site is refused and named, never truncated.

**The cost where it works (reasoned).** `BoundsError.a`'s site holds every array whose code checks bounds (W-191: through it, `Column` grew to 516 members in `city_report`'s round 1, before the fix). `showerror(io, ::BoundsError)` would compile `summary` per array type. That is code size and build time for a branch that runs at most once. The measurement must report it.

**By kind of data (reasoned).**
- **The program's own values, heterogeneous by design:** `DomainError.val`, `BoundsError.a` and `.i`, `KeyError.key`, `ArgumentError.msg`. The set by use, with the conditions. `ArgumentError.msg` then has one member, `String`, in nearly every program, with no change to Base's field.
- **Data with a type of its own:** the error hints. Typed by their signature (`Callable{Tuple{IO, E}, Nothing}` per exception type; `MethodError`'s four arguments), or bare with item 6's rule. An `IOContext`'s known properties are read with an assertion already in most of Base's printing (`get(io, :compact, false)::Bool`); `:typeinfo` is a `Type`. Rule 22's declared accessors type the rest.
- **Values the runtime or lowering made:** a `MethodError`'s candidates walk the method table; `show_unquoted` prints `Expr.args`. No flow of the program's code reaches them, so no site is closed. A trimmed program has no method table to walk as the session does. The build's Base prints a `MethodError` without its candidates, as it prints an uncaught error through `showerror_nostdio`. A deviation of "the binary prints what the session prints", stated, with its own row.

**Proposals.**
- Rule 22's sentence and rule 21's list (§3).
- Compiler §7.6: the set by use, closed sites only, saturation (§3).
- An experiment row before the run: `caught_typed.jl`, `errmsg.jl`, `csvdf` and `city_report` with the rule, by the round report of W-191 (`rounds.py`) extended per site: types per site, sites closed and not, saturated sites, rounds to the fixpoint, instances, the object step's time. Baseline: the head's build (the calls refused) and vanilla `juliac --trim` (which refuses them too). Would change the design: `city_report` does not reach a fixpoint within 16 rounds, or the object step grows by more than the share the error path is of the program.
- The order: the typed data first (the hints, the accessors), then the rule, since the rule needs W-191's open choice settled.

### 2. `IO`'s `Any` results: declare the contract (Major)

**What FT-6 found (verified,** `probe-ft6a.log`): `write(io::IO, c::Char)` (`base/io.jl:889-896`) sums `write(io, u % UInt8)`; at a stream typed `IO` each is `Any` (the contract's result), so `n += …` is a call at `Any`. Every `print(stdout, x)` of a struct reaches it.

**The flag premise is wrong for `write` (verified,** §5). On vanilla 1.13.2 and on `ft6`, `write(::T, ::UInt8)` infers `Int64` for `IOStream`, `IOBuffer`, `TTY`, `PipeEndpoint`, `CoreSTDOUT`, `DevNull`, `Filesystem.File`, `IOContext{IOStream}`, `BufferStream`, `SecretBuffer`, `AnnotatedIOBuffer`. `Process` infers `Any`: it forwards through `pipe_writer(io)::IO` (`base/io.jl:469`), a value typed `IO`. Core's `write(io::IO, x::UInt8)` returns `1` (`base/boot.jl:884`). The `UInt` is `unsafe_write`'s: `CoreSTDOUT` and `Filesystem.File` (`base/boot.jl:880`, `base/filesystem.jl:233-239`).
- So `write(io::IO, ::UInt8)::Int` changes no result of Base's methods. It is still a change to Base, flagged: rule 10 reports a package's stream that returns another type, and a fully typed caller asserts.

**Why §7.5's reason no longer holds (reasoned).** §7.5 and traits §3.4 say "no result is promised: members join by their declared supertype, before their methods exist, and no check reaches them". Rule 22 adds the check that reaches them: every method is checked against the declaration where it is defined (rule 10), and a fully typed caller asserts where a plain package's method may break it. That is the same position as `show(io, x)::Nothing`.

**Better than the one declaration (reasoned).** Declare `IO`'s contract by rule 22, each operation at the result Base's methods infer, checked by FT-0's `declcount.jl` before the build as B5's were. For example `write(io::IO, ::UInt8)::Int` and `read(io::IO, ::Type{UInt8})::UInt8`. `unsafe_write` is `Union{Int, UInt}` honestly (a union of two concrete types is a declared type, traits §14.2), or `Int` after a separate, flagged change of Core's and `File`'s two methods. `get(io, key, default)` stays `Any`: a property's value, typed by its accessor.
- The alternative of a build-only rule (an operation whose declared result is `Any` returns the join of its branches) is worse: a session's fully typed code at an erased `IO` stays `Any`, and the join changes with each round's members.
- Rule 23's `IO` as a trait (the types that relate calls) stays for later; this takes only its results.

### 3. A membership's parameter cannot be computed at first use (Major)

**What the proposal would do (reasoned, from traits §3.2, §5.8, §5.10; compiler §4.8, §10.4).**
- Today a family states an equation's parameter as a type expression, "never with function calls"; each member's check compares the equation's value with it. Subtyping at the membership is answered from the entry, with no method read, and inference folds it.
- With `L = lengthtype(Self)` computed at the member's first use, `S <: HasTLength{Int}` for a subtype `S` of `AbstractArray` has no answer before the first use. Inference cannot call `lengthtype` (§10.4: "inference never calls it"), and the runtime's subtyping cannot call a Julia function. So every call at a method typed `HasTLength{Int}` with a `Vector{Int}` would be left to dispatch until the first use, and in a package image always. The common case pays for the rare one.
- And a membership would rest on `lengthtype`'s methods: a method definition would begin or end a membership instance, which the design excludes everywhere (compiler §7.4: "a method definition begins or ends no membership").

**The finding is wider than `BigInt` (verified,** §5). `length` returns `UInt64` at `UnitRange{UInt64}`, `Int128` at `UnitRange{Int128}`, `BigInt` at `UnitRange{BigInt}`, `StepRange{BigInt, BigInt}` and `OneTo{BigInt}`; `Int64` at `UnitRange{Int8}`, `UnitRange{UInt8}`, `StepRange{Char, Int64}`. The same on vanilla 1.13.2.

**These ranges break `AbstractArray`'s own interface (reasoned).** Their `size` and `axes` are not `Int`s. Rust leaves `Range<u64>`, `Range<i64>` and the 128-bit ranges out of `ExactSizeIterator` (a recollection, not checked against a primary source): those types are simply no members.

**The alternative, a membership by specificity, does not fit either (reasoned).** A membership at `UnitRange{T} where T <: Union{UInt64, Int128, UInt128, BigInt}` at `HasTLength{T}`, more specific than `AbstractArray`'s, would choose by type, with no method read. But the same range reaches `HasTLength{Int}` through `AbstractVector`'s `Indexable{T} <: HasTLength{Int}`: a second instance, refused by §3.2. It would need memberships that override supertrait paths too, and an invalidation when a later, more specific membership changes an answer. Recorded as an alternative, not proposed.

**Proposals.**
- Rule 22's `length`: "so it serves every member, a type whose length is a `BigInt` included". Base's ranges of wide integers are members of `HasTLength{Int}` through `AbstractArray`, and their check fails at first use (`ImplementError`): they are no `HasLength`.
- Traits §10.1: the same sentence, and a test in `basetraits.jl` that `UInt(1):UInt(3)` used at `HasLength` raises the check's error.
- [Alternatives](../design/alternatives.md): the parameter computed at first use, and the membership by specificity, each with the reason above.

### 4. The numeric traits are Base's (Major)

**What FT-6 found (verified,** `README.md`, GT-37). With `oftype`, `<=`, `*` and `isless`, the library's late load ended 373 plain instances (447 log entries from `oftype`). Without them, 0.

**Why (a) is principled (reasoned).**
- The trait's operations are Base's functions; its members, `Signed` and `Unsigned`, Base's types. A library that declares it adds methods of Base's functions at the kept forms. By Lemma O such a library is a stakeholder of every plain call of those functions at an abstract argument: its load ends them, as a plain package that defines `Base.oftype(::MyType, ::Int)` would.
- Base's own methods in its image end none of Base's code: they exist before any code is compiled against the method table.
- The same argument made rule 21: Base's functions are every package's extension points.
- **`length` needs it anyway.** Rule 22 settles `length` as `HasTLength`'s operation. A declared signature of Base's `length` can only be written in Base's image (compiler §6.8: "a declaration on a function another image holds is refused"). So `HasTLength` and its bound `IntegerLike` belong in Base with `Equatable` and `BoolLike`.

**Why (b) is not viable (reasoned,** `src/BaseTraits.jl` at 6a87511). Without comparison, code at `HasLength` cannot write `i <= length(x)`, `1:length(x)` or a loop to the length. The test had to turn `length(x) < oftype(length(x), 3)` into `Int(length(x)) < 3`, which throws away the length type. Rule 22's settled form of `length` would serve only `+`.

**Conditions.**
- **Flag row before it is built** (CLAUDE.md): new methods of Base's `oftype`, `isless`, `<=`, `*` at the kept forms. A function with few methods (`oftype`) may pass `max_methods` at a plain call with an abstract argument and change a plain result. Control (a) on the build decides: 0 changed results, or the operation is written with a call shape plain code does not make at `Any`.
- **The operations are those generic code writes** (`<`, `isless`, `*`, conversion from an `Int`), not those that end least.
- **What stays for packages:** a package's own numeric trait over Base's functions meets the same ends at its load. That is plain Julia's cost of a package that adds methods to Base's functions for its types, not the design's. Item 5 narrows it. GT-37 keeps that remainder.

### 5. A forwarder's further `Self` argument is typed by the set (Minor)

**What FT-6 found (verified,** `test/basetraits.jl` at b9886ad). `isless(a::IntegerLike, b::Self)`'s forwarder takes `b` untyped, and ties with Base's `isless(::Any, ::Missing)` at a kept form and `missing`.

**Why the trait is the right type (reasoned).**
- Rule 10: a method lies within its declared signature. At a kept form, `Self` is the held object's type, which the forwarder does not know; the set is its tightest static bound.
- With `b::IntegerLike`, `Missing` is outside: no tie. The method intersects fewer plain calls (none with a `String` or `Missing` second argument). It still intersects `isless(::Any, ::Int)`: item 4 stays.
- At a box of an `Int` and a `b::Int8` the member's own method answers (Base promotes) or raises `MethodError`: G1. Rust excludes such a method from `dyn` (object safety: `Self` only in the receiver); Swift's `any Equatable` must be opened first. The design allows it, with the member's answer at run time. Traits §4.4 should say so.

**Proposal.** Compiler §6.3 and lowering §2: "A kept form's forwarding method of an operation has the operation's declared signature, `Self` replaced by the kept forms at the receiver and by the set instance at each further argument."

### 6. A set with inputs: members by use are what flows to the place (Major)

**What FT-6 found (verified,** `README.md`, `m-builds-ft6c.log`). With the hooks in a `Vector{Core.Callable}`, the ODE program's `PartialFn`s were counted as hooks: 4 errors at `hasmethod(f, (Cint,))`.

**Why "free inputs" is too narrow (reasoned,** compiler §7.4, §7.6).
- §7.6 counts at a set instance `X` what reaches "a place whose type is a set that shares a value with `X`".
- Every function is a member of every `Callable{A, S}`. So two instances that differ in an input always share values: `Callable{Tuple{Cint}, Nothing}` pools with `Callable{Tuple{Vector{Float64}}, Float64}` as much as bare `Callable` does. Typing the hooks by their signature would not have helped.
- For a set without inputs, two instances share a value only where one is a subset of the other or they meet at an intersection: the pooling follows what the code can pass. For inputs it follows nothing.
- §7.6 already says the same one level down: "A place typed by a type that merely is a member makes no member by itself."

**Proposal.** Compiler §7.6, under "Members by use": "**For a set with inputs** (`Callable`'s `A` and `S`, an `@input`), a place's members by use are what flows there: the types forgotten at it, and the members of places whose values the code passes on to it. Instances that differ in an input share members without sharing values, so none passes members to another. The bare instance, every input free, holds what is stored there."
- A value whose flow the build does not follow into such a place is not counted (C-86 names the consequence). The rule adds no new kind of miss; it removes a kind of pooling.
- With it, Base can keep its hooks as `Core.Callable`s in the session too, once n70's defect is fixed: one Base for the check and the build ([open issue 181](../open-issues.md#4-design)).

### n70. A second task ran code resting on a check in progress (Major)

**The evidence (verified).**
- `logs/gates-ft6a.log:120` and `logs/gates-ft6d.log:105`: "closures, 3 threads: the second task, reaching the code while the check runs, raises it too: RESULT true false 2". The second task returned 2, the value of `use70(W70(1.0))` with the member assumed to pass. That is the property C-31 promises and the gate states.
- `logs/n70-repeat.log`: the hooks as `Core.Callable`s in Base, 3 of 8; the same without `declared.jl`, **0 of 8**; with next's `initdefs.jl`, 8 of 8; with a `Callable` membership used first in the gate's prelude, 8 of 8.
- A slow or loaded node would make every build flaky alike. One build failing every run, and the outcome following what Base does at startup, is an order a run reaches, not noise.

**Where the window is (reasoned; not probed: the failing build is gone from the tree).**
- The value 2 is a constant. The closure's body has a constant argument and a body inference can fold.
- C-31's own row names two paths that run code without waiting: code run inside inference (concrete evaluation of a user's function), and code run while the task holds a runtime lock (`member_may_wait`, `src/gf.c:7978`). The first fits: inference evaluates `use70(W70(1.0))` at the member whose check is in progress, inside inference, where no task waits.
- What Base's startup does with `Callable` memberships would then change only whether the closure is inferred while the check runs.
- **The probe that decides it:** on a build at f1552a5d90 without `declared.jl` (0 of 8), the closures case with the argument hidden from inference, `W70(Base.inferencebarrier(1.0))`. 8 of 8 confirms concrete evaluation; else log `member_may_wait`'s reason at the second task's entry.

**The fix at the rule, if confirmed (reasoned).** Inference does not evaluate, nor fold through, a call whose result rests on a member it notes for the queue: a noted member, its answer not kept as passed, makes the call's effects not consistent, as a set given as a constant does (`concrete_eval_eligible`, FT-2's review, item 1). It is the same pattern as compiler §4.8's "code run by the compiler records nothing for the questions it asks", for a member's check.

**Proposals.**
- C-179 belongs to §10.4 (the member hook), not §5.5. Its text: "Code that rests on a member whose check is in progress ran on a second task (gate n70, closures at 3 threads, `RESULT true false 2`), reproduced 0 of 8 on julia f1552a5d90 without `declared.jl`. Suspected: concrete evaluation in inference, which C-31 lets run without waiting." Or C-31's text widened with the case.
- **A failure names a pattern:** a gate of a race run once passes a 3-of-8 defect most of the time. The thread gates (n24, n70) run eight times in the stage gates; `n70-repeat` becomes a standing script with a README.
- Typing the hooks in the build's Base only is a fine unblocker. It is not the fix, and should not be read as one.

## 3. What the design and the references should say

**The design** ([the plan](../plans/2026-12-09-fully-typed-packages.md)).
- Rule 21, the fixes, a bullet: "**The data Base's printing reads:** exceptions' payloads, an `IOContext`'s properties, the error hints. Typed where they have a type (the hints by their signature, a property by its declared accessor); counted by use in a build where every value at the place is the program's ([compiler §7.6](../reference/compiler.md#76-a-closed-build)); printed reduced where the runtime made them (a `MethodError`'s candidates)."
- Rule 22, the last bullet of its first part: "So code at a set may call them (rule 13), and `show(stdout, x)`, `showerror(io, e)` in a `catch` and `println(x)` are typed in the caller, with no trait. That they build is Base's part: a declaration types a call's result, not what the callee's body reaches (rule 21)."
- Rule 22, `length`: "… so it serves every member, a type whose length is a `BigInt` included. … Base's ranges of wide integers (`UInt64`, `Int128`, `UInt128`, `BigInt`) have their element type as length and break `AbstractArray`'s interface: they are members of `HasTLength{Int}` through `AbstractArray`, and their check fails at first use. `HasTLength` and `IntegerLike` are Base's: only `length`'s owner declares its signature."
- Rule 23, a bullet: "**`IO`'s operations are declared now** (rule 22): `write(io::IO, ::UInt8)::Int`, `read(io::IO, ::Type{UInt8})::UInt8`, …, each the result Base's streams return today. What relates them waits for `IO` as a trait."
- Rule 23, a bullet: "**A trait whose operations are Base's multi-argument functions over Base's types is Base's:** declared in its image with its kept forms' forwarders, so no package's load adds a method to Base's functions at it (GT-37)."

**Compiler §7.6.**
- After "Members by use", a bullet: "**A place typed by an abstract type that is no set is a set by use where it is closed:** every value stored at its sites comes from a flow the build follows. A call at a value read from it branches over the types counted at its sites, each branch the call at the type; past them it raises `MethodError`; the result is the join of the branches'. A site that receives a value the build does not follow (a builtin's result it does not name, a foreign call's, a value the runtime made) is no set by use: a call at its values stays dynamic, and the verifier lists it. A site saturates past 1024 types, or where a counted type is more complex than one counted there before it: the call stays dynamic, and the verifier names the site."
- In "Members by use", the sentence for sets with inputs (item 6).
- "At most 16 rounds" gets its end: "A set or site still growing after the last round is saturated: the calls at it stay dynamic, and the verifier names it."

**Compiler §7.5 and traits §3.4, §9b.** "No result is promised: …" becomes: "Each operation has a declared signature (Base's, [traits §10.4](../reference/traits.md#104-bases-declared-signatures)): every method is checked against it where it is defined, and a fully typed caller asserts it." C-178 closes with it.

**Compiler §6.3, lowering §2, traits §4.4.** The forwarder's signature (item 5), and that at a kept form a further `Self` argument is any member, answered by the member's method at run time.

**Traits §10.1, §10.4.** `HasTLength` and `IntegerLike` move to Base's list with `Equatable` and `BoolLike`; the wide ranges' sentence; `IntegerLike`'s contract with comparison and multiplication again once control (a) passes.

**Compiler §10.4 and its rows.** C-179 moved there (n70).

**Elsewhere.**
- [Alternatives](../design/alternatives.md): item 3's two alternatives; item 2's build-only join; item 1's set by use at every site (open sites included), with W-191's runaway as the reason.
- [Open issues](../open-issues.md): GT-37 keeps only the packages' remainder (item 4); a tension for item 1's reduced `MethodError` (G-6 against G1's "the binary prints what the session prints"); C-177 names the plan.
- Flag rows before the builds of items 2 and 4.

## 4. What the main session should decide

1. Whether W-191's fallback for sets becomes "no value" (its f4) or something stricter. Item 1's rule does not wait for it, since it asks for closed sites only, but the two must be stated together in §7.6.
2. Whether `unsafe_write` is declared `Union{Int, UInt}` or Core's and `File`'s methods are changed to return `Int` (a separate flag).
3. Whether item 1's rule is built before item 1's typed data. This review proposes the typed data first.

## 5. The probe

On a compute node (`tools-local/onnode.sh -c 2`, csp14c01), the same script on vanilla 1.13.2 (`julia-vanilla`) and on julia `ft6` 3a79f46749 (`wt/ft3-julia`), passed with `-e`:

```julia
println(VERSION)
for r in (1:3, Int8(1):Int8(3), UInt8(1):UInt8(3), Int128(1):Int128(3), big(1):big(3), big(1):big(2):big(9), 1.0:2.0, Base.OneTo(big(3)), 'a':'c', UInt(1):UInt(3))
    println(rpad(string(typeof(r)), 50), typeof(length(r)))
end
using InteractiveUtils
for T in (IOStream, IOBuffer, Base.TTY, Base.PipeEndpoint, Core.CoreSTDOUT, Base.DevNull, Base.Filesystem.File, IOContext{IOStream}, Base.BufferStream, Base.SecretBuffer, Base.AnnotatedIOBuffer, Base.Process)
    rt = try Base.return_types(write, (T, UInt8)) catch e; e end
    ru = try Base.return_types(unsafe_write, (T, Ptr{UInt8}, UInt)) catch e; e end
    println(rpad(string(T), 40), " write(::UInt8): ", rt, "  unsafe_write: ", ru)
end
```

The output on `ft6` (vanilla's is the same, line for line):

```
1.13.2
UnitRange{Int64}                                  Int64
UnitRange{Int8}                                   Int64
UnitRange{UInt8}                                  Int64
UnitRange{Int128}                                 Int128
UnitRange{BigInt}                                 BigInt
StepRange{BigInt, BigInt}                         BigInt
StepRangeLen{Float64, Base.TwicePrecision{Float64}, Base.TwicePrecision{Float64}, Int64}Int64
Base.OneTo{BigInt}                                BigInt
StepRange{Char, Int64}                            Int64
UnitRange{UInt64}                                 UInt64
IOStream                                 write(::UInt8): Any[Int64]  unsafe_write: Any[Int64]
IOBuffer                                 write(::UInt8): Any[Int64]  unsafe_write: Any[Int64]
Base.TTY                                 write(::UInt8): Any[Int64]  unsafe_write: Any[Int64]
Base.PipeEndpoint                        write(::UInt8): Any[Int64]  unsafe_write: Any[Int64]
Core.CoreSTDOUT                          write(::UInt8): Any[Int64]  unsafe_write: Any[UInt64]
Base.DevNull                             write(::UInt8): Any[Int64]  unsafe_write: Any[Int64]
Base.Filesystem.File                     write(::UInt8): Any[Int64]  unsafe_write: Any[UInt64]
IOContext{IOStream}                      write(::UInt8): Any[Int64]  unsafe_write: Any[Int64]
Base.BufferStream                        write(::UInt8): Any[Int64]  unsafe_write: Any[Int64]
Base.SecretBuffer                        write(::UInt8): Any[Int64]  unsafe_write: Any[Int64]
Base.AnnotatedIOBuffer                   write(::UInt8): Any[Int64]  unsafe_write: Any[Int64]
Base.Process                             write(::UInt8): Any[Any]  unsafe_write: Any[Union{Int64, UInt64}]
```

One run each, counts of types, no timings.
