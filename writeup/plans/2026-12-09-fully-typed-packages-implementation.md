# Fully typed packages: an implementation plan

**Status:** adopted (2026-12-09), being implemented (W-192), the decisions of its §8.3 taken. **Built:** FT-0 (the audit tool, `experiments/implementation/ft-audit/`; E-569, E-570); FT-1 (the check's two defects; julia `next` 149c716950, TraitWorld 7ab1a4b; gates `n79`, `n80`; rule 15's severity under review); FT-2 (the opaque stand-in and the surface report; julia `next` 579db69f00, TraitWorld 01be0c8; gate `n82_opaque_stand_in`); FT-3 (declared signatures; julia `next` 15699b8f62, TraitWorld 1cf9f47; gate `n81_declared_signature`). FT-1b (rule 15 by owner; julia `next` 93c66a534b, TraitWorld 46aef12; E-571); FT-6, its first part (Base's fixes, declarations, `HasTLength`; julia `next` 3a79f46749, TraitWorld 6a87511; gates `n86`, `n87`; E-572; C-177, C-178 open). **Under way:** FT-4. A plan for [the design](2026-12-09-fully-typed-packages.md). Not normative: the references are, as each stage lands.

**Asked by the user (2026-12-09):** "send out a Fable agent to make a detailed implementation plan for the design note of today."

**How it was done.** By one Fable agent, directed by the main session. No further agent.
- Read: the design note; [open issue 273](../open-issues.md#4-design), 269, 271, 272; [the goals](../goals.md) (G-6); [the review](../reviews/2026-12-09-aot-composing-goal.md) with its addendum; the decision rows of 2026-12-09 ([the decision log](../record/decisions.md) §18); [traits](../reference/traits.md) §5.10, §7.3 to §7.9, §9 to §10, §12 to §16; [facts](../reference/facts.md) §1 to §3; [compiler](../reference/compiler.md) §2.7, §6.7, §6.8, §7.4 to §7.6, §10 and its Deviations; [the context](../record/context.md) and [the playbook](../record/playbook.md).
- Read the code: `TraitWorld/src/` (`fullytyped.jl`, `atbox.jl`, `classify.jl`, `implement.jl`, `ownership.jl`, `scope.jl`, `strict.jl`, `ahead.jl`, `build.jl`, `BaseTraits.jl`, `TraitWorld.jl`); `julia-next/Compiler/src/` (`typeinfer.jl`, `verifytrim.jl`, `abstractinterpretation.jl`, `types.jl`, `facts.jl`, `ssair/inlining.jl`); `julia-next/src/` (`gf.c`, `method.c`, `module.c`, `datatype.c`, `julia.h`); `julia-next/base/` (`iotrait.jl`, `show.jl`).
- Ran four small probes on compute nodes (§10): single runs, minutes each. Nothing was changed.
- Each claim about code names a file and a line. Each statement about what the plan would build is a proposal.

---

## 1. The plan in one page

**One new check carries most of the rules: the package check.** It is the closed build's own check ([compiler §2.7](../reference/compiler.md#27-fully-typed-mode), `closed_check`), run on each entry of a module at its declared signature, with the rules that are a program's property switched off (§3.1). The design's rule 4 says so already: the check at a signature "is how rule 9 is checked".

**Three new pieces of mechanism:**
- **An opaque stand-in** for a `where` variable no trait bounds (rule 7), in place of today's `Float64`, `Int`, `Symbol`, `String` (`TraitWorld/src/atbox.jl:36`).
- **Declared signatures on a function** (rules 5, 10, 22): stored on the function's type name, read by inference, checked where a method is defined.
- **A boundary pass** (rules 13, 14): at each call that takes a value the check does not know the type of, the callee is an operation, a declared function, an owner-only function or a builtin.

**The stages** (§4), each with a gate:

| Stage | What | Where | Needs |
|---|---|---|---|
| FT-0 | The audit tool and the registry rows | `experiments/` | nothing |
| FT-1 | The check's two defects (rules 15, 16) | compiler, library | nothing |
| FT-2 | The opaque stand-in; the surface rules (5, 6, 8, 12) as a report | library | FT-1 |
| FT-3 | Declared signatures: storage, `@declare`, the check of a method (rule 10), the caller's typing and assertion (rule 22) | runtime, compiler, library | nothing |
| FT-4 | The package check and the boundary pass (rules 1, 2, 7, 9, 13, 14); `@enforce_fully_typed @trait_module` refuses | compiler, library | FT-1 to FT-3 |
| FT-5 | The second net (rule 19) and the ambiguity report between packages (rule 17) | library | FT-4 |
| FT-6 | Base (rules 21 to 23): fixes, declarations, the traits that relate calls | Base, library | FT-3; FT-0's tool |
| FT-7 | The porting path (rule 20) on Tables' `ColumnCore`; TraitTables follows | forks, demonstrators | FT-4; FT-6's first tier |
| FT-8 | The claim's gate (rule 18), the table past the bounds (rule 24), a gate per bound (rule 25), the evidence of the design's §3 | compiler, `experiments/` | all |

**What the probes found** (§10; each needs its registry row and a run of its own before it is evidence):
- **A "no method" is not in the verifier's list at all.** The optimizer turns a call no method takes into `Core.throw_methoderror` (`Compiler/src/ssair/inlining.jl:751`), a builtin the verifier does not ask about (`verifytrim.jl:270-288`). So rule 15 is a scan for that builtin. Read by "no method applies at the types the statement knows", it names the review's cases and nothing else in three programs that pass: 0 in a hello program, 0 of 5 in TraitTables' table program, 2 of 9 with a column of a `Real` that has no `Float64` method.
- **A singleton stand-in is unsound:** `x === y` folds to `true` at `struct O end`, and does not at a `mutable struct`. The stand-in is mutable.
- **Base's containers pass at a stand-in already,** by Julia's own inference: 40 of 40 container, tuple, `Dict`, `Set`, `==`, `hash` cases have 0 refusals. Declarations there buy stability (rule 14), not typing.
- **Base's default `show` fails at every struct:** `show`, `print`, `string`, `repr` at a struct with no `show` of its own have 4 refusals each, in `_show_default` (`base/show.jl:505-512`: it reads each field as `Any` on purpose).
- **The session's sense cannot be the package check today:** `push!(::Vector{Float64}, ::Float64)` and `setindex!(::Dict{String, Int}, …)` are fully typed when closed and not in a session, by sites inside Base.
- **Base breaks three of the design's proposed declarations itself:** `==(a, b)::Bool` (`==(::Missing, ::Any)` returns `Missing`), `length(x)::Int` (`length(::Base.OneTo{Int128})`), `string(x)::String` (`string(::AbstractString)` returns its argument).

**The main risks** (§8): the size of Base's part, which no stage bounds; the cost of the package check at precompile and at each edit; rule 7's soundness where code tests a variable's type; rule 10's meaning for a plain package's method at an abstract signature; numeric code, which needs a trait that is not designed.

---

## 2. What exists, and what each rule adds

| Piece | Exists | Where |
|---|---|---|
| The check at a signature (rule 4) | `fully_typed(f, argtypes)`: the closed build's check, run in a session, with a walk by the facts rule for root causes | `TraitWorld/src/fullytyped.jl:60-79`, `:98-169`; `Compiler/src/typeinfer.jl:2451-2542` |
| The check kept between calls | one `ClosedCheck` per entry signature and build Base | `fullytyped.jl:82`, `:107`; `Compiler/src/types.jl:413-425` |
| A method read at the box when it is defined | `check_at_box`, under the option `bounded`; it reads faults only at a value at the box | `atbox.jl:294-379`; `classify.jl:421-458` |
| Stand-ins for a free variable | `Float64`, `Int`, `Symbol`, `String` | `atbox.jl:36-51`, `:63-137` |
| A method waits for names, then for its module's end | `_PENDING_BOUNDED`, `_end_pending_bounded`, the module-end hook | `classify.jl:419`, `:461-470`; `implement.jl:637` |
| A hook at each known call of an inference | `DefinitionCheckInterpreter`, the library's `_record_use!` and `_in_contract` | `Compiler/src/types.jl:574-591`; `abstractinterpretation.jl:4222`; `classify.jl:98-192` |
| A declared result that inference reads | an operation's entry on the set's type name; a method's `f(…)::RT` | `src/julia.h:593-596`; `abstractinterpretation.jl:152-209`; `src/method.c:1152-1162` |
| A declared result asserted at the call | the dynamic call, then `typeassert` | `Compiler/src/ssair/inlining.jl:2024-2031` |
| A contract on a type of Base's | `IO`'s nine operations, each `Any` | `base/iotrait.jl:10-29` |
| A method refused where it is defined | the definition hook, before the method enters the table | `implement.jl:484-509`; [compiler §10.1](../reference/compiler.md#101-definition-and-image-hooks) |
| A method not yet in the table, inferred | `_infer_new_method` | `implement.jl:602` |
| Owner-only functions, pirates, `no_pirates` | the module option, the binding's flag, the check | `Compiler/src/facts.jl:42-64`; `ownership.jl:316-325`, `:389-399` |
| The modes as module options | bits 16 (warn) and 32 (enforce); a method in a mode is compiled by facts and starts with a check where it has a fault | `src/module.c:826-846`; `fullytyped.jl:661-710`; `scope.jl:13-36` |
| Code compiled where behaviour is added | at `@implement X S` in a precompile: each method at `X` with one trait argument, at `S` | `ahead.jl:26-48`, `:69-107` |
| An ambiguity reported at a membership | the warning at the declaration; under strict mode an error, and a report at an image's load | [traits §6.3](../reference/traits.md#63-ambiguity); `strict.jl:540-557` |

What is missing, by rule:
- **Rules 5, 10, 22:** no declared signature on a function that is no operation. `Method.declared_result` binds one method and "does not claim to cover every member" ([compiler §6.8](../reference/compiler.md#68-a-declared-result-on-method)); its bit `declared_covers` has no reader (`src/gf.c:2835-2837`).
- **Rule 7:** the stand-ins are common concrete types, so the check is a sample (the review's P2).
- **Rule 9:** only methods with a trait argument are read (`atbox.jl:436-448`), and only for faults at the box's value. No check that the instance is fully typed.
- **Rule 13, 14:** `_in_contract` accepts a call where "every method the call reaches takes it as a trait" (`classify.jl:140-159`): a member's owner may add a method later (the review's P3).
- **Rule 15:** a "no method" is in no list (§1).
- **Rule 16:** an operation at a set with no member is a "no method" fact (`abstractinterpretation.jl:919-920`, `:1372`), so the code after it is dead in the check (the review's P1).
- **Rules 17, 19:** for memberships only.

---

## 3. The mechanisms

### 3.1 The package check (rules 4, 9, 15, 16)

**Two modes of one check.** `closed_check(mis, world, overlay; keep)` gets an option `package`.

| The closed rule ([compiler §7.6](../reference/compiler.md#76-a-closed-build)) | Program mode (today's; rules 4, 18, 19) | Package mode (rule 9) |
|---|---|---|
| A set's members are final | yes: a split over the members by use | no: an operation's call, and a declared function's, at a set's value has the declared result, unsplit |
| An operation at a set with no member raises | yes | no (rule 16) |
| An answer that rests on the absence of a membership folds | yes | no |
| A call at an abstract type that one method takes runs it | yes | only at an owner-only function (§3.4) |
| A join keeps its union within 64; a call is compiled at its own argument types; `@nospecializeinfer`; an invoke's code under its own policy | yes | yes |
| A "no method" at the types known is a failure (rule 15) | yes | yes |

- **Why the split.** The first four rows are a program's properties: another package's membership or method changes the answer. The fifth is the compiler's: no package changes it. Rule 25 names that difference.
- **Why not the session's sense.** The review proposed it (its finding 2). Probe C: `push!(::Vector{Float64}, ::Float64)` has one session site (`array.jl:1186`), `setindex!(::Dict{String, Int}, …)` five (`convert(::Type, …)` after `fieldtype(…)`, at `Base_compiler.jl:65`). Both are fully typed when closed. In the product setting Base's code is compiled plainly, and "an owner-only function compiled plainly makes no call a fact by its ownership" ([facts §3](../reference/facts.md#3-fact-signatures)). So the session's sense refuses every package that pushes to a vector, until Base is rewritten. Package mode keeps the closed rules that make Base's code resolve, and reads ownership whatever the policy: who may add a method does not depend on how the callee is compiled.

**In the compiler.**
- `ClosedCheck` (`Compiler/src/types.jl:413-425`) gets `package::Bool` and `hook::Any`.
- `closed_no_member` (`abstractinterpretation.jl:919`; called at `:1163`, `:1372`, `:4558`): not taken in package mode.
- An operation's call at a set's value in package mode: the unsplit result, `DeclaredResultInfo(drt)`, as `:1358` returns where no split applies. A narrower join of today's members would pass code that a later member breaks.
- The statement the inliner makes for it (`handle_declared_result!`, `ssair/inlining.jl:2024-2031`) carries a statement flag (beside `IR_FLAG_TRUSTED_*`, `optimize.jl:61-63`). The verifier, in package mode, takes a flagged call as resolved: a build branches over the members there.
- The folds on a membership's absence (`closed_build(interp)` at `tfuncs.jl:3298` and `:3340`; [compiler §4.8](../reference/compiler.md#48-negatives-fold-with-an-edge-positives-through-entries)) read a second predicate, `closed_program(interp)`. `closed_build` has about 30 uses in five files (`abstractinterpretation.jl`, `tfuncs.jl`, `ssair/inlining.jl`, `cicache.jl`, `facts.jl`); each is put in one of the table's two classes.
- **Rule 15, in the verifier** (`verify_codeinstance!`, `verifytrim.jl:291-457`): a call of `Core.throw_methoderror(f, args…)` where no method applies at `Tuple{typeof(f), argtypes…}` is listed as an error of its own kind, "no method". Where a method applies at those types, the statement is the rest of a split (a union's other member, a value the build did not count) and is no fault. `atbox.jl:221-226`, `:339-345` reads the same way for a value at the box. An ambiguity is the same statement.
- The downgrade at `verifytrim.jl:406-409` (a dynamic call that only throws is a warning) stays: it is not where a "no method" lands.

**In the library.**
- `FullyTypedReport` (`fullytyped.jl:29-39`) gets `nomethods::Vector{RuntimeSite}`; `isfullytyped` is false where it is not empty. `_build_sites` (`:98-169`) fills it from the new kind. So `fully_typed(main, …)` and `make_executable` (`build.jl:299-304`) refuse a program that can only throw: the review's finding 3.
- **The entries of a module** (`check_signature(m)`, from `box_signature`, `atbox.jl:63-137`): each method's signature with the box at a trait argument, a stand-in at an open variable (§3.2), concrete types as written. The entries are:
  - the methods of the module's exported and `public` functions;
  - its methods of other packages' functions (`Base.show(::IO, ::MyType)`);
  - the methods that serve an operation for its members, at the member's pattern (a family's variables at stand-ins: the review's P6);
  - the constructors of its exported types;
  - a keyword method's body, as `atbox.jl:440-441` reads it.
  - An internal function is not an entry: it is owner-only, and is checked through its callers at the types they pass.
- **When.** One `closed_check` over all entries, at the module's end (the module-end hook, `implement.jl:637`; it runs for a package while its image is written). The check takes a vector of instances and shares its inference among them.
  - At a definition the cheap rules run (5, 6, 8, 10, 12: no inference but rule 10's one method).
  - A method defined after its module's end (an edit) is checked alone, with the module's kept check.
  - *Why not at each definition:* the build's check takes 2 to 5 s for a small program ([GT-16](../open-issues.md#gt-16-fully-typed-mode-raises-exactly-where-a-build-refuses-or-fully-typed-code-pays-nothing)). The design says "checked … when it is defined"; rule 1 allows "at the method's definition, the package's load or the build". This plan reads "defined" as "before the package's image is written". It is a choice to record as mine.
- **What happens to the run-time check of the modes.** It stays. A method in a mode whose code has a fault starts with a check ([compiler §2.7](../reference/compiler.md#27-fully-typed-mode)). Code that passed the package check has no fault at an instance reached from a declared signature. An instance compiled per member type is outside the package check: the run-time check and the program's check are its net, the program's half of rule 18.

**The argument that the verdict composes** (reasoned; a proof belongs in [the proofs](../design/proofs.md), FT-8). In a checked instance every call is one of:
- at concrete types: only a stakeholder or a pirate changes it (Lemma O); a fully typed module refuses pirates (rule 12), and each stakeholder is a package the module depends on;
- at a value known by a set, a box's object or a stand-in: to an operation, a declared function, an owner-only function or a builtin (§3.4). A member's method of the first two is checked against the declared result where it is defined; the third has no method but its owner's.
- So an instance at a member differs from the checked one only in results that are narrower than declared.

### 3.2 The opaque stand-in (rule 7)

- **What it is.** `TraitWorld.Opaque{N}`, `mutable struct Opaque{N} end`: a concrete type with no method but those at `Any`, one `N` per variable, so that two variables do not unify.
  - *Mutable,* not a singleton: at `struct O end`, `x === y ? 1 : 2` infers as `return 1` (probe C2). The check would then pass the dead branch.
- **Where it stands.** `_stand_in` and `_close_params` (`atbox.jl:37-51`) return `Opaque{N}` for a variable with no bound, also for a trait's open parameter: `total(c::Column{T}) where {T}` is read at `Dynamic{Column{Opaque{1}}}`. Rule 16 makes that instance checked though no value has reached it.
- **A variable bounded by a trait** is read at the box of the trait, its own parameters at stand-ins or boxes in turn, as `box_signature` does now for the first level.
- **A variable bounded by an abstract type that is no trait** (`T <: Real`) is a violation of rule 6 in a declared signature. In an internal method it is read at the callers' types.
- **What the check asks at a stand-in** is §3.4's boundary pass: no call that needs a method at it.
- **What passes today, by Julia's own inference** (probe A, at a singleton; two cases again at a mutable type in probe C2): `push!`, `pop!`, `getindex`, `setindex!`, `length`, `similar`, `copy`, `vcat`, `collect`, `map(identity, v)`, loops, `zip`, `enumerate`, tuples, `Ref`, `Pair`, `Dict{O, Int}` and `Dict{Int, O}`, `Set{O}`, `==`, `isequal`, `hash`, `in`, `unique`. And the design's example, `mymap(f::Callable{Tuple{T}, S}, v::Vector{T}) where {T, S}` at `Dynamic{Callable{Tuple{O1}, O2}}` and `Vector{O1}`: 0 refusals, result `Vector{O2}`.
- **What does not:** `show`, `print`, `string`, `repr` (Base's default `show`, §5.1).
- **What it cannot see** (a risk, §8): a branch the code takes by the variable's type or layout. `x isa Number ? 1 : 2` passes at the stand-in (probe A): the test is decided by the stand-in's type, and the branch for numbers is not checked. Base's own code asks `isbitstype(T)` and the like; the check covers the layout of a mutable type.

### 3.3 Declared signatures (rules 5, 10, 22)

**The surface.**
```julia
@declare summarize(t::Table)::String
@declare cell(c::Column{T}, i::Int)::T where {T <: CellType}
@declare getindex(df::Frame, col::Symbol)::AnyColumn              # one per form of call
@declare getindex(df::Frame, row::Int, col::Symbol)::Cell
@declare solve(f::RHS{T, P}, u0::Vector{T}, p::P; tol::Float64, maxiter::Int)::Solution{T} where {T <: Scalar, P}
@declare mymap(f::Callable{Tuple{T}, S}, v::Vector{T})::Vector{S} where {T, S}
```
- `@declare`, a macro of the library, at the top level of the function's own module. It reads the shape a contract's operation has; the parser exists (`_parse_op`, `trait.jl:293`).
- **A method written with its result declares its signature.** In a module in a mode, `f(a::T)::R = …` of the module's own exported or `public` function is a declared signature, where no declared signature contains it. Lowering records `RT` already (`src/method.c:1152-1162`). So a port that annotates its public methods' results writes no `@declare`. `@declare` is for a form of call no single method has, and for an extension point.
- A struct's definition declares its default constructors: the field types, the result the type.
- Keywords are part of the entry: their names and types. A call with keywords is a call of `Core.kwcall` at a `NamedTuple` type; the entry is matched there.
- Base has no macro of the library. A file `base/declared.jl` calls the runtime, as `base/iotrait.jl:10-29` does for `IO`'s contract.

**Storage.**
- `jl_typename_t` gets `declared`: an svec of entries `svec(sig, rt, kw, module, file, line)`, on the type name of the function's type. `sig` is `Tuple{typeof(f), A…}` in the declaration's variables, `rt` in the same variables, as an operation's entry is `svec(f, sig, rt, default)` (`src/julia.h:593-596`).
- The touch points are `operations`' own: the field (`julia.h`), its start value (`src/datatype.c:105`), a setter beside `jl_set_contract_operations` (`datatype.c:1589-1610`), the field list (`src/jltypes.c:3250`). A layout change: the staged system images are deleted before the build ([the playbook](../record/playbook.md) §2).
- Only the function's owner declares: the macro acts on a function of its own module, as `@owner_only` does (`ownership.jl:254-258`).
- A package's image keeps its own functions' entries with their type names. Nobody declares a signature of another package's function.

**How a caller is typed (rules 13, 22).**
- `declared_call_result(interp, argtypes, atype)`, beside `declared_operation_result` (`abstractinterpretation.jl:152-209`): the entries the call's types fall under bound the result, by `declared_result_at` (`:1319-1329`).
- **It is read only:**
  - in the package check, and in a frame whose method is in a mode (`jl_method_fully_typed`, `src/module.c:826-833`). Plain code, and a package compiled by facts as it is, read no declaration: their inference, their results and what ends their code are as now.
  - where the call's types do not settle it: an argument at a set, a box's object, a stand-in. A call at concrete types is inferred as now, at the method dispatch selects.
- **The assertion.** In a session such a call is the dynamic call followed by `typeassert` to the declared result: `handle_declared_result!` as it is. It raises `TypeError` where a method breaks the declaration: the answer is Julia's or an error (G1), as at a `Callable`'s declared result ([compiler §7.4](../reference/compiler.md#74-callables-call)). A hint names the method and the declaration, as `_callable_result_hint` does (`hints.jl:170`).
- **"The assertion folds away" is: a build has none.** A build branches over the members at such a call, and infers each member's method itself. A session always asserts.
  - *Not built:* a flag "every method was checked" that would let a session drop the assertion. Code without the assertion would need an edge at the declared signature, an abstract one, which every new method of `show` ends: what G2 is there to avoid. The assertion costs one type test beside a dynamic call.
- **A declared result `Nothing` means the result is not used** (a proposal, §8.1): the caller has `nothing` and asserts nothing. Probe D: 11 of 179 methods `show(io, x)` and 27 of 80 `show(io, mime, x)` do not infer `Nothing` at their signature, the library's own three among them (`cond || print(io, …)` as the last statement).

**How a method is checked (rule 10).** In the definition hook, before the method enters the table (`_definition_checks(m, false)`, `implement.jl:493-509`), for a function with entries:
1. **Within a declared signature.** `m.sig` is a subtype of an entry's `sig`. Otherwise: refused in a module in enforce mode; reported in warn mode; nothing in a plain module.
2. **Who.** Where the entry's argument is concrete at every position the method's own types sit in, only the function's owner defines it. At a trait, a variable or an untyped position, the method names a type its definer owns: today's pirate rule (`owned_method`, `ownership.jl:316-325`).
3. **The result.** The method is inferred before it exists (`_infer_new_method`, `implement.jl:602`) at its signature met with the entry's, its own trait arguments at the box. Three verdicts:
   - **within** the declared result: accepted;
   - **disjoint** from it (`==(::Missing, ::Any)` gives `Missing` against `Bool`): refused in enforce mode, reported in warn mode and, for a plain module, where its author can see it (below);
   - **wider** (`Any`, `Union{Nothing, Bool}`): refused in enforce mode, with the fix (annotate the result, or fix the inference); silent for a plain module, where the caller's assertion is the net.
   - *Why three.* A plain method at an abstract signature mostly infers `Any`: 86 of 174 methods of `==` are not within `Bool` at their own signature, most of them correct at every concrete type (probe D). A report for each would be noise nobody can act on (rule 3).
- **A plain package's author sees a report only where the library is loaded** while the package is precompiled or tested: the definition hook is the library's (`TraitWorld.jl:99-106`). A tool call, `check_declared(Pkg)`, gives the same list. A plain package whose author never loads the library gets no report. That is a limit of rule 22's "reported to that package's author" (§8.1).
- **Base's own methods** are defined while no hook runs ([compiler §10.1](../reference/compiler.md#101-definition-and-image-hooks): "not while the system image is built"). A gate checks them (§5.4).
- **An image's methods** were checked when the image was written, against the declarations it was built with; an update of the declaring package writes the image again ([facts F-27](../reference/facts.md#16-deviations)).

### 3.4 The boundary pass (rules 13, 14; rule 7's question)

- **Where.** The hook at each known call (`abstractinterpretation.jl:4222`, today for `DefinitionCheckInterpreter` alone) is also called for a `ClosedCheck` that carries one. The library's hook is `_record_use!` (`classify.jl:162-192`) with a stricter `_in_contract` (`:98-160`). One inference serves the typing and the pass.
- **An open value** is an argument whose type is, or holds at any depth:
  - a set instance or an intersection (a value known only by its trait);
  - a kept form's object after `unwrap`;
  - a stand-in (`Vector{Opaque{1}}`, a tuple with one).
  - A box itself is a concrete type: its calls are settled by Lemma O, and the bounded check reads them ([traits §7.3](../reference/traits.md#73-bounded-methods)).
- **A call that takes an open value goes to:**
  - a builtin: storing, loading, tuples, `===`, `typeof`, `isa` at the value's own trait;
  - an operation of the value's trait or a supertrait (`declared_operation_result`);
  - a declared function, the call within a declared signature (§3.3);
  - an owner-only function (`Compiler.is_owner_only`, `facts.jl:52-64`), whoever owns it and however it is compiled. The check follows it at the open type;
  - a constructor that stores it at a field typed by its trait, or a store into such a slot (`_stores_in_slot`, `classify.jl:54-69`).
- **Anything else is a fault,** also where a method at `Any` would take the call: the value's owner may add a method of that function, and no check sees it. This replaces `classify.jl:140-159`.
- **Rule 14 until Base declares its container functions:** a call at a type that holds a stand-in, to a function of Julia's that has no declared signature there (`similar(::Vector{T})`), is accepted and listed in the report as "rests on Base's `similar`". Rule 19 is its net. An option of the check makes it a fault, for Base's own audit.
- **A value of an abstract type that is no set** (`x::AbstractVector`, `x::Any`) inside a fully typed module: the design's rule 13 does not name it. The closed check resolves such a call where one method takes it, which is a program's property. This plan treats it as an open value, but for one difference: a declared function does not help, since a build cannot branch at `Any`. So: owner-only functions and builtins only (§8.1, a proposal).
- **A type test on a stand-in that folds** (`x isa Number`, `T <: Real`, `T === Int`) is a fault: "decides by the type of the open variable `T`" (§8.1, a proposal; the design's rule 7 lets `isa` pass).

### 3.5 The surface rules (5, 6, 8, 11, 12), the modes (1 to 3)

- **Rule 5.** At the module's end: each function the module owns that is exported or `public` (`names(M)`, `Base.ispublic`) has, for each method, a declared signature that contains it. Checked without inference.
- **Rule 6.** `is_declared_type(T, vars)`: `is_concrete_part` (`fullytyped.jl:733-749`) with the signature's variables allowed, a trait's parameters asked in turn. `is_concrete_part(Vector{Any})` is false already: a parameter must be concrete in the same sense.
- **Rule 8.** The same predicate over `fieldtypes` of each exported type, at any depth, each type once.
- **Rule 11** exists. **Rule 12:** `@enforce_fully_typed @trait_module no_pirates = false` is an error of the macro (`scope.jl:13-36`; `_fully_typed_mode`, `fullytyped.jl:702-710`). A package extension's method that names no type of its triggers is refused in a module in enforce mode ([traits §12.3](../reference/traits.md#123-strict-mode) warns today).
- **The modes.** No new option bit: the library reads bits 16 and 32 (`src/module.c:838-846`).
  - **Enforce:** a violation is an error. At a definition the method does not exist (the hook's refusal). At the module's end the precompile fails, with every fault in one report.
  - **Warn:** the same checks; one warning per fault, while the package is precompiled or defined at the prompt. Nothing is refused.
  - **`check_fully_typed(M)`** returns the report as a value, for any module, a plain one too. The audit tool and a package's tests call it. It replaces `check_definitions` (`classify.jl:368-386`).
- **Rule 3** decides who gets a report: the definer, while its own package is precompiled; the user, for what only the combination of two loaded packages shows (rule 17).

### 3.6 Each rule

| Rule | Lives in | Checked when | Enforce | Warn | The message says |
|---|---|---|---|---|---|
| 1, 2 | library (`scope.jl`, `fullytyped.jl`), the module's option bits | — | refuses | reports | — |
| 3 | library | — | — | — | who can act: named in each report |
| 4 | exists | on demand; before a build | `BuildError` | — | `fully_typed`'s report, with the "no method" list |
| 5 | library, module end | module end | precompile fails | warning | "`f` is exported by `Pkg`, a fully typed module, and its method `f(x, v::AbstractVector)` at file:line has no declared signature. Declare one per form of call, `@declare f(x::X, v::Column{T})::R where {T <: CellType}`, write the method's result, or keep `f` internal." |
| 6 | library | at `@declare`; at a method that declares | error at the line | warning | "the declared type `Vector{Real}` of `v` is not built from concrete types, traits and `where` variables: `Real` is an abstract type that is no trait. Write `Vector{T} where {T <: Y}` with a trait `Y`, or a concrete element type." |
| 7 | library (stand-ins), compiler (the hook) | module end | precompile fails | warning | "`total(c::Column{T}) where {T}`: `T` is neither bounded by a trait nor parametric. Line 12: `s + cget(c, i)` calls `+` on a value of the open type `T`. Bound `T` by a trait that declares the operation, or call a declared function." |
| 8 | library | module end | precompile fails | warning | "field `data::AbstractVector` of the exported type `Table` …", as rule 6 |
| 9 | compiler (package mode), library (entries, report) | module end; an edit | precompile fails; an edited method does not exist | warning | "`f` is not fully typed at its declared signature `f(::Dynamic{Column{T}}, ::Int)`", then `fully_typed`'s sites with root causes |
| 10 | runtime (entries), library (the definition hook) | at the definition | the method does not exist | warning | "`Base.show(io::IO, x::MyT)` at file:line returns `Int64`, outside `Nothing`, the declared result of `show(io::IO, x)::Nothing` (Base, show.jl). End the method with `nothing`, or write its result." Or: "… lies in no declared signature of `g` (`g(x::X)::R`; `g(x::X, n::Int)::R`): only Q, its owner, adds a form of call." |
| 11 | exists | — | — | — | — |
| 12 | exists; the macro | at the definition | `OwnershipError` (exists) | the same error: a pirate is not a report | exists (`ownership.jl:391-399`) |
| 13 | compiler (the hook), library | module end | precompile fails | warning | "`use3(x::X3)` passes `x`, known by `X3`, to `describe3`: no operation of `X3`, no declared signature, not owner-only. A member's owner may add a method of it that this check cannot see. Make it an operation, declare it (`@declare describe3(x::X3)::Float64`), or keep it internal." |
| 14 | the same | module end | precompile fails where the function is a package's; listed where it is Base's | warning | "… passes `v::Vector{T}` to `similar`, whose result is not declared in terms of `T`"; or the list "rests on Base's `similar`, `getindex`" |
| 15 | compiler (verifier), library (report) | wherever the check runs | a failure of the check | warning | "`+(::String, ::Float64)` has no method: the call can only raise `MethodError` (`use3`, line 3; reached at the member `M3` through `describe3(::M3)`)" |
| 16 | compiler (package mode) | — | — | — | none of its own: it uncovers rule 9's faults |
| 17 | exists for memberships; library for methods of declared functions (`Base.isambiguous` over an image's new methods, in `_image_methods_hook`, `implement.jl:616`) | when the second package loads | a report at error level; nothing is refused | the same | "`g(::A.X)` (A) and `g(::B.Y)` (B) are ambiguous for `M`, a member of both. Define `g(::All{A.X, B.Y})` or `g(::M)`." |
| 18 | the gate (FT-8) | — | — | — | — |
| 19 | library (`ahead.jl`) | the member's package's precompile | precompile fails where the chain to the fault passes through a method of this package | warning; a report that names the other package where the fault is its own | "while precompiling P: Q's `total(c::Column{T})` at `Vector{P.Money}` is not fully typed: … through P's `Base.similar(::Vector{Money})`" |
| 20 | the ports | — | — | — | — |
| 21 to 23 | Base, BaseTraits | §5 | — | — | — |
| 24, 25 | compiler | FT-8 | — | — | — |

### 3.7 Rules 17 and 19

- **Rule 19.** `ahead_requests(inst, S)` (`ahead.jl:26-48`) lists the methods at a trait, at a new member. Today each is compiled (`precompile(T)`, `:99-107`). The plan:
  - each request is also checked, by the closed check in program mode with the members the precompile has, all requests in one call;
  - the list widens: where package P adds a method to Q's declared function at P's type `S`, Q's public methods whose declared signature `S` can fill (a trait `S` is in, or a parametric variable) are requests at `S`, up to a bound that the report states.
  - *The residual* stays as the design says: two packages that know nothing of each other; only the program's check sees it.
- **Rule 17.** For memberships it exists. For methods: an image's new methods of other modules' functions reach `_image_methods_hook`; each, where its function has declared signatures, is tested against the other owners' methods with `Base.isambiguous`. The cost is the function's method count per new method.

---

## 4. The order of work

Each stage ends with its gate, the library's tests, the gates in force and the four trimmed programs ([the playbook](../record/playbook.md) §3). Gate numbers are the next free ones (n79 on) when the stage is taken up.

### FT-0. The audit tool, the rows

- **What.** A tool in `experiments/` with a README (the design's §5). Per package:
  - the public methods with no declared signature, by rule 5's implicit form (a concrete or trait-bound signature with a written result counts);
  - the variables neither bounded nor parametric, by today's check at a stand-in;
  - the results that cross the boundary and are neither concrete nor declared;
  - the methods its own tests never compile;
  - per surface method: the verdict of `fully_typed` at its box signature with a stand-in, closed and in a session.
- It replaces the review's static count, which is a lower bound by spelling.
- **No code of Julia or the library changes.** The stand-in is defined in the tool.
- **Gate.** On TraitTables the tool gives the review's hand results: nine methods at `Column` with the cell type open; `cellstring`'s two refusals below `show`.
- **Experiments:** X-1, X-2 (§7).

### FT-1. The check's two defects (rules 15, 16)

- **Compiler:** the "no method" kind in the verifier; `ClosedCheck.package`, with rule 16 alone behind it at this stage.
- **Library:** `nomethods` in the report; `fully_typed(…; package = true)`.
- **Gate (`no_method_fails`):**
  - the review's P3 at `M3`, P5 at the member, TraitTables' J: each refused, with the call named;
  - controls that pass: `findfirst(…) + 1` on a `Union{Nothing, Int}`; an explicit `throw`; the hello program; TraitTables' A.
- **Gate (`open_set_checked`):** the review's P1 at the box with no member: refused in package mode, with `+(::Any, ::Int)`; fully typed in program mode in a program with no member.
- **Regression control:** the five demonstrators' programs build with 0 errors, and `fully_typed` at each `main` lists no "no method" (gate `n74_programs_fully_typed`).
- **Experiments:** X-3, X-4.
- **The record:** [traits §14](../reference/traits.md#14-concreteness-and-fully-typed-mode) and [§16](../reference/traits.md#16-compiling-ahead-closed-programs) (a program that can only throw is not fully typed); [compiler §2.7](../reference/compiler.md#27-fully-typed-mode), [§7.6](../reference/compiler.md#76-a-closed-build).
- **It stands alone:** it repairs `fully_typed` and `make_executable` for every program, whatever becomes of the rest.

### FT-2. The stand-in; the surface rules as a report

- **Library:** `Opaque{N}`; `check_signature`; `is_declared_type`; rules 5, 6, 8 at the module's end and rule 12 at the macro, all as a report (`check_fully_typed(M)`), refusing nothing yet.
- **Gate (`opaque_stand_in`):**
  - `x === y` at two values of one stand-in does not fold;
  - the review's P2: `total2(c::Col2{T}) where {T}` is refused, where today it passes at `Float64`;
  - the design's `mymap` passes; a `swap!` over a `Vector{T}` passes.
- **Tests:** rules 5, 6, 8 on a module with one violation of each.

### FT-3. Declared signatures

- **Runtime:** the field, the setter, a getter. **Compiler:** `declared_call_result`, read in a frame in a mode. **Library:** `@declare`; the implicit form; rule 10 in the definition hook; the hint on `TypeError`; `operations(x)` lists declared functions.
- **Independent of FT-1 and FT-2.** It can run beside them in a tree of its own.
- **Gate (`declared_signature`):**
  - a method within the entry and the result: accepted; outside every entry: refused in enforce mode; a result disjoint or wider: refused, with the fix;
  - a method of a plain module that returns outside the declaration is accepted; a fully typed caller's call at a box raises `TypeError` with the hint; a plain caller returns the value;
  - a call at a set's value to a declared function is typed by the declaration; in a trimmed program it branches over the members and has no assertion;
  - an image keeps its entries; a second session reads them without the declaring statement running.
- **Controls:** plain code's inferred results for calls of a declared function are unchanged (a count of instances and their result types before and after, on Base's tests' four files, `e262_suites.sh`); loading the library ends no code of a plain session (E-515's count).
- **The record:** a decision row that names the guarantees for plain code the change touches ([facts §2](../reference/facts.md#2-the-guarantees), [§13](../reference/facts.md#13-the-settings)): a field on `TypeName`; no declaration of Base's yet. [Facts §3](../reference/facts.md#3-fact-signatures) gets a form: a call of a declared function within a declared signature. [Compiler §6.8](../reference/compiler.md#68-a-declared-result-on-method), [§10](../reference/compiler.md#10-hooks-for-the-library); [traits §6.5](../reference/traits.md#65-results), [§6.8](../reference/traits.md#68-who-may-add-a-method), [§12.2](../reference/traits.md#122-pirates).

### FT-4. The package check and the boundary pass

- **Compiler:** package mode in full (§3.1's table); the hook on `ClosedCheck`; the statement flag. **Library:** a file `package.jl`: the entries, the batch at the module's end, the boundary hook, the report, enforce and warn.
- **Gate (`package_check`):** a small fully typed package, and one violation of each of rules 5 to 10 and 12 to 16, each refused with its message. The review's P1 to P6 as cases.
- **Gate (`package_composes`), the first form of the design's §5 gate:** for a toy fully typed package, a program that calls its whole API at its declared signatures and at member types defined only in the program, the review's member kinds among them (a concrete cell type; a family at an abstract parameter; a type in two traits). Each program either builds with 0 errors and no "no method", or is refused at the line of the program that passes a value outside the declared bounds.
- **Experiments:** X-5 (what the check costs).
- **The record:** [traits §13](../reference/traits.md#13-scopes-trait-modules), [§14](../reference/traits.md#14-concreteness-and-fully-typed-mode), [§7.3](../reference/traits.md#73-bounded-methods), [§11](../reference/traits.md#11-checks-and-errors); [compiler §6.7](../reference/compiler.md#67-the-definition-time-check). The option `bounded` and `check_at_box` become a part of the package check or go: decided here. A tension's row for the check's cost at precompile and at an edit (G-6 against G-4 and G-1).

### FT-5. Rules 17 and 19

- **Library only.**
- **Gate (`added_behaviour_checked`):** package P adds `Base.similar(::Vector{P.T})` with a result that breaks Q's generic method; P's precompile reports it, naming Q's method and P's. The review's P5 across two packages: the report at the second load.

### FT-6. Base

§5. Its first tier (printing and errors) is needed by FT-7.

### FT-7. The porting path

§6.

### FT-8. The claim

- **The gate of rule 18** (X-6): each fully typed package of FT-7, a program per member kind, a trimmed build per class of verdict.
- **Rule 25:** a gate per bound of [compiler §7.6](../reference/compiler.md#76-a-closed-build) (16 rounds, four depths of named instances, 64 for a product and a join, 1024 members): a program at the bound whose package-mode verdict and build agree.
- **Rule 24:** past a bound the call stays dynamic, its targets are entry points, the verifier takes it as resolved (`verify_main` lists such targets, [traits §16](../reference/traits.md#16-compiling-ahead-closed-programs)). Built when a case meets a bound, or for the proof.
- **The proof** of §3.1's argument, in [the proofs](../design/proofs.md).
- **The evidence of the design's §3** (X-9).

**What can be built in the library first:** FT-0; FT-2; rule 10's test of a signature and a result, with the entries kept in a table of the library (inference cannot read it); rules 17 and 19. **What needs the compiler:** rules 15 and 16; the caller's typing by a declaration; package mode.

---

## 5. The Base part (rules 21 to 23)

### 5.1 Fixes first: what a build's verifier finds

- **Base's default `show`.** `show(io::IO, @nospecialize(x)) = show_default(io, x)`, and `show_default` passes `inferencebarrier(x)` on (`base/show.jl:505-512`). So every struct with no `show` of its own has `sizeof(x::Any)` and `show(io, getfield(x, i)::Any)`: 4 refusals at `show`, `print`, `string` and `repr` each (probe A). A declaration does not cure it: `show(io, ::Any)` is a call a build cannot branch at.
  - *The fix:* in a build, the default `show` at the value's own type, its fields read with their types (a recursion over the field types). The build's script replaces methods of Base already ([traits §16](../reference/traits.md#16-compiling-ahead-closed-programs), "The build's Base"); the session keeps its one compiled body.
- `repr` and `string` of a value in an error's message; an exception caught and printed (the review's P9); `@sync`'s `Channel{Any}` ([open issue 271](../open-issues.md#4-design)); the exit hooks ([open issue 272](../open-issues.md#4-design)).
- **Each is a fix at a rule,** as W-191's were, and each gets a gate in Base's own tests, or the holes return with the next Julia (the review's finding 5).

### 5.2 Which functions get declared signatures first

Chosen by what fully typed code reaches.
- **E-566:** of the first program's 150 run-time sites 103 are in Base, 89 of them in `show.jl` (58 below `show_vector`, 17 below `repr`). The later rounds' site lists (`experiments/implementation/e566/logs/sites-*.tsv`) name `iterate`, `isless`, `isequal`, `convert`, `hash`, `==`, `cmp`.
- **Probe D** (each method of a session, inferred at its own signature against the proposed result; a method at an abstract signature often infers `Any` and is right at every concrete type, so "not within" is an upper bound of the methods that break a declaration):

| Proposed | Methods | Within | Not within | Note |
|---|---|---|---|---|
| `show(io::IO, x)::Nothing` | 179 | 168 | 11 | `Any` in the six printed |
| `show(io::IO, ::MIME, x)::Nothing` | 80 | 53 | 27 | `Union{Nothing, Bool}` among them |
| `print(io::IO, x)::Nothing` | 32 | 28 | 4 | |
| `showerror(io::IO, e)::Nothing` | 51 | 44 | 7 | |
| `string(x)::String` | 18 | 17 | 1 | `string(::AbstractString)` returns its argument |
| `hash(x, h::UInt)::UInt` | 70 | 51 | 19 | |
| `isequal(a, b)::Bool` | 31 | 31 | 0 | |
| `isless(a, b)::Bool` | 45 | 22 | 23 | |
| `==(a, b)::Bool` | 174 | 88 | 86 | `Missing` in at least 20 |
| `==(a, b)::Union{Bool, Missing}` | 174 | 108 | 66 | |
| `length(x)::Int` | 80 | 43 | 37 | `OneTo{Int128}` returns `Int128` |
| `ndims(x)::Int` | 16 | 12 | 4 | |
| `displaysize(io)::Tuple{Int, Int}` | 5 | 5 | 0 | |
| `iterate(x)`, `iterate(x, s)` as `Union{Nothing, Tuple{Any, Any}}` | 267 | 250 | 17 | |

**The tiers.**
1. **Printing and errors:** `show(io::IO, x)`, `show(io::IO, ::MIME"text/plain", x)`, `print`, `println`, `showerror(io::IO, e::Exception)`, each `::Nothing`; `repr(x)::String`, `sprint`, `displaysize`. Every program has an error path, and the E-566 sites are here. With §5.1's fix.
2. **Comparing and hashing:** `isequal(a, b)::Bool` (no method breaks it), `hash(x, h::UInt)::UInt`, `isless(a, b)::Bool`, `==`. They are what `Dict`, `Set`, `in`, `unique` and `sort!` call on an element.
3. **`convert(::Type{T}, x)::T where {T}`,** `length(x)::Int`, `ndims(x)::Int`, `eltype`, `string(x)::String`.
4. **The container functions in their variables** (`getindex(v::Vector{T}, i::Int)::T`, `push!`, `similar`, `map`): last. They pass at a stand-in today (§3.2); the declaration closes rule 14's residual.

### 5.3 Which protocols become traits (rule 23)

- **Iteration, with its state.** `Iterable{T}`'s operations return `Union{Nothing, Tuple{T, Any}}` (`BaseTraits.jl:33-37`), and a loop over a value known only as `Iterable{T}` is refused (the review's finding 6).
  - *The proposal:* `Iterable{T, S}`, `S` the state's type. No function of Base gives it, so `S` is an associated type read from the member's own `iterate(c)` at its check: a new kind of equation in a contract (`_params_at`, `check.jl:75`).
  - Code over `xs::Iterable{T, S} where {S}` only hands the state back to `iterate`: `S` is parametric by rule 7, and needs no bound.
  - A design item of its own: it changes a trait every port uses.
- **Indexing with `eltype`:** `Indexable{T}` exists. **Length:** `HasLength` exists.
- **`IO`'s operations that relate:** each result is `Any` today (`base/iotrait.jl:7-9`). Core's streams return a `UInt` count and `IOBuffer` an `Int` ([compiler §7.5](../reference/compiler.md#75-io)). A declared `Int` needs Base's streams to agree: a change to Base's results, flagged before it is built.
- **Arithmetic closed over a numeric type:** not designed ([the open issues](../open-issues.md), "to revisit": definition checking of code that computes with an element type). The ODE port needs it: 120 of its 155 surface methods have an open or abstract argument (the review's count). Last, and a design item before it is a stage.

### 5.4 How a declaration is introduced without breaking plain packages

- **It is inert for plain code.** Only a frame in a mode, and the package check, read a declaration (§3.3). A plain package, and one compiled by facts as it is, infer, run and are invalidated as now.
- **No method is refused outside a module in enforce mode.** A plain package's method that breaks a declaration exists and runs.
- **A fully typed caller asserts** where it reads the declared result: an error at the call that names the method, in place of a wrong type downstream. A build has no such call.
- **`Nothing` is "not used"** (§3.3): no method of `show` can break it.
- **One file, one switch.** `base/declared.jl`, loaded late in Base's build as `iotrait.jl` is; an environment variable turns the reading off, for bisecting.
- **Each declaration lands with its count** from the tool below: the methods of Base, the standard libraries and the ports' environments that are within, wider and disjoint. A declaration with a disjoint method of Julia's own waits for a decision (§8.3).
- **Each is flagged before it is built** (`CLAUDE.md`): its decision row names the guarantees for plain code it touches. For a declaration: none of plain code's results; a word per function's type name in the system image. For `string(::AbstractString)` or `IO`'s results: plain code's results change, which is another kind of decision.
- **A gate for Base's own methods:** each method of a declared function of Julia's is within the declaration at its own signature, or listed. No hook runs while the system image is built.

### 5.5 A tool to size the work

Two counts, both in FT-0's directory.
- **Methods against a declaration** (probe D, made a tool): per candidate function and form of call, per owner, the methods within, wider and disjoint; over Base, the standard libraries, the ports' environments and a sample of the depot's packages.
- **Calls left in Base that fully typed code reaches:** E-368 again, on the head, by the build's check and not the session's, at the signatures the demonstrators' and the ports' programs reach and at stand-ins. Per function of Base: the refusals and the "no method" statements below it. It ranks the fixes of §5.1, and says how far rule 21 is from done.

---

## 6. The porting path (rule 20)

**The first case: Tables' `ColumnCore`, in the forks.**
- It is a trait module already, 127 lines, beside upstream's duck-typed interface in the same package (`forks/Tables/src/ColumnCore.jl:18-46`; `forks/README.md`). The forks' CSV and DataFrames depend on it, so there are dependents to measure.
- **`TraitPkg`:** `ColumnCore` as a package of its own, `@enforce_fully_typed @trait_module`. Its exports (`Column`, `nrows`, `cell`, `emptycells`, `take`, `vector`, `tocolumn`, `byrow`, `PooledColumn` and the rest of `ColumnCore.jl:20`) get declared signatures; the cell type gets its bound or stays parametric.
- **`OldPkg`:** Tables, with upstream's name, UUID, API and suite. Its entries forward and box where a value enters.
- **Then TraitTables,** a demonstrator, follows the design: all nine methods at `Column` in `TableCore` leave the cell type open (the review's §6.5), and its `show` is refused today.

**The cost, measured (X-8):**
- the declarations written, the bounds added, the methods refused at the first try, by rule (the audit tool before and after);
- the lines changed (`git diff`);
- what moved to `OldPkg` because it could not be declared, with the reason;
- upstream's suites and the session's digests unchanged (`forks/scripts/testsuites.sh`, `check_session.sh`);
- precompile time, load time, image size, against the fork as it is and against upstream on vanilla.

**What the case will meet:**
- a `Vector{Any}` column: `Any` is in no cell trait, so `OldPkg` keeps a plain path for it, or refuses it at the door. The count of such paths is a result.
- `byrow`'s `Callable{Tuple{T}}` with its result open ([traits §9](../reference/traits.md#9-functions-callable)): compiled per function; whether rule 7 passes it at two stand-ins is a first question.

---

## 7. The experiments to register

Rows for [the registry](../record/experiments.md), each before its run. They take the next free numbers when registered (E-569 on). All for G-6, but X-9.

| | Question | Baseline | Would change |
|---|---|---|---|
| X-1 | The audit (the design's §5): per package (TraitTables, TraitCSV, the plot's core, ODECore, the forks' three), the public methods without a declared signature, the variables neither bounded nor parametric, the results crossing a boundary neither concrete nor declared, the methods its tests never compile; per surface method, `fully_typed` at its box signature with a stand-in. | none (a count) | Fewer than half of the ODE port's surface methods declarable without a numeric trait: the numeric trait is designed before FT-4. Most faults inside Base: FT-6 before FT-4. |
| X-2 | Methods against proposed declarations (§5.5): within, wider, disjoint, per function and owner, over Base, the standard libraries, the ports' environments. | none (a count) | A declaration with disjoint methods of Julia's own is widened or waits (`==`, `length`, `string`). |
| X-3 | How many "no method" statements (rule 15) do programs that build with 0 errors and run hold: the five demonstrators' programs and `csvdf`? | the same programs' output in a session | Any in a program that runs: the statement is in a branch the data never takes; rule 15's scope is narrowed, or the code fixed, case by pattern. |
| X-4 | The review's smallest experiment (its §5), after FT-1: per exported function of a package whose program builds, one call per member kind; the verdict and one build per class. | the plain twin's program; the same calls on vanilla | The review's five branches. |
| X-5 | What the package check costs: a package's precompile with and without it (TraitTables, `ColumnCore`, ODECore); an edit of one method; the image's size. With a profile of where the time goes. | the plain twin's precompile on the build, and on vanilla | More than twice the precompile: the check moves from the precompile to the package's tests, or is kept between precompiles. Recorded as a tension either way. |
| X-6 | The composing gate (the design's §5; rule 18): per fully typed package, programs that call its whole API at its declared signatures and at member types defined only in the program. Do all build with 0 errors and no "no method", and print a session's output? | the plain twins under `juliac --trim=safe` on vanilla | A refusal inside a package that passed its check, at a member within the declared bounds: the rule set is incomplete; the pattern is named and becomes a rule or an open issue. |
| X-7 | Calls left in Base that fully typed code reaches (§5.5), on the head, by the build's check. | none (a count) | It orders FT-6. A reached part that needs fixes past what a release of Julia could take: the claim is stated as conditional on Base (the review's finding 5). |
| X-8 | The port's cost on `ColumnCore` (§6). | upstream Tables on vanilla; the fork as it is | More declared signatures and bounds than the fork's methods at traits, or a public API that mostly moves to `OldPkg`: rule 20's path is not "clean and doable" (G-7), a tension. |
| X-9 | One fully typed package against its plain twin (the design's §3 and §5; G-1, G-3, G-4): the instances the nine unrelated loads end; what its image holds against what a session compiles at first use; load time; precompile time. And, as a proxy: of its dependents' edges to it, how many rest on a declaration and how many on an inferred result. | the plain twin on the build and on vanilla | Instances ended by unrelated loads in a fully typed package: an edge the design's §3 did not expect. The proxy does not model an image's key ([facts F-27](../reference/facts.md#16-deviations)): whether an image stays valid across an update needs a change no rule makes. |

**Regression controls** (with their gates, not in the evidence): the five trimmed programs and `csvdf` at 0 errors with equal output after each stage; the library's suite; E-515's counts for plain code after FT-3.

**Small measurements now, the rounds at a freeze** (`CLAUDE.md`): X-1 to X-5 and X-7 are minutes each. X-6, X-8 and X-9 over every port wait for a freeze; on one package each they are small.

---

## 8. Risks, underspecified rules, questions

### 8.1 Rules found underspecified or inconsistent, each with a proposal

1. **Rule 7 against rule 22: `hash` at an open `K`.** Rule 7's example says a `Dict{K, V}` with `K` open fails at `hash`. Rule 22 declares `hash(x, h::UInt)::UInt` and `isequal`, with a fallback for every type. Then the same code passes. And today it passes by inference (probe A: `Dict{O, Int}` 0 refusals), since a method at `Any` exists. *Proposal:* the pass asks the boundary's question, not "does a method exist" (§3.4): `hash` at `K` is a fault until FT-6's second tier declares it, and passes after. The order of stages decides what a `Dict` over an open key is.
2. **Rule 7: a test of the variable's type hides a branch.** The rule lets `isa` and `typeof` pass. `f(x::T) where {T} = x isa Number ? g(x + 1) : x` passes at a stand-in and is not fully typed at a number type whose `+` is untyped. Rust has no such test. *Proposal:* a type test on a stand-in that inference folds is a fault (§3.4). Layout questions inside Julia's own code (`isbitstype(T)`) stay unchecked for the other layout; Base's audit runs at a second stand-in, an immutable one with a field.
3. **Rule 9: "when it is defined".** A check of seconds per definition is not usable at a prompt. *Proposal:* the cheap rules at the definition, the body check at the module's end and before an image is written, an edit checked alone (§3.1). Its cost is a tension (G-6 against G-1, as [GT-12](../open-issues.md#gt-12-the-definition-time-check-runs-at-each-edit)).
4. **Rule 10: "checked … against the declared result" at an abstract signature.** A plain method `==(x::BigInt, i::Integer)` infers `Any` at its own signature and returns `Bool` at every concrete type. *Proposal:* the three verdicts of §3.3; in enforce mode the method must be provably within, as a Rust body is checked against its signature.
5. **Rule 22: who reports to a plain package's author, and when.** The check is the library's hook. *Proposal:* where the library is loaded while the package is precompiled or tested, and by a tool call; never at a user's load (rule 3). A package whose author never loads the library gets no report; the caller's assertion is the net.
6. **Rule 22: three declarations Base itself breaks.**
   - `==(a, b)::Bool`: `==` is three-valued. *Proposal:* `::Union{Bool, Missing}`; code that needs a `Bool` calls `isequal`.
   - `length(x)::Int`: a range over a wide integer type returns that type. *Proposal:* declare `::Int`; those methods stay outside, and a fully typed call that reads the declaration raises for such a range. A tension to record.
   - `string(x)::String`: `string(s::AbstractString)` returns `s`. *Proposal:* a change to Base's result, flagged; until it is decided `string` is declared for the forms that hold.
7. **Rule 22: what asserting `Nothing` means.** *Proposal:* "not used" (§3.3).
8. **Rule 22: which callers read a declaration.** "A fully typed caller". *Proposal:* a frame whose method is in a mode, not every method compiled by facts: a package compiled by facts as it is must run as before (G-7's first step).
9. **Rule 13 names a set's value, not a value of an abstract type that is no set.** A fully typed module's internals may hold an `AbstractVector`; the closed check resolves its calls by the methods being final. *Proposal:* §3.4: owner-only functions and builtins only.
10. **Rule 15: "at an opaque stand-in and at a counted member" cannot be read from a statement.** In the review's P3 the failing call is `+(::String, ::Float64)`: no member's type is in it. *Proposal:* every statement whose call has no method at the types it knows, in code reached from a checked entry (§3.1). Its risk: Base's generic code holds such calls in branches the data decides. `sum(::Vector{T})` holds `zero(T)` in the branch for an empty vector (probe C2), so a type with `+` and no `zero` fails the check, as it would in Rust. X-3 counts them.
11. **Rule 16 and a program with no member.** [Traits §16](../reference/traits.md#16-compiling-ahead-closed-programs) lets a library's code build in a program that has no member of its trait: the operation raises. That stays, in program mode: the code after it is dead there. Rule 16 is package mode's.
12. **Rule 12 and other packages' pirates.** A fully typed package refuses its own pirates. A plain package's pirate still wins in a session ([traits §12.2](../reference/traits.md#122-pirates)). The claim's "uses only fully typed packages" excludes it; in a mixed session strict mode is the guard. Say so in rule 18.
13. **Rule 5 and what else a module exports:** an abstract type that is no trait (a declared signature cannot name it: report it); a global that is not constant (a typed global, by rule 6); a macro (nothing to check).
14. **Generated functions** (the review's finding 9: the generator sees the box in the check and the member's fields in the build). No rule. *Proposal:* refused at an open value in a fully typed module.
15. **Rule 20, "boxes values where they enter":** a value must be a member to be boxed. `OldPkg` needs a membership for what its plain API takes (an abstract type's family, as `@implement Column{T} AbstractVector{T}`), or a plain path. The design does not say which.
16. **Rule 21, "Base's internals are owner-only (exists)":** true of who may add a method; in the product setting a call of one at an abstract type is still a run-time site in a session ([facts §3](../reference/facts.md#3-fact-signatures)). The package check reads ownership whatever the policy (§3.1). A sentence for the rule.

### 8.2 Risks

- **Base has no bound.** Each program instantiates Base at its own types. FT-6 is a list that the tools rank, not a stage that ends. The default `show` shows the kind: a deliberate barrier in Base, at the most used function.
- **The check's cost.** One closed check per module is seconds for a demonstrator, and the city report's check ran past 80 minutes before two fixes (E-567). A package with several hundred entries is not measured. X-5 before FT-4 is built in full.
- **Package mode is a second reading of the closed rules.** About 30 uses of `closed_build` to classify; a use in the wrong class is a check that passes what a build refuses, or the reverse. The gate per bound (rule 25) and E-561's comparison, check against build, refusal by refusal, are the guard.
- **Numeric code.** Without a numeric trait, rule 7 refuses every method that computes with an element type, or the port bounds `T` by a concrete union. The ODE port is the test, and it is last.
- **Higher-order functions with an open result** (`Callable{Tuple{T}}`): compiled per function today; whether a stand-in for the result suffices is FT-7's first question.
- **Two meanings under one name.** `@enforce_fully_typed` raises at a run today, and would refuse at a precompile. No port uses the mode (the review), so the change costs nothing now; the references must say both.
- **The verdict depends on the order of FT-6 and FT-4:** a package that passes before `hash` is declared by inference alone is not what the rules mean (8.1, item 1). FT-4's strict mode waits for FT-6's first two tiers, or lists what "rests on Base".

### 8.3 Questions for the user

Only what the work cannot settle by a principle. Each would be a row of [the open issues §1](../open-issues.md#1-questions-for-the-user) when the design is taken up.
- **A.** Base's own breaks of three declarations (8.1, item 6): widen the declaration, change Base's result, or leave the methods outside? **Proposed** (the user, 2026-12-09: "For bool I like this two declared signature route a lot. For Integer, could we do the same? HasIntLength rather than HasLength?"): several declared signatures on one function, chosen by the argument's trait, the narrower result within the wider (the design note, rule 22): `==` returns `Bool` at `Equatable` arguments and a `BoolLike` otherwise. **Settled** for both (the user, 2026-12-09: "Okay that sounds settled, record both options for Bool and length and explain why they are taken."): `==` by two declared signatures, the short name the `Bool` one; `length` by one trait `HasTLength{L}`, `L` fixed by the member, and `HasLength = HasTLength{L} where L <: IntegerLike` (the design note, rule 22, with the reasons). Open: `string`.
- **B.** Rule 15's scope (item 10): every call with no method at the types known, or only where a stand-in or a member's type is in the call? The first is what the probes support; it refuses a type with `+` and no `zero` at `sum`. **Answered** (the user, 2026-12-09: "B go with your recommendation."): every such call, refused under `@enforce_fully_typed` and reported under `@warn_not_fully_typed`; the remedy is the contract (the design note, rule 15).
- **C.** A type test on an open variable (item 2): a fault, as proposed, or allowed as the design's rule 7 says? **Settled** (the user, 2026-12-09: "C sounds like the designs version is sound here? Taking both branches with new opaque values that carry the bounds implied by the branch?"; "So C is settled."): each branch is checked with a fresh opaque stand-in bounded by what the branch implies (the design note, rule 7).
- The other thirteen items of §8.1 are choices this plan makes; they would stand as "mine".

### 8.4 What would change the plan

- **X-1:** most surface methods of the ports not declarable without new traits. Then the traits (numeric, a cell type per port) come before FT-4, or the claim is stated for the packages that can be declared.
- **X-3:** "no method" statements in programs that run. Then rule 15 needs provenance, which the verifier does not have: a larger change in inference.
- **X-5:** a check that multiplies precompile time. Then the check leaves the precompile for the tests, and "refused at the package's load" becomes "reported by its tests".
- **X-7:** Base's reached part far from typed. Then FT-6 leads, and the packages' rules are built against a Base that still fails below them.
- **FT-3's control:** a declaration that changes a plain program's inferred result or ends its code. Then the reading is wrong, and the stage stops.

---

## 9. Sizes

Lines of code changed or added, tests and gates apart. Each is an estimate from the size of the nearest existing piece; the last column says how far to trust it.

| Stage | Julia (C, compiler) | Library | Base | `experiments/`, tests | Files | Uncertainty |
|---|---|---|---|---|---|---|
| FT-0 | 0 | 0 | 0 | 500 to 800 | 4 | low: the probes are its seed |
| FT-1 | 100 to 180 | 80 to 120 | 0 | 250 | 5 | low |
| FT-2 | 0 | 300 to 450 | 0 | 250 | 4 | low for the stand-in; medium for rule 8 over recursive types |
| FT-3 | 120 (C), 200 to 300 (compiler) | 350 to 500 | 0 | 400 | 10 | medium: keywords, images, the frame's mode in inlined code |
| FT-4 | 250 to 450 | 600 to 900 | 0 | 600 | 8 | high: the uses of `closed_build` to classify; what `bounded` becomes |
| FT-5 | 0 | 250 to 350 | 0 | 250 | 3 | medium |
| FT-6 | 0 to 100 | 150 to 300 (`Iterable`'s state) | 100 (declarations), 40 to 80 per fix | 400 | open | open-ended: the fixes are counted by X-7, not known |
| FT-7 | 0 | 0 | 0 | forks: 150 to 300 changed; TraitTables: 60 | 6 | medium: what moves to `OldPkg` |
| FT-8 | 150 to 300 (rule 24) | 50 | 0 | 600; the proof | 6 | high for rule 24: no case meets a bound today |

- **In all, without FT-6's fixes:** Julia 800 to 1,500 lines, the library 1,800 to 2,700, the experiments and tests about 3,500.
- For scale: `fullytyped.jl` is 937 lines, `atbox.jl` 479, `classify.jl` 490, `verifytrim.jl` 576, `closed_check` and its helpers about 200.
- **The references** change in FT-1, FT-3 and FT-4: traits §6.5, §6.8, §7.3, §11 to §14, §16; facts §1, §3; compiler §2.7, §6.7, §6.8, §7.6, §10. A decision row per stage; a flag row per change to Base.

---

## 10. The probes

Four scripts, single runs on compute nodes (QoS standby), 2026-12-09. The binary reports `next` f22e746d55 with local changes; the tree's head is 9b73c8eb01. TraitWorld a12c531, TraitTables e1ec1f4. The product setting, strict mode off, four threads allowed, nodes csp14c01 (load 35 to 39) and csp14c02 (load 15 to 22). Counts, no timings.

The scripts and outputs are in `experiments/implementation/ft-plan/` (README). A number taken from here into the evidence needs its registry row and a run of its own.

**Probe A: Base at a stand-in** (`fully_typed(f, argtypes)`, `struct O1 end`, `struct O2 end`).
- 0 refusals, closed: `push!`, `pop!`, `getindex`, `setindex!`, a swap, `length`, `isempty`, `first`, `last`, `eltype`, `similar`, `copy`, `reverse`, `vcat`, `append!`, `collect`, `map(identity, v)`, a loop, a comprehension, a `zip` loop, an `enumerate` loop, `filter` with a closure, `T[]`, `fill`, a tuple, a named tuple, `Ref(x)[]`, `Some`, `Pair`, `x isa Number` (folds), `==`, `isequal`, `hash`, `in`, `unique`, `Dict{O, Int}` and `Dict{Int, O}` (`setindex!`, `getindex`, `get`), `push!(::Set{O}, …)`.
- Not fully typed in a session among them: `push!`, `append!`, `collect`, `map`, the comprehension, `filter`, the `Dict`s' and the `Set`'s writes.
- 4 refusals each: `string(x)`, `repr(x)`, `show(::IOBuffer, x)`, `print(::IOBuffer, x)`: `sizeof(x::Any)` and `show(::IOContext{IOBuffer}, getfield(x::Any, i)::Any)`. `show(::IOBuffer, ::Vector{O})`: 5.
- 0 refusals and can only throw: `sort!(::Vector{O})` (no `isless`), `sum(::Vector{O})` (no `+`), `Int + String`.
- `mymap` (the design's rule 7): `box_signature` today is `Tuple{typeof(mymap), Dynamic{Callable{Tuple{Float64}, Float64}}, Vector{Float64}}`; at `Dynamic{Callable{Tuple{O1}, O2}}` and `Vector{O1}`: 0 refusals, result `Vector{O2}`, not fully typed in a session.

**Probe B and C: the verifier's list, and `Core.throw_methoderror`.**
- The verifier's warnings (calls that only raise): 0 in every case of probes A, B and C.
- The session's sites: `push!(::Vector{Float64}, ::Float64)` 1 (`array.jl:1186`, `!==(::MemoryRef, ::MemoryRef)`), the same at `Vector{O}`; `setindex!` at `Dict{String, Int}` 5 (`convert(::Type, …)` below `fieldtype`), the same at `Dict{O, Int}`; `collect(::Vector{O})` 1.

**Probe C2: the statements `Core.throw_methoderror(f, args…)` in the code a closed check compiles,** each classed by whether a method applies at `Tuple{typeof(f), argtypes…}` (an argument's type read from the instance's signature where the cached code keeps no slot types).

| Entry | Instances read | Statements | No method at the types known | A split's rest |
|---|---|---|---|---|
| `findfirst(==(x), [1, 2, 3]) + 1` | 3 | 1 | 0 | 1: `+(::Union{Nothing, Int}, ::Int)` |
| `x + "a"` at `Int` | 1 | 1 | 1: `+(::Int, ::String)` | 0 |
| `sum(::Vector{O})` | 10 | 2 | 2: `+(::O, ::O)` in `add_sum`; `zero(::Type{O})` in `reduce_empty` | 0 |
| `sort!(::Vector{O})` | 6 | 1 | 1: `isless(::O, ::O)` in `lt` | 0 |
| `push!(::Vector{O}, ::O)`; `setindex!` at `Dict{O, Int}` | 5; 10 | 0 | 0 | 0 |
| hello: `println(Core.stdout, …)` | 28 | 0 | 0 | 0 |
| TraitTables A (the package's own column types) | 115 | 5 | 0 | 5: `nrows(::Column)`, `Compiled(::Column)` |
| TraitTables J (a column of a `Real` with no `Float64` method) | 120 | 9 | 2: `Float64(::Cents)` in `summarize` | 7 |

- `x === y ? 1 : 2` at two values of `struct O1 end`: the code is `return 1`. At `mutable struct M1 end`: `x === y`, a branch, two returns.
- `sum` and `push!` at the mutable stand-in: as at the singleton.

**Probe D: methods against proposed declarations:** the table of §5.2. Each method of the function in a session with the library loaded (Base, the compiler, LinearAlgebra, Dates, Random, Printf, SHA, Sockets, TraitWorld), inferred by plain inference at its own signature. 262 methods of `show`, 175 of `==`.

**The two helpers the tools start from:**
```julia
# rule 15's scan: the statements of a closed check's code that raise MethodError for a call no method takes
function no_method_statements(src::Core.CodeInfo, mi::Core.MethodInstance, world::UInt)
    out = Any[]
    spt = Base.Compiler.sptypes_from_meth_instance(mi)
    for st in src.code
        Meta.isexpr(st, :(=)) && (st = st.args[2])
        Meta.isexpr(st, :call) || continue
        f = Base.Compiler.argextype(st.args[1], src, spt)
        (f isa Core.Const && f.val === Core.throw_methoderror) || continue
        tt = Tuple{Any[argtype(a, src, spt, mi) for a in st.args[2:end]]...}   # an Argument: from mi.specTypes
        isempty(Base._methods_by_ftype(tt, -1, world)) && push!(out, tt)
    end
    return out
end
# a method's result at its own signature, against a proposed declaration (rule 10's verdict)
function own_result(m::Method, world::UInt)
    env = (ccall(:jl_type_intersection_with_env, Any, (Any, Any), m.sig, m.sig)::Core.SimpleVector)[2]
    mi = Base.specialize_method(m, m.sig, env)
    frame = Base.invoke_in_typeinf_world(Base.Compiler.typeinf_frame, Base.Compiler.NativeInterpreter(world), mi, false)
    return Base.Compiler.widenconst(Base.Compiler.ignorelimited(frame.result.result))
end
```
