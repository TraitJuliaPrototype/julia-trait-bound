# Alternatives considered

Designs that were tried, rejected or replaced, by topic. Each entry says what the design was, why it was not taken or why it went, the experiment where one measured it, and what took its place.

- The current design is the [references](../reference/README.md), with the rationale in [`../design.md`](../design.md). Nothing on this page is current unless it says so.
- What the work taught is in [the lessons](lessons.md).
- The order in which things happened is in [`../record/design-history.md`](../record/design-history.md) and [the project's context](../record/context.md). The documents an entry cites (plans, reviews, explorations) are in the attic, under the path given.
- An entry keeps the terms of its time. The decision log's superseded rows and the closed open issues are in their ledgers ([the record's index](../record/INDEX.md)).

## Contents

1. [What a trait is](#1-what-a-trait-is)
2. [Memberships and implementations](#2-memberships-and-implementations)
3. [Erasing: values, functions and what is compiled for them](#3-erasing-values-functions-and-what-is-compiled-for-them)
4. [The facts rule and G2](#4-the-facts-rule-and-g2)
5. [Ownership, pirates and strict mode](#5-ownership-pirates-and-strict-mode)
6. [Checks and messages](#6-checks-and-messages)
7. [Caches](#7-caches)
8. [Compiling ahead](#8-compiling-ahead)
9. [Changes to Julia, reverted or moot](#9-changes-to-julia-reverted-or-moot)
10. [Libraries and ports](#10-libraries-and-ports)
11. [Plans, claims and terms](#11-plans-claims-and-terms)

## 1. What a trait is

### Representations and projections, replaced by keys

**What it was (until s22, 2026-10-16).** An implementation projected the user's value onto a *representation*, by any projection, computed or copied, with a written inverse (`unproject`). Library code was compiled per representation, and per type only by choice. The research of `../record/other-languages-research-2026-10-16.md` (s22) describes this form in its "Ours" column, and counted "projection as an enforced position" as new.

**Why it went.** Computed projections copied, needed inverses and stale views, and packed several fields into one type.

**What replaced it (6c7f088, adopted s22, built s23): keys.** Code is compiled for what the bound can see: the receiver type, if any, and the declared fields' types ([traits §6.7](../../attic/writeup/reference/traits.md#67-what-compiled-code-is-compiled-for)).
- Forwarding to a field (`by f`) replaces projections.
- Computed and copying projections and `unproject` are removed. A computed projection is refused at the implementation with "computes a value" (`test/like.jl`; an `ImplementError`).
- A type whose data needs another layout is converted explicitly by the library ([traits §4.10](../../attic/writeup/reference/traits.md#410-types-that-only-convert)). The representation design did the same implicitly at the boundary, and so hid the copy and needed a written inverse.

**Withdrawn with it (s22):** the held/lens split, the exit check, and the re-entering `Dynamic` of the keys plan's sections 1 and 4 (`../explorations/keys-plan.md` §5), replaced by the reference layout. Checking held parts after each call upward is obsolete under the reference layout, and kept only for an opt-in copying layout ([`../open-issues.md`](../open-issues.md) §2.21).

**Also rejected:** one forwarding field per type, for every trait it joins. What a type means differs between traits.

**What remains of it.** The prototype's projection names and its `{R}` spelling (the receiver type as the trait's last parameter, `@trait ColTable{R}`, `ncols(r::R)`) are still accepted, and used in TraitWorld's precompile workload and many tests; they are to be deleted ([state §6.2](../state.md#5-the-target)). `experiments/interfaces` (the DataFrames and Makie prototype) uses computed projections and is pinned to TraitWorld before keys. `../explorations/makie-rewrite.md` and `../explorations/solvers.md` were written with representations, and each has a banner.

### Seven rules, then four, then three

- **Seven rules** until rev 1110 (2026-10-15), with interface packages ([`../design-findings.md`](../../attic/writeup/design-findings.md), header).
- **Four rules** (rev 1110 to s29): layering for calls, the boundary (rule 2), ownership (rule 3) and views and placement (rule 4). The "trait world" and "ordinary code" were worlds.
- **Rule 4, retired (s29, change 1 of `../reviews/2026-10-18-decisions-revisited.md`).** "Views and placement: compiled code is compiled against its owners' view and lives where the type was chosen." Both halves are Julia's own behaviour: what a call sees, and where compiled code lives ([traits §6.7](../../attic/writeup/reference/traits.md#67-what-compiled-code-is-compiled-for)). Rule 4's early binding had been meant as a deliberate choice, paying the price C++0x's `merge` and `copy` showed (Siek; prediction 10 of `../record/other-languages-research-2026-10-16.md`). Under the facts rule a stakeholder's later method breaks the fact and recompiles, as in plain Julia, so the prediction dissolves for methods, and "shared compiled code not inlined across packages" (prediction 9) dissolves as a rule.
- **"A trait module may not define a pirate"** became strict mode's refusal of a winning pirate, plus a lint.
- **Ownership's earlier wording (rule 3, s22):** owners are packages, and delegation is by the owner only. Today delegates are data for strict mode, marked transitional; extensions count as their parent; a pirate is judged by the method's own signature (s27, decision 2).
- **Today:** three rules: facts, ownership, the boundary ([the facts mode reference](../reference/facts.md)). The ownership section's long form in the old notes is stated by [facts §1](../../attic/writeup/reference/facts.md#terms), [the rationale §2](../design.md#2-the-argument-in-four-steps) and [traits §10](../../attic/writeup/reference/traits.md#10-who-may-implement-pirates-strict-mode); Lemma O is in `../explorations/wrapping-by-facts.md`.

### Named implementations by module, deferred

**What was adopted (the user: "Liberal it is").** Named implementations by module, `via(M, x)`: anyone may write one, it is used only where a caller names it, witnesses are carried by the value ("ColTable via Fast"), and ambiguity surfaces at the call.

**Deferred (s29, change 6 of the decisions review)** until traits are in the type system (Julia piece 7). The simplest `Dynamic`, and membership as subtyping, have no place for a witness inside the value. The preferred form, when it comes, is a value-level wrapper that conforms, a newtype: `Via{Fast}(x)` ([traits §15](../../attic/writeup/reference/traits.md#15-named-implementations)).

**Rejected: selecting implementations by imported scope,** as Scala's implicits do. An entry is compiled once and does not know its caller's module.

### Seeing a value through another trait: trait casts, or tuples of traits

- **What it was:** a function kept at one signature was the same function at another: passed to a `Callable` bound of another signature, it was seen there with its attribute, unchecked until its first call (W-18, mine, confirmed with open issue 39). A kept value of one trait passed to a bound of another was seen through it where its object conformed, without a rule saying so.
- **The options (2026-10-21):** (a) *trait casts*, the user's name: seeing a value through another trait as one casts between abstract types, the attribute kept, checked at the cast; implicit at a bound, or explicit by a kept form's constructor; (b) a value enters through every trait it will be seen through, as a tuple of traits, and is seen through those only.
- **Decided (the user: "Trait casts sound like a possible future extension then … We could define a tuple of Traits as a valid Trait"):** (b). A trait cast stays a possible direction (traits §6.9, Optional). The reasons: entering through a tuple covers the cases met (TraitDifferentialEquations' right-hand side at two signatures); a trait object inside bounded code may hold only the parts its traits see, so a cast there could fail for reasons the code cannot see, and the code compiled for it covers only its traits, which definition checking relies on.

### Level 2 of unification: options not taken

W-83's level 2 makes a bounded method a Julia method at its set: one dispatch. U6 (E-252) showed that a membership declared in a package extension can arrive after code that depends on it was compiled, in every precompile mode. So a call compiled at a non-member `S` may later have to reach a bounded method. [Open issue 136](../../attic/writeup/record/issues-closed.md) listed five answers. The user chose (e) on 2026-10-29 ([compiler §7.1](../../attic/writeup/reference/compiler.md#71-memberships-and-dispatch); [decisions](../record/decisions.md) §5): a negative membership is never folded, and such a call carries a guard. The options not taken:

- **(a) Memberships are definitions in full,** dispatch facts that invalidate what a method at the member's signatures would, with image edges verified against memberships at load. Not taken: "an implementation invalidates nothing" would weaken to "an implementation invalidates only what a stakeholder's method would", memberships would need edges in Julia, and soundness would rest on the coherence rule. Under (e) the guards cost nothing measurable: 7 sites over five sessions, none in a loop and none in bounded code; a cell per (type, set) is hoisted out of loops (E-259).
- **(b) No membership in a package extension.** Not taken: it excludes the arrangements that work too, the 20 memberships in extensions that E-253 counts (`InlineStrings` columns, `PooledVector`, `CategoricalVector`), and the pattern of an implementation in the trait owner's package extension ([traits §10.1](../../attic/writeup/reference/traits.md#101-who-may-implement)), which would need a dependency or a newtype.
- **(c) Memberships in packages as dispatch facts, memberships in extensions decided at run time.** Not taken: two kinds of membership again, for extensions only.
- **(d) Today's two tiers for dispatch** (an entry at `Any`, membership decided at run time), with level 1 only. Not taken: the simplifications of level 2 (the entries and untyped fallbacks of lowering L-3, L-47, L-50) would stay out of reach.

### The unified build: options not taken

The unified design is built on branch `unified` from an earlier attempt's branch `oc-build`, by [the synthesis plan](../../attic/writeup/plans/2026-11-05-unification-synthesis.md) (the user, 2026-11-06, decisions 1–13; [decisions](../record/decisions.md) §5). The options not taken, with the reason:

- **Rebuild from upstream with the earlier attempt as reference only.** Not taken: it would pay again for the findings of the attempt's notes (the self-described bit groups, the supertype hook in `jl_set_datatype_super`, the `obviously_disjoint` short-circuit, the inference world, the GC roots), with 2,627 lines and 22 gates already there. The audit (W-97) decides file by file instead.
- **Memberships composed by `isa`, intersection and dispatch, with `<:` reading direct entries only** (the attempt's form). Not taken: `<:` was not transitive across memberships and `isa(x, T)` could differ from `typeof(x) <: T`. The design composes in every one of them ([compiler §7.2](../../attic/writeup/reference/compiler.md#72-memberships)).
- **Every membership explicit, the runtime deriving none** (decision 4 of the synthesis plan, adopted 2026-11-06, replaced the same day). A type would have been a member of a supertrait only by its own entry, and generic implementations and families over abstract types would have needed entries written per member (open issue 140 as first written). Replaced by transitive membership: the user (2026-11-06): "I have reconsidered explicit membership. It must be transitive. So A <: B <: C has to imply A <: C. I have never seen a type system that doesn't have that."
- **One world bump for a membership that also sets the declaring task's world from C.** Not taken: two protocols where methods have one, and C writing a task's world. A membership follows the method-insertion protocol, and `@implement` lowers to `Expr(:latestworld)` after it.
- **C7 per match, in `ml_matches`** (the exploration's D5 form, a flag per match). Not taken: `type_morespecific_` can order a closed type before an open set at a position, so the ambiguity tools and the insertion walk work unchanged; the attempt's count on the patched build (to be re-run as E-260) found the flag placement reaching 92–99 % of a function's dispatch entries at a bounded method's definition.
- **An intersection that over-approximates for open sets** (the exploration's §2.3). Replaced by three layers ([compiler §7.2](../../attic/writeup/reference/compiler.md#72-memberships)): an over-approximating intersection gives the method table's visitor matches outside the method's signature, and the inliner's union split then takes a bounded method's branch for non-members (the review's H2).
- **Result edges that revalidate without a slot** (the exploration's D3). Not taken: a static call binds the callee's machine code, so a kept caller would keep calling the invalidated callee's code (the review's H1). The slot is Optional ([compiler §7.7](../../attic/writeup/reference/compiler.md#77-the-code-slot)).
- **The second owner kept as the product setting's design** (the review's fallback for D3). Not taken: its cost in the ports' sessions, Base's facts copies (open issue 125: 0.24–0.34 s per session). What its replacement, one CodeInstance per MethodInstance and policy, costs instead, measured on today's build: a session of loads pays 0.2–0.3 s with the code slot and 0.7–1.0 s without it (E-265, the forks; the loss is a package's facts code on its own plain methods); images that keep plain code satisfying G2 keep 50–92 % of what the facts copies of Base held (E-266). The boundary flag is the second owner per method where a package needs it ([draft compiler §2.2](../reference/compiler.md#22-the-method-flag)).
- **The facts policy switched by an environment variable, with marks in session dictionaries.** Not taken: the marks must survive into package images from the first package compiled by facts; the module option and the method flag are saved with the method.
- **Rebasing the unified build on Julia 1.14 after the compiler stage.** Not taken: the user (2026-11-06): "we stay on 13.2".
- **Offsets in the key** (the exploration's D2 option). Not taken: two members with one field type at different offsets would get two keys; the key holds types, and the boxed adapter reads offsets from a table ([compiler §7.5](../../attic/writeup/reference/compiler.md#75-keys-attributes-and-the-check)).
- **Refusing methods at open sets until guards exist** (the review's H4 option (b)). Not taken: the replay of the insertion walk at a membership is less code and measures what a membership costs ([compiler C-18](../reference/compiler.md#deviations)).
- **`Callable`'s `Dynamic` form on `OpaqueClosure`** (the exploration's D7). Not taken: an opaque closure fixes one source method and one world; a form that follows the caller's world re-creates the `:caller_world` thunk (the review's M9). To revisit if a measurement names a cost of the thunk.
- **A trait's parameters covariant, or each parameter's variance derived from the trait's contract** (open issue 141; covariance was the user's first lean, derivation my proposal). Not taken: covariance for every parameter is unsound where the contract consumes the parameter (a call the check accepts fails at run time on a narrower member), and both forms give traits a rule abstract types do not have. With unification one rule holds for both: invariant parameters, `X{<:T}` and `X{>:T}` at the place of use (the user, 2026-11-06: "If we unify Traits and AbstractTypes, then we should follow that rule.").

### Traits as abstract types: options not taken

The references ([`../reference/`](../reference/README.md), W-105, adopted 2026-11-06) describe the design with traits as abstract types (the user, 2026-11-06). These are the options of [the analysis](../../attic/writeup/plans/2026-11-06-traits-are-abstract-types.md) §4 not taken.

- **The unified design beside the current one in each reference** (Q1 (b)). Not taken: the user asked for a new reference written from the ground up (2026-11-06).
- **Open methods at traits refused everywhere** (Q2 (b)). Not taken: a method on an abstract type may do anything with its argument; the user chose the classification with `bounded` as an option (Q2 (a)).
- **Classification only, with no refusal anywhere** (Q2 (c)). Not taken: a library loses the guarantee that its functions are shared.
- **Intersections by derived entries,** a `TypeName` per pair with an entry declared whenever a type joins the second (Q5 (b)). Not taken: a product of memberships to maintain and redeclare; the user chose the type constructor `All{X, Y, Z, …}` (Q5 (a)).
- **No anonymous intersections,** every combination a named subtrait (Q5 (c)). Not taken: several traits at one argument and `Callable` at several signatures would need other forms.
- **Field mappings served by a method of `getproperty` at the trait** (Q7 (b)). Not taken: a type's property names are its own, so two traits mapping one name differently conflict, and plain code would see the mapping. No port declared a mapping. The user chose stored fields of the declared name (Q7 (a)).
- **Declared fields read through the trait with another spelling than `.`** (Q7 (c)). Not taken: `t.f` is how Julia reads a field.
- **`struct S <: X` checked at its first use, or at its module's end alone** (Q8 (a), (b)). Not taken: the user (2026-11-06): "declared membership stays as a design goal"; the membership is declared and checked by `@implement X S`.
- **`Dynamic{X}`, `Compiled{X}` and `Kept{X}` as Core types, members of `X` by a rule of subtyping** (the unified branch's form). Not taken: `Compiled{X}` is a member's own value and `Kept{X}` a field typed `X`; `Dynamic{X}` is a member by an ordinary membership, so intersection and dispatch need no special case (mine, P-5).
- **Dispatch that looks through `Dynamic{X}` to the object's other traits.** Not taken: value-dependent dispatch outside the type system; Rust's `dyn` and Swift's `any` are usable through their own trait only, and `Dynamic{All{X, Y}}` names both (mine, P-5).
- **Casts as marker values that pass dispatch** (`compiled_for(x)` a wrapper that is a member of every trait its object is in). Not taken: it needs a wrapper transparent to subtyping, and the method would receive the wrapper, not the value (mine, P-4).
- **A family's equation evaluated on its pattern at the declaration** (open issue 140's earlier proposal). Not taken: the family states the instance itself, as Rust's generic `impl` states an associated type, and each member's check compares it with the equation (mine, P-16).
- **`Callable{A, S}` with every type a member,** each call checked (the draft's first form of P-7). Not taken: dispatch could not choose among methods by a function's signature; the user (2026-11-06): "I think we need dispatch to pick by signature". Memberships derived from the method table took its place.
- **`Callable` as a wrapper the caller builds,** `Callable{A, S}(f)`. Not taken: a plain function would meet no `Callable` argument without it.
- **One fallback for the attribute everywhere,** `Compiled` (Julia's rule) or what the caller knows (the first-seen rule). Not taken: the user (2026-11-06): "falling back to first seen is better for trait modules, falling back to compiled is better for plain Julia"; the fallback is the scope's.
- **`Callable`'s result type by plain inference of the call,** derived on demand inside subtyping (the draft's form of P-7 until the reviews of 2026-11-06). Withdrawn: an inferred result changes with any callee's methods and with inference's limits, so a load of an unrelated package could change which method a call selects (against G1); and `jl_subtype` cannot run inference, under the runtime's locks and inside method insertion. Both reviews found it ([the prototypes'](../../attic/writeup/reviews/2026-11-06-unified-reference-prototypes.md) H1, [the work plan's](../../attic/writeup/plans/2026-11-06-work-plan-under-the-draft-reference.md) weak point 1). The choice among the remaining forms is open issue 143.
- **`bounded` off by default in `@trait_module`, opt-in per method or module** (the prototypes' review, H2). Not taken: the user (2026-11-06): "For trait modules bound Vs open, the idea at some point was that exported methods must be bound and others can stay internal. But I really don't have a strong preference right now if we default to boundedness for trait modules as long as there is a switch." A method that is open on purpose says so with `@open`, so every unmarked method of a trait module keeps the guarantee that its code is shared.
- **`bounded` for exported methods only,** internal methods free to be open (the user's earlier idea, in the same words). Not taken for now: the default with a switch covers it, and the user has no strong preference. A census of the ports' methods at traits, exported against internal, would show which rule needs fewer marks.
- **`Callable`'s result type from a method's declared result** (open issue 143 (a); the prototypes' review's proposal) and **from inference at run time, stored outside subtyping** (143 (b)). Not taken: the user (2026-11-06): "For Callable S go with checked on return. Keep it simple." Declared results would keep most functions out of `Callable{A, Float64}`; inference would make the method chosen depend on inference's precision.
- **`Dynamic{Column}`, with the trait's parameter open, a member at no instance with its results `Any`** (the prototypes' review, M1). Not taken: under invariance it is a member of no instance of `Column`; `Dynamic{X}` names its parameters, as Rust's `dyn Iterator` names its `Item`, and members with different parameters share a `Vector{Column}`.
- **`HasProperty{N, R}` as an operation `property(x, Val(N))`, with `x.N` lowered to it** (the prototypes' review, M4). Not taken: lowering cannot know a value's trait; `getproperty` at a constant name is already the operation inference sees.
- **Keys stored in membership entries, computed by the library; a member hook that returns a pattern member's key at run time** (the draft's first form of P-12 and P-18). Replaced: the runtime computes keys from the entry and the contract, so a key needs no Julia code, inference knows every key, and `S <: TraitKey{…}` changes only with the membership's worlds.
- **The attribute bits through a new generic call, `jl_apply_generic_attr`, with the dispatch caches keyed by bits** (the draft's first form of compiler §6.3). Replaced: bits travel only through `Core.attributed_call`; Julia's generic call and its caches stay unchanged (the work plan's review, S6).
- **Casts recognized by their binding, or written as a macro at the call** (the work plan's review, weak point 7). Not taken: lowering cannot resolve a binding, and `ccall` is the precedent for a name the front end reserves.
- **`Callable`'s memberships by a query of `F`'s method table inside subtyping, memoized per (`F`, `A`), a query that reaches itself answering no** (the draft's mechanism for P-7 until E-267). Replaced by `F`'s methods read as its memberships (P-30): in an emulation the memo's answer for `q(p)` depended on which question the session asked first, the memo needed a walk at every method definition, and the membership changes inside method insertion, under its lock, in a world not yet published (E-267).
- **Keys as a stage of the plan before guards and `Callable`** (the work plan's N5). Replaced by Optional (P-29): the user (2026-11-06): "Adopt, keys as optional is approved", on E-263 (4 of 148 memberships in the ports share a key). Whether the design commits to the guarantee keys give is open issue 146.

### W-114, the surface: options not taken

Choices made while building W-114 (2026-11-07), each recorded in [the decision log](../record/decisions.md) §9 as mine and listed in [open issues §1](../open-issues.md#3-the-agents-choices) as input to the synthesis.

- **Fully typed mode by a prologue the library's macro adds to each method,** a flag per signature checked at every call. Not taken: the mode for a module (`@enforce_fully_typed @trait_module`) cannot reach methods written after it without rewriting the module, and the prologue costs every call. The compiler finds the fault and puts a check only into code that fails ([compiler §2.7](../reference/compiler.md#27-fully-typed-mode)).
- **Fully typed mode raising when the code is compiled,** from `code_typed` (the earlier attempt's acceptance case `AC_16`). Not taken: the compiler cannot raise while it compiles for a call; the code raises when it runs at the signature.
- **`Solvable` by a new function `solve!(F, x, b)`,** with a block for every `Factorization`. Replaced by LinearAlgebra's `ldiv!`: `solve!` is the SciML demonstrator's and CommonSolve's name, and the block claimed `Eigen` and `Schur`, which cannot solve ([the review](../../attic/writeup/reviews/2026-11-07-basetraits-choices.md) H2).
- **`mul!` as the linear operator's operation.** Replaced by BaseTraits' own `apply!`: the trait's method at the set hid `mul!`'s untyped fallback for every matrix, and its insertion invalidated LinearAlgebra's code at each load (E-281).
- **`BoundedText` by a bound per value for every type.** Not taken: it undid the constant per type of decisions §3 (2026-10-28) and open issue 109's measured case ([the review](../../attic/writeup/reviews/2026-11-07-basetraits-choices.md) H1).
- **`Keyed`'s `get` with a default of the value type,** `get(d, k, default::V)::V`. Replaced by `get(d, k, default::D)::Union{V, D}`: the value type invites sentinels, and `get(d, k, nothing)` fell outside the contract ([the review](../../attic/writeup/reviews/2026-11-07-basetraits-choices.md) M2).
- **`Resizable` as shrinking alone.** Replaced by `Resizable{T}` with `push!`: growth by a value is what the ports need first, and the prior art never grows without a value ([the research](../record/collection-and-linalg-traits-research-2026-11-07.md) §1.2, §1.4).
- **The trait's method typing every further argument that names a parameter.** Replaced by typing only an argument that binds an input: a parameter the receiver fixes made `Keyed`'s `haskey(d, k::K)` tie with Base's `haskey(d::AbstractDict, k)` for every dictionary ([lowering §2](../reference/lowering.md#2-trait)).
- **The trait's method passing a call it hides on to the member's untyped method, by `invoke`.** Not taken for now: on the error path the `MethodError` names the `invoke`, and the method at the set still invalidates the fallback's callers at each load; such a member is refused at its check instead ([open issue 150](../open-issues.md#2-design)).
- **Method matching reading the recorded interferences for a pair with one method at a set.** Replaced by asking the pair in the query's world: a method at a set and one at a type that later joins it were disjoint at insertion ([compiler §5.2](../reference/compiler.md#52-specificity)).

### A required operation as the trait's method, replaced (2026-11-15)

- **What it was:** `@trait` defined a method at the trait for every operation and arity. It carried the operation's declared result, with a flag that it covers every member, which inference read at a receiver typed by the trait. It forwarded for `Dynamic{X}`, held a default's body, and otherwise raised `OperationError`. A further argument was left untyped unless it bound an input, so that a member's own method won.
- **Why replaced** (the plan's D-4, confirmed by the user's adoption of the plan, 2026-11-15; P4 of [the review](../reviews/2026-11-15-conceptual-design.md)):
  - The contract had two homes: the entries on the trait's `TypeName`, and a method at the trait per operation (the review's R3).
  - For an operation that is Base's function, the method sat at an open set on Base's function. The library's late load ended 201 plain instances, every one through such a method; the same operations' methods at the box alone ended none (E-394; GT-11).
  - The method hid a member's own method that takes any receiver (`mul!(C, A, B)`), so a rule refused such a member, and BaseTraits took a function of its own, `apply!` (open issue 150; E-281).
  - A forwarding member needed methods of its own beside it (open issue 178 (a)), and a call outside the declared signature reached it and needed an error type of its own (`OperationError`).
- **What replaced it:** an operation without a default is an entry of the contract and no method; inference reads the declared result from the entry; a call dispatches to the member's own method; `Dynamic{X}` forwards by methods at `Dynamic{<:X}`; a default stays a method at the trait ([traits §4.1](../reference/traits.md#41-operations), [compiler §4.1](../reference/compiler.md#41-sets), [lowering §2](../reference/lowering.md#2-trait)).
- **Its cost:** a call outside the declared signature raises Julia's `MethodError`, with the contract's hint, where `OperationError` named the operation itself. E-385's fifteen mistakes are the control.
- **Not taken:**
  - *The trait's method kept, with a mark that it serves no member* (open issue 158 (a), built on `unified` 40401f67d8): its insertion still met every call at a plain abstract type that a member's subtype could reach (E-394).
  - *BaseTraits' operations as functions of its own* (GT-11's proposal (b)): a member's own `length` and `iterate` would no longer serve them.

### Keys in the language's core, moved to the optional extensions (2026-11-15)

- **What it was:** keys stood in the language's chapter on compiling as one of three ways to compile an argument (per type, per key, once), with the key's definition, its type `TraitKey`, the calls from code per key, the calling convention, the adapter and the field-offset intrinsics in the compiler's chapter, and two rows of fact signatures. They were Optional, built late, and no rule depended on them. `like`, `withfields` and forwarding with `by` stood beside the core forms, conveniences from the time of keys.
- **Why moved** (the plan's D-14, confirmed by the user's adoption of the plan, 2026-11-15; P7 (e) of [the review](../reviews/2026-11-15-conceptual-design.md); the synthesis' decision 2): four of 148 memberships in the ports share a key (E-263); keys took the opening of the chapter a newcomer reads to learn how arguments are compiled (G-8); the user had made them "purely a performance optimization" (2026-11-11).
- **What replaced it:** [the page of optional extensions](../reference/extensions.md), §1; a pointer where each section stood; the conveniences said to be the library's ([traits §5.5](../reference/traits.md#55-forwarding-with-by), [§6.5](../reference/traits.md#65-results)).
- **Not taken:** *keys dropped from the design:* the user kept them, to build late (2026-11-06: "Keep them optional and build them late"), and open issue 147's use case waits for them.

### A trait written with its parameters open, not erased: replaced (2026-11-15)

- **What it was:** a method at a trait that erases by default, written with the trait's parameters left open (`c::Column`, `c::Column{<:Real}`), was no erasing argument: the box needs the trait's parameters, and the signature did not give them. The argument took a plain member as it is.
- **Why replaced** (open issue 204, mine, 2026-11-15, decided by the main session for the fifth wave): the trait declares that its methods are compiled once, and its default applies to anyone who writes a method. Julia reads `f(c::Column)` as `f(c::Column{T}) where T`, so the two spellings are one signature and should compile alike. TraitTables' `summarize(c::Column, name)` was compiled for each member type (on `next`, at the trait by the attribute's instance) where `c::Column{T}` was compiled once per instance (E-440).
- **What replaced it:** the forwarder takes the open parameters as static parameters of its own and boxes at the instance the member is in; where an open parameter is an input, the argument takes the plain member as it is ([traits §7.8](../reference/traits.md#78-erasing-by-default-the-forwarder), [compiler §6.3](../reference/compiler.md#63-the-forwarders)). E-497.
- **Not taken:** *a refusal of the open form at a trait that erases* (an error asking for `c::Column{T}`): it would make a spelling Julia treats as equal an error.

### Further options not taken

- **Trait bounds that compete with types,** ranked like abstract types. Rejected: the conflict would surface only in an application that loads both packages.
- **Hidden type parameters** for fields declared by bounds: a struct implicitly parametric in the types of fields declared by bounds. Rejected as un-Julian (the user, 2026-10-16: "Hidden type parameters seem antithetical to Julia"). Reopened and confirmed (2026-10-22, open issue 54): what a hidden parameter saves is mostly printing, which Julia's `{…}` in stack traces already shortens; it costs reading performance off a type (two values that print one type have different types; `Vector{P}` looks concrete and boxes). The writing cost is met by declaring the parameter at its field ([traits §7.4](../../attic/writeup/reference/traits.md#74-a-struct-parameter-bounded-by-a-trait)).
- **A field's constness that depends on the implementing family** (open issue §2.5). Not taken: it adds a rule; two traits, the writing one a subtrait, say the same (Rust's `Index` and `IndexMut`).
- **A trait without input parameters:** a type conforms at one value of each parameter. A callback type that serves every problem, and an algorithm that names its integrator per problem (Rust's `Algorithm<P>`), could not be written. The answers within that rule were a driver bounded by both traits at shared parameters, or the type stating its problem's types ([the pushback log](../../attic/writeup/explorations/ndport-pushback.md), W34-1, W34-10). Replaced by input parameters ([traits §3.2](../reference/traits.md#32-parameters)).
- **Associated types beyond the first-order form:** bounds between parameters solved symbolically, and type functions in a declared result (`promote_type(T, U)`). Not taken: symbolic reasoning about associated types is where Rust and Swift paid ([the exploration](../../attic/writeup/explorations/associated-types.md); [the equations plan](../../attic/writeup/plans/2026-11-09-compiled-once-equations.md) §3.3). A parameter has an equation or is stated ([traits §3.2](../reference/traits.md#32-parameters)).
- **A key as a type of the type system,** `Keyed{X, R, F} <: X`. Not taken: Julia refuses an abstract type below a set by declaration, so it would be a special case in subtyping, intersection, specificity and the compilation signature ([the review of the build exploration](../../attic/writeup/reviews/2026-10-29-unified-build-review.md), M3). Keys are an optional extension.
- **The problem as the trait** (a trait of the fields `u0`, `tspan`, `p`), in the ODE demonstrator. A fresh-eye proposal put the trait at the model and kept the problem a record: data is no behaviour ([fresh ideas for SciML](../../attic/writeup/plans/2026-10-28-fresh-ideas-sciml.md) §1.3). Not adopted; recorded for a second port.

## 2. Memberships and implementations

### Overrides: followed or refused

The consistency review of s27 found two statements in conflict: "refused" (the keys design, `check_overrides`) against "a fact that recompiles to the new method" (rule P, wrapping by facts). The options were to drop the refusal under rule P, or to keep it as a declared-API rule with a corrected justification. Decided in s27 (decision 4; the user: "restart only for now (though Julia now allows struct redefinition! so might revisit this later)", "Refuse on load is fine"): refused, because the key would change and kept values hold the old one; family members fixed at first use; refusal at load accepted; a restart for interactive changes. The "at checkpoints on stock" clause went with stock support (s29, change 8).

### Open issue 164 and finality: options not taken

[Open issue 164](../../attic/writeup/record/issues-closed.md) (a stream's type that plain code specializes on) and the flagged item "A membership invalidates nothing" (proposal (d), [the review of 2026-11-08](../../attic/writeup/reviews/2026-11-08-issue-158-guarantee.md)), decided by the user on 2026-11-09. 164 is decided as `IO`'s contract on the closed type, Base's eraser `IOContext{IO}`, and erasing by the author ([traits §9b](../reference/traits.md#9b-streams-io)).

- **The port's eraser without the split** (164 (a) as proposed): DataFrames' `show` passes the stream on as `IOContext{IO}`, Julia's own. Measured (E-323): the step 0.081 s against 0.175 s. Without the split, the eraser costs 4.2–5.3× on code that writes a byte or a short string per call (E-328). Taken in Base's form: the eraser's operations on its stream split, by `IO`'s contract.
- **A workload at the REPL's stream** (164 (b)): covers the REPL only.
- **A trait that models a plain abstract type and names its eraser** (164 (c)), so that `Dynamic{X}` of it is the eraser's value: not taken now. Base names the eraser and the author uses it; the attribute at a closed type with a contract is the plan's rule 4, Optional.
- **`IO` an open set from Core's build, compiled once by default, Julia's own streams included** (164 (d), the user's decision of 2026-11-09 morning, built as W-129 (b) on `unified` b133374e9d): every method typed `io::IO`, Base's included, one instance for every stream; traits §7.5's exception for Julia's own types not applied to `IO`; `IO` closed after load; `Dynamic{IO}` a member by Base's entry, forwarding twelve operations; defaults for `eof`, `isopen` and `close` that raise. Replaced the same day (the user: "Go with the Fable plans recommendations"; [the plan](../../attic/writeup/plans/2026-11-09-io-alternatives.md)) by the contract on the closed type. The reasons:
  - *Speed:* plain code that knew its stream ran the instance shared by every stream. E-330: E-328's workloads 2–24× vanilla's, the sessions 3–5×. After E-331 to E-333: 1.0–3.4× (`show` of a vector 3.4×; `write(io, ::Char)` 4.4× until declared `@specialize`). After E-336: the goal's task 3.46–3.63 s against the early build's 2.49–2.56 s at the same load ([evidence](evidence.md)).
  - *Erasure at the kernels:* traits §7.10 places `Dynamic` at large code with many members behind it. Base's methods at `IO` are the kernels, and were restored one `@specialize` at a time (ten in Base).
  - *Machinery for `IO` alone:* finality, a final negative at an unmet intersection, the raising defaults, the conversion of unchecked members' results, and ahead a visible change of `IOContext`'s type (open issue 166 (d)).
  - *The guarantee:* [facts §13.1](../reference/facts.md#131-the-product-setting) ("Plain code keeps all of Julia's behaviour") had no exception for it. An instance shared by every stream carried invalidation to callers that knew their stream (E-336's case: TranscodingStreams' `seekstart`).
  - *A leaky box:* `Dynamic{IO}` forwarded twelve operations; `displaysize` and `mark` took the default's path (the plan §2.4).
  - *Unmeasured benefit:* 164's `show` step was 2.0 s on E-330 against 0.19 s before, and was not measured on the later builds.
  It found general faults, which stay as rules: dispatch's lookup at an unmet intersection (E-331), the firewall at a split's branches (E-332), the conversion at a call through a trait (E-333), the final negative at an unmet intersection for a set closed after load (E-334), the typemap's listing at the set's position (E-335), backedges that keep the call's signature (E-336).
- **A call through a trait converting a member's result to the declared result** (open issue 168 (a), E-333, `unified` 0c836f3ef6; mine, 2026-11-09), and **`IO`'s declared results** (`write` and `unsafe_write` `::Int`, `read` `::UInt8`, `haskey` `::Bool`): replaced on 2026-11-10 (open issue 171, E-340). The conversion lived where inference made the split, so a value depended on what inference knew: a stream's `UInt` count came back an `Int` through a value typed `IO` and a `UInt` through `Any` or in the interpreter; with constant propagation reaching the member's method, compiled code returned a value its type excluded. A closed type's members are unchecked, so no result can be promised for them. Now: asserted, never converted, and a closed type's results `Any` ([traits §7.9](../reference/traits.md#79-operations-on-a-value-the-code-knows-only-by-its-trait), [compiler §7.1](../reference/compiler.md#71-the-rule)). Not taken: the conversion in the member's own method (171 (c)), which changes plain methods' results; Base's counts made `Int` with an assertion at `IO` (171 (b)), which still raises by inference in plain code.
- **Dispatch's lookup leaving out an unmet match at every set** (E-331, `unified` 43c222c751; mine, 2026-11-09): a match met only at an intersection no type of the world is in, read from entries, left the lookup where a covering match existed, so `describe(::ColTable)` against `describe(::AbstractString)` was static. Replaced the same day ([the performance review](../../attic/writeup/reviews/2026-11-09-performance-day.md), H2): `Callable`'s members are methods, so `All{AbstractString, Callable}` counted as unmet while a type was in it, and compiled code answered where dispatch raised the ambiguity (G1); at an open set the drop recorded no cell, a folded negative. The match now stays at an open set and leaves only at a final pair ([compiler §5.4](../reference/compiler.md#54-the-ambiguity-report-at-a-membership); C-82; open issue 172).
- **Finality by ownership for every trait** (proposal (d) as reviewed): a negative final once its declarers have loaded, for every trait. Not taken: the user (2026-11-09): "Finality should be opt in." Every trait keeps "a membership invalidates nothing" unless its author declares it closed after load ([traits §3.4](../reference/traits.md#34-open-and-closed)).
- **Sealed membership** ([PE-19](../record/performance-explorations.md)): a negative final where every membership is declared with the member's definition or in its own package. Replaced by closed after load, which restricts no declarer and settles the answer by time.

- **A member's check kept by other means** ([traits §5.10](../reference/traits.md#510-checks); [the plan](../../attic/writeup/plans/2026-11-10-recheck-at-redefinition.md) §4, [its review](../../attic/writeup/reviews/2026-11-10-plan-review-recheck.md); mine, 2026-11-10). Not taken:
  - *Invalidate the member's check and check again at its next use:* the next call through the trait raises `ImplementError` in place of `TypeError`. The same failure, later, away from the definition that caused it.
  - *Warn only:* the call through the trait still raises later.
  - *The assertion alone* (traits §7.9): a contract checked once does not keep holding.
  - *Infer the call after the method is inserted, and delete a refused method:* cannot run in the image hook (an image's methods are not in the table there) nor while a package is precompiled (no deletion then); it spends two worlds and the old method's compiled code on every refusal. Inferring the new method itself before it is inserted has none of these costs.
  - *A result inside the declared one as the only test:* inference answers `Union{}` for an ambiguous call and for a call with no method, so a method that made the operation ambiguous at the member would pass. The ambiguity is refused first.
- **The records of an image's membership kept or made otherwise** ([lowering §11](../reference/lowering.md#11-checks-errors-and-what-images-keep); [the plan](../../attic/writeup/plans/2026-11-10-w130-records-at-load.md) §5, [its review](../../attic/writeup/reviews/2026-11-10-plan-review-w130.md) L2; mine, 2026-11-10). Not taken:
  - *Made at the package's load callback:* the callbacks run after a whole dependency chain of one `using` has loaded, so an image loaded in the same chain meets no record in the image hook.
  - *Made in the image hook from the image's memberships:* the hook runs before the image's memberships and methods are in force, so no serving method of the image's own members is found there.
  - *Kept in the image* (a record carried by each entry as plain data): replays the build's check exactly, but needs a new field on the entry and the image format; making them again reads the same inputs, the membership and the contract.
  - *The check run again with inference:* `check_member` infers at a custom `getproperty`, warns again, and leaves no record for an operation it finds a problem with; the records are a walk without inference.
- **The ambiguity report's search, otherwise than each method asked at the member** ([compiler §5.4](../reference/compiler.md#54-the-ambiguity-report-at-a-membership); [the plan](../../attic/writeup/plans/2026-11-10-c78-report-at-declared-supertypes.md) §4, [its review](../../attic/writeup/reviews/2026-11-10-plan-review-c78.md); E-347; mine, 2026-11-10). Not taken:
  - *Pairs of the member's sets,* each pair's methods of one function compared (the search as first built): it misses a tie with a method at a closed declared supertype or at `Any`, a set reached through the declared supertype, a superset's method, and a joint method at `All{X, Y}` tied with a third set's.
  - *The declared supertypes as a third list beside the pairs:* covers a method at `A` but not one at `Any` or at a union, and doubles the loops.
  - *`ml_matches`' own ambiguity flag:* it says that the matches are ambiguous, not which, and counts a match that covers the member only through a set the member is not in.
  - *Every match counted, also one through a set the member is not in:* BaseTraits' own set-in-set and pattern memberships become findings, and strict mode refuses TraitWorld's precompile (the review's H1).
  - *Left to the call:* the call raises the ambiguity, and strict mode's promise at a membership does not hold.
- **A tie with a method at `Any` refused at the second method's definition** (`h(::X, ::Integer)` against `h(::Any, ::Int)`; the review's M2; decided under the instruction of the user, 2026-11-10: "Make decisions where there is a principled option. Continue with the work."). Not taken: a second rule at a second place for one kind of tie, and a refusal of a pair Julia accepts while the set has no member. The report at the membership is needed in any case, for the methods of modules that are not trait code and for a method defined before the set. The tie is found like every other, at the membership that makes it reachable; a package's tests find it before any member exists with `Test.detect_ambiguities`.
- **A member by its definition marked otherwise than by an entry** ([traits §5.2](../reference/traits.md#52-with-the-types-definition); [the plan](../../attic/writeup/plans/2026-11-10-w131-declared-subtype-entry.md) §4, [its review](../../attic/writeup/reviews/2026-11-10-plan-review-w131.md); mine, 2026-11-10). Not taken:
  - *The receiver recorded on `S`'s `TypeName`* (lowering §3 as it stood): a second kind of membership record beside the entry, with its own slot and image field, read by every reader of entries.
  - *A module-owned list of the package's members by definition,* written by the macro into a global the image keeps: a library-side shadow of the runtime's entries, and the ambiguity report and strict mode still miss the form.
  - *No entry, the form uncovered:* its image's check is not kept, an abstract member's subtypes are never checked, and the report misses it.

### A membership invalidates nothing (replaced 2026-11-11)

- **What it was:** a committed guarantee (the user, 2026-11-06): no membership ever ends compiled code. Kept by never relying on a non-membership at an open trait: a guard on every call a later membership could change, its result joined with the shadowing method's, and no fold of a negative `isa`. A trait's author could opt out per trait (`@closed_after_load`, 2026-11-09).
- **Why replaced** (the user, 2026-11-11): only the trait's owner or the type's can declare a membership without piracy, so a later membership is a stakeholder's change or a pirate's, which G2 allows to invalidate. The guarantee's price was paid by code that uses no trait (GT-1, GT-9, GT-11; open issue 158's `@inferred` failures).
- **What replaced it:** a membership invalidates the code that relied on its absence, as a method definition does ([facts §10](../reference/facts.md#10-memberships), [traits §3.4](../reference/traits.md#34-open-and-closed)); a membership by neither owner is a pirate's ([traits §12.2](../reference/traits.md#122-pirates)). [The proposal](../../attic/writeup/plans/2026-11-11-membership-piracy.md).
- **Inside the replacement, considered and not kept** (W-140, 2026-11-11; E-365):
  - *The call records the pair it relied on* (the proposal's row): a cell per (type, trait) at each call, opened by the membership. Not kept: code compiled before the trait's method existed holds no cell, in a package image above all, where it gave a stale answer. The membership's walk over the trait's methods reads the dispatch edges every caller holds.
  - *Guards kept while a declarer loads* (the proposal's choice (a), second branch): not kept; a negative folds wherever the code is compiled.
  - *A method at a trait invalidates, at its insertion, the callers at types that could join* (C-73): not kept; the membership reaches them when the type joins.
  - *The walk as a plain insertion at the member:* it ended every caller at `Any` and every instance of a method at `Vector{X}` with each new member (19 instances in one order of E-358). Not kept: a membership adds no method, so what matched before stays valid.
  - *`Callable`: a table of the function types asked about, and a walk at each method's definition:* not kept; an image's code would not have been in the table. The call holds an edge to the function's dispatch instead ([compiler §7.4](../reference/compiler.md#74-callables-call)).

### A membership as a method: options not taken (2026-11-12)

The proposal: [`plans/2026-11-11-membership-as-method.md`](../../attic/writeup/plans/2026-11-11-membership-as-method.md); what its build found: E-367, `experiments/implementation/w141/README.md`; [the review](../../attic/writeup/reviews/2026-11-12-w141-membership-as-method.md). What is kept: each membership has a method of the runtime's own function, which the edges of folded answers rest on ([compiler §5.6](../reference/compiler.md#56-the-memberships-method-and-the-edges)).

- **"A membership is a method" as the definition** (`@implement X S` defines a method of `Core.implements`; `S <: X` holds where it has one). Not taken: the user (2026-11-12): "Conceptual parsimony for the user only requires implementation to behave like a method. The implementation can be whatever is simplest/cleanest/fastest." A membership behaves as a method does; four of its rules are no method's (one instance per member, the same at an image's load, the reach to callers of the trait's methods, the contract's check).
- **A method written by a program declares the membership** (built as stage 2, `unified` 5d036a41db; removed). It served the definition only, at 125 lines, and brought rules a method does not have: one spelling per kind of member, a body read and not run, no check against the contract, and a refused membership's method left in the table (`w141/probe_refused.jl`).
- **The method as the only record of a membership** (the entry derived from it). Not taken: the index subtyping reads, the walk over the trait's methods and a refusal at an image's load stay either way, so the code gets little smaller.
- **Membership cells** (`Core.MembershipCell`: one object per pair, listing the code that folded the pair's negative; `unified` 79b948420e to b1c0b50f4c). Replaced by the method table's own edges: about 70 lines fewer, no edge kind, image format or validation branch of its own, and which negatives a membership ends is decided by Julia's type intersection. In sessions the two cost the same (E-367). With 2,000 negatives folded in a session a membership cost 7.5 µs with cells and costs 293 µs now (open issue 180 (a)).
- **One function per trait** in place of one function for all. Not needed while sessions fold few negatives; it is the fix if the one list of absence edges shows (open issue 180 (a)).
- **The member as an argument type,** `(::Type{X}, ::S)`, in place of `Type{S}` and `Type{<:S}`. Not tried in the runtime. On plain functions 2,000 abstract members insert at 0.52 to 0.57 ms each, where `Type{<:A}` grows to 12.5 ms each (`w141/probe_valuesig.jl`). The fix if abstract members of one trait come to cost each other (open issue 180 (j)).
- **Under strict mode every membership by neither owner refused,** whether or not compiled code relied on its absence (mine, 2026-11-11; W-140). Replaced: the user (2026-11-12): "Pirate method rule is approved. That was the point of \"behaves as a method\"." A pirate's membership is refused where it would change code compiled by facts, as a pirate's method is ([traits §12.3](../reference/traits.md#123-strict-mode)).

### A membership that adds a type equality, replaced (2026-11-15)

- **What it was:** subtyping took a type's entries at any depth, so once `S` joined `X`, `Union{X, S}` and `X` were subtypes of each other, and inside an invariant parameter they compared equal. A `Vector{Union{X, S}}` made before the membership was then a `Vector{X}` for `<:`, and for a fresh `isa` at `AbstractVector{X}`, but not for `isa` at `Vector{X}`, for code compiled before, or for dispatch (E-400; compiler C-88 (e); GT-18).
- **Why replaced** (the plan's D-11, confirmed by the user's adoption of the plan, 2026-11-15; P7 (b) of [the review](../reviews/2026-11-15-conceptual-design.md)): three readers gave two answers, and the runtime's own behaviour at a concrete type already was the rule.
- **What replaced it:** a membership adds subtype answers, never type equalities: inside an invariant parameter two types are equal by their declared structure ([compiler §4.5](../reference/compiler.md#45-subtyping)). Normal forms already read declared supertypes only (§4.9).
- **Not taken** (GT-18's proposals):
  - *(a) Keep the walk and state the limit:* a known unsound case left standing in the reference.
  - *(b) Replay every method that names the set as an invariant parameter* at each membership: common in trait code (`Vector{X}`, `Dict{K, X}`), at a cost per membership not measured.
  - *(c) Refuse a membership where a type `Union{X, S}` exists as a parameter's value:* it makes a membership's acceptance depend on which types a session happened to build.

### Memberships only grow, replaced (2026-11-15)

- **What it was:** a membership, once declared, was never withdrawn; it could be redeclared. A positive answer folded through its entry with no backedge of its own.
- **Why replaced** (the plan's D-13, confirmed by the user's adoption of the plan, 2026-11-15; the synthesis' decision 6, "the one item here a daily user would miss"): Revise could not work on memberships (open issue 180 (c)), and strict mode's miss at a pirate's membership could only be reported, not undone (traits T-112). Since a membership invalidates as a method does (2026-11-11) and has a method of its own that its folded positives rest on (2026-11-12), taking it back needs only what a method's deletion has.
- **What replaced it:** `delete_membership(X, S)`, which behaves as a method's deletion ([traits §5.13](../reference/traits.md#513-taking-a-membership-back), [compiler §4.3](../reference/compiler.md#43-worlds), [§5.5](../reference/compiler.md#55-a-membership-invalidates-as-a-method-does)).
- **Not taken** (mine, 2026-11-15):
  - *The entry removed from its lists:* readers walk them without a lock, and a task in an older world needs the entry; it ends by its `max_world`, as a redeclared entry does.
  - *Refused while compiled code relies on it,* outside strict mode: Revise's case is exactly code that relied on the membership; a method's deletion is followed, so the membership's is.
  - *Values stored before converted or checked again* (an item of a `Vector{Shape}` whose type left `Shape`): Julia checks no stored value against a later change; each call on it dispatches by its type, so G1 holds.
  - *Re-declaration at an empty contract* as the way to withdraw: a membership with no operations is still a membership, and the subtype answer stays.

### A member's check after a definition: the shapes not taken (2026-12-06)

The plan of W-190 went through three versions, each reviewed ([the first review](../reviews/2026-12-06-member-check-definitions.md), [the second](../reviews/2026-12-06-member-check-definitions-2.md)).
- **A forward index of each check's cone, read from the serving instance's edges, as the finder.** Rejected: for a method compiled by facts there was no kept check instance to read; the edges it read drop constant propagation's instances; a bound cut 7 or 8 of 41 real cones; an index goes stale after an accepted definition; Julia's own invalidation finds all of it (the first review, findings 1, 2). Its cost was small (1.2 ms for 41 cones), so it stays a candidate finder for a refusal before the method exists, against the walk (E-560).
- **The plain frame cached under Julia's own owner, marked by a flag bit, as the check instance.** Rejected: an image clears all but three flag bits; the instance of the serving method does not hold the dispatch edge to it, so a redefinition, a more specific method and a deletion did not end it; the image builder reads plain instances of a facts method (the second review, findings 1, 2, 6).
- **A check by the plain top frame rather than the method's own instance.** Not taken: the method's own instance is the code that runs, and gave the same verdict at every checked call of the three ports (E-559); the plain frame's proof fails at values decided by inference (the second review, P9).
- **A runtime that restores a method a refused redefinition replaced.** Not built: Julia's method table activates a method once. With it, a refusal after the definition would leave the session as before, and a refusal before the method exists would gain one world only.

### A member's failure that ends the instance's cached code, replaced (2026-12-11)

A failed check ended the code that the user's MethodInstance held in its cache. A second task's inference of the same instance during the check lost the cache's insertion and was called by a closure inlined through it, so gate n70 failed (compiler C-179, its trace in `experiments/implementation/ft6b/README.md`). Three fixes from a reading did not close it: a task that waited ends code resting on ended code; a check that leaves after its answer and endings; promotion ending such code under the world counter's lock (the last two are kept). The use is now noted with the code that rests on it ([compiler §10.4](../reference/compiler.md#104-the-member-hook)).

### The member hook not asked inside a generated function's expansion, replaced (2026-12-11)

The compile queue was not drained inside a pure callback, where reflection is refused, so a check there could fail for where it ran (gate n84 on FT-6b's merge). It left two holes (the Opus review of 2026-12-11, item 2 (c)): dispatch at an unchecked member inside a generator's expansion still ran the hook there and kept its failure, and code compiled in the expansion could run before its uses were checked. Replaced: the hook runs as inference runs, with the pure callback's restriction lifted for its call, and its answer is kept per (member type, set), independent of the generator's world ([compiler §10.4](../reference/compiler.md#104-the-member-hook); gate `n92_member_generator`). Not taken, the minimum: a failure in a pure callback kept as no answer; the check would then never run in the expansion, and the generator's code would still run before its uses were checked.

### The member hook run in place inside inference, replaced (2026-12-11)

The form above ran the hook in place wherever dispatch met an unchecked member, inside inference too, where the task holds `jl_typeinf_lock`. A check that switched tasks there hung the process on one thread and corrupted a thread's list of locks after a migration (the Opus review of FT-6c's choices, item 1, its probe 1; gate `n92b_member_generator_yield` on `next` 5698a45a0c). Replaced: where the task holds a runtime lock, dispatch reads a kept answer or notes the member for the queue, drained outside the lock before the code runs, and `jl_switch` refuses a switch under a runtime lock ([compiler §10.4](../reference/compiler.md#104-the-member-hook)). Not taken: a per-task flag for the pure callback (the flag was sound; the lock was the defect); the restriction kept on reflection (the original failure for where it ran); the hook run in place with switches refused and a refusal taken as no answer (a contended lock in the check would then defer the use anyway, the same form with more code).

### Rule 10's check at the meeting with its variables free, replaced (2026-12-11)

Rule 10 inferred a method where it meets a declaration with the meeting's `where` variables free and read the declared result rewrapped. Julia's inference cannot relate a result to a free variable, so both sides widened: an erasing `Callable` method bound by `::Type{S}` was reported `Any` against `Vector` (T-185), and `conv(::Type{T}, ::Mine) = 1` under `conv(::Type{T}, x)::T` passed as `Int64` within `Any` (the Opus review of FT-6c's choices, item 2, its probe 2). Replaced: the check signature of traits §14.1, the same stand-ins in the method and the declaration ([traits §6.8](../reference/traits.md#68-who-may-add-a-method); gate `n97_rule10_check_signature`).

### An ending applied to code not yet filled, lost (2026-12-11)

An ending of a CodeInstance another task was still inferring found the placeholder's worlds and was lost at the fill (the review's item 2 (b)). Not taken: each note acted on only by the task that noted it, once its inference returned, which changes who drains the queue. Taken: the ending is kept on the code and applied when its worlds are set, at its fill and its update ([compiler §10.4](../reference/compiler.md#104-the-member-hook); gate `n91_member_unfilled`).

### A const result taken for its effects, its type joined into the call's, replaced (2026-12-20)

Constant propagation that sees a member's type reaches the member's own method, whose result a declared result does not bound. The join (open issue 171, `unified` ef1233e79e) kept compiled code within the call's type by widening the type: a box made where its operation is called then compiled to the member's result, outside the declared one (`return 1.5`, typed `Union{Float64, Int64}`; open issue 316, E-671). Not taken: an assertion inserted after the constant-propagated code, which the code inferred at the call's types already holds. Taken: a const result outside the call's type is not taken, for its effects or its exception type either ([compiler §7.1](../reference/compiler.md#71-the-rule); stage w316, mine).

### The box's constructor as no use of its member, replaced (2026-12-20)

A member was noted only where a method at its set served a call, read from the method's signature; Core's box constructor names no set, so a box of a member whose check fails ran the member's fault (open issue 316, E-671, E-672). Not taken: a method per trait at the set for the box's constructor, which the library would make at each `@trait`. Taken: the constructor's call is read by its types, `Dynamic{S}` and the argument's, at inference and at dispatch ([traits §7.7](../reference/traits.md#77-dynamicx), [compiler §10.4](../reference/compiler.md#104-the-member-hook); stage w316, mine).

### Further options not taken

- **A set's candidates ordered by their declarations' file and line** (2026-12-06): a declaration evaluated without a location (`@eval` of a bare call, any generated declaration) carries `none:1`, and sorts against located ones by an accident of the path's first character (gate `n22_declared_assert`). Taken: the declarer's package by name, then declaration order ([compiler §7.2](../reference/compiler.md#72-the-split)).
- **Deriving implementations from the methods that exist.** Rejected: Base's throwing fallbacks make it unsound ([`other-languages.md` §2](other-languages.md#2-implementations-are-declared)).
- **Computed conditions in a generic implementation's constraints** (`eltype(R) == Vector{Float64}`; open issue §2, cleanup item 2). Not taken: overlap is then undecidable at the declaration.
- **A library's validation hook for conforming values at a store** (open issue 68). Not taken: the contract belongs to conformance, so a type whose values do not all meet it does not conform; translation at the store exists (`convert(X, x)`, decision 47).

## 3. Erasing: values, functions and what is compiled for them

### Dynamic values: pointer tables and witness tables, replaced by the call-site split

- **Pointer tables, rejected (s22)** for world age, serialization and races. Rust's `dyn` and Swift's `any` call through a table of function pointers.
- **Witness tables and key branches, built in the package anyway (s28; TraitWorld 30527ed, d3bb298).** The review of 2026-10-18 (`../reviews/2026-10-18-design-and-fixes.md`, finding 2) verified the defect: a witness pointer runs in the latest world, not the caller's, so in an older world after an implementation was redefined, a `Dynamic` call through a witness table returned the new method's result. In s29 they were first turned off by default (`JULIA_TW_WITNESS=1` turned them on; the user: "Witness table: Yes"), and then deleted (TraitWorld 3db6592) when `Dynamic` moved to the compiler (the user: "move to the compiler directly"; julia-1.13 f6838f96fc, TraitWorld 703f814). The same defect remains in `DynamicCall`'s pointer ([traits §5.8](../../attic/writeup/reference/traits.md#58-callable-functions-at-a-declared-signature)). Prediction 13 of [`other-languages.md`](other-languages.md#predictions-from-other-languages-and-their-status) records it: the other languages' standard mechanism, tried and dropped.
- **`sealed_call`**, the prototype's exemption for TraitWorld's machinery on the path of a `Dynamic` operation, went with (D): the machinery is not on that path.
- **Dispatch on a `Dynamic` by run-time dispatch alone** (20–80 ns per operation) was replaced by the call-site split.
- **Shared code through witnesses**, Swift's model, one copy for every conforming type: not chosen. It buys sharing with an indirect call per operation and Swift's performance cliffs ([`other-languages.md` §3](other-languages.md#3-compiled-for-what-the-bound-can-see)).
- **The narrowed `Dynamic` (s27, TraitWorld f4b54a5).** `Dynamic{X}` kept only the views of `X` and its supertraits, so the bounds that open it run the workers compiled for what they see (a `Column` made from a `CSVColumn` trait object had compiled new workers for the pair of views). In s29 (change 5) this dissolved into "`Dynamic{X}` holds the user's object". The narrowing is still in the code (`_narrow`, `src/core.jl:358`; [`../open-issues.md`](../open-issues.md) §2, "the design and the code disagree", item 4).
- **The first `Dynamic` (s22):** a kept trait object; operations dispatch; opened at a bound; equality like `AnyHashable`.
- **The boxed copy, replaced by the held view (s29, the user: "Add a lean held view"; TraitWorld 375a930).** A `Dynamic` of an immutable value that is itself the receiver was a trait object pointing to a boxed copy of the value (two pointer chases), with an `o === nothing` branch per read: 1.45–1.61 ns per element in the sum over `Dynamic{Shape}`, and recursion through `Dynamic` at 1.65× plain-closed. The held view holds the value whole: 0.92–1.40 ns, and 1.26–1.31×.
- `Dynamic` operations called through a varargs wrapper were replaced by fixed-arity calls.
- **Behind the split, a table again (2026-10-21, E-145; [compiler §4.3](../../attic/writeup/reference/compiler.md#43-what-follows-the-split-the-table-of-a-calls-targets)).** The split's last branch calls through a table of the call's targets keyed by the value's type. The s22 objections are answered: world age by `:caller_world` pointers (the defect of s28's witness tables), serialization by a session stamp checked on every call, races by states replaced and never mutated. It is in the compiler, not the package, and the split stays in front.

### `Callable` with one mode, rejected

Change 2 of the decisions review (`../reviews/2026-10-18-decisions-revisited.md`) proposed one mode. Rejected (s29, the user: "We need compiled call to have an ODE RHS that has the right type signature. Julia's type system can't express that otherwise."): an unbounded argument specializes but checks nothing, so a compiled call with a declared signature needs `CompiledCall`. `Callable{A, S, M}` with a default mode and the caller's override dates from rev 988; at the same time `@specialize` was retired, and "static and inlined" was corrected to "a direct call the compiler may inline" ([`../design-findings.md`](../../attic/writeup/design-findings.md) §3).

### `Callable`'s modes and the opening of `Dynamic` at every bound, replaced by `Compiled` and `Dynamic`

Replaced on 2026-10-20 by one language for every trait position ([traits §6](../../attic/writeup/reference/traits.md#6-values-in-trait-code-compiled-and-dynamic); the user's rule and its refinements: [`../plans/2026-10-20-dynamic-and-compiled.md`](../../attic/writeup/plans/2026-10-20-dynamic-and-compiled.md) §0; decision log, the rows of 2026-10-20). What it replaced, and the forms considered on the way:
- **`Callable{A, S, M}` with the modes `DynamicCall` and `CompiledCall`** (rev 988; kept in s29 against one mode, above), with `compiled_call(f)`, `dynamic_call(f)`, `DynamicFn{A, S}`, `dynamic_fn`. Now `Callable{A, S}` declares `@dynamic`, and the attributes and conversions are the general ones. **No synonyms** (the user: "Synonyms: no."): the old spellings are not kept beside the new.
- **A `Dynamic` opened at every bound,** an automatic function barrier: a `Dynamic` passed to a bounded function ran the worker for its object's key. Replaced: a value keeps its attribute, and `compiled_for` opens it where the code asks.
- **An abstract part of a key opened at the next bound** (traits §11 before): replaced by the same rule; a value of abstract type is `Dynamic` at the next bound.
- **A trait's name in a bound's parameters meaning its `Dynamic`** (`Iterable{Shape}` as `Iterable{Dynamic{Shape}}`, decided 2026-10-20 with BaseTraits): replaced by item positions, whose items are `Compiled` or `Dynamic` by the item type.
- **The default `Compiled` for every plain value,** by its type at run time, whatever the caller knew (the first form of the rule, §0 before its refinement): replaced by "the type the code knows decides". It mirrored Julia; the refined rule mirrors Rust and Swift, and gives a `Dynamic` path where the code does not know the type.
- **A warning where a boundary's attribute disagrees with the trait's default:** removed (the user: "Let's remove the warning entirely"). It would fire on every deliberate `Compiled{Callable}`.
- **Who decides by the value's form under a bare bound** (proposal §1b): folded into the refined rule.
- **`dynamic by`** (traits §4.9): removed; `Dynamic` positions and `@dynamic` cover it.
- **The lowering, a second worker per bounded function taking `Dynamic{<:X}`:** not chosen. Every bounded function would get two methods, definition checking would cover both, and several bounds at one position would need `Dynamic{(X, Y)}` first. Chosen instead: a trait object at an erased key, one more key of the one worker ([lowering §5](../../attic/writeup/reference/lowering.md#5-keys-and-views); implementation plan C1, confirmed by the user).
- **The untyped callers' table and the entries compiled ahead per type as the path of an untyped caller:** not chosen, since an untyped caller is `Dynamic` ([lowering §9.2](../../attic/writeup/reference/lowering.md#92-untyped-callers-the-erased-worker)). The table serves the `Compiled` values of untyped callers instead (`compiled_for`, [lowering §9.3](../../attic/writeup/reference/lowering.md#93-untyped-callers-of-compiled-values-the-table)). The entries compiled ahead per type (`f(::T)`, an `invoke` of the generic entry) are deleted: a dispatch at run time reaches them and makes the caller `Compiled`.

### Storage as always `Dynamic`, and `stored`, replaced by values that carry through storage

Replaced on 2026-10-21 (W-18; [traits §6](../../attic/writeup/reference/traits.md#6-values-in-trait-code-compiled-and-dynamic), [§7](../../attic/writeup/reference/traits.md#7-kept-values-dynamicx-compiledx-keptx), [§7.4](../../attic/writeup/reference/traits.md#74-a-struct-parameter-bounded-by-a-trait); [the plan](../../attic/writeup/plans/2026-10-21-values-carry-through-storage.md), [the review](../../attic/writeup/reviews/2026-10-21-values-carry-through-storage.md); the decision log, the row of 2026-10-21). The user: "I thought of Values carry as just that: It persists through storage."
- **A trait's name in storage meaning its `Dynamic`** (from rev 1125, kept when the attributes came on 2026-10-20 as "a field … declared with a trait is `Dynamic`"): a value stored lost a `Compiled` attribute, the caller's `compiled_for` among them, which re-created the library's switch. It followed Rust's `Box<dyn P>` and Swift's `[any P]`, which store a value at an abstract type only behind a table because they compile ahead; Julia compiles per type when the code runs.
- **`stored(Callable{A, S}, f)`,** a function applying the bound by hand where a library keeps a function (W-2): replaced by struct parameters bounded by a trait, whose constructor is the bound.
- **The kept form as the union `Union{Compiled{X}, Dynamic{X}}`:** not chosen (the user: "One concrete type"). Julia boxes a union of types that hold a pointer: measured while W-18 was built (the union form, before TraitWorld 1d09112), reading 200 items of a `Vector{Any}` through the view allocated 3,248 bytes against 48 with `Kept{X}`.
- **The attribute as a type parameter** (as `Callable{A, S, M}` had): serves one stored value, at a struct parameter (kept, §10.5), not heterogeneous storage: left open per item it is an abstract type, boxed like the union; fixed per container it forces one attribute on every item.
- **A slot declared `Dynamic{X}` converting what it receives** (the plan's first revision, §4.2): rejected after the review (F1). It moved the library's switch from a function to a field.
- **`Dynamic{X}` written in a trait module's storage meaning `Kept{X}` with `Dynamic` as a default** (the plan's revision 2): replaced by the plain type (the user: "The plain type"), after the review of the traits reference (F2). The default decided almost nothing, since stored values carry, and it made one spelling widen in one place and refuse in the others.
- **Constructors as casts** (`Dynamic{X}(t)` for a `Compiled` trait object; `Dynamic{Callable{A, S}}(compiled_for(f))` dropping the cast silently): replaced by one spelling for a cast (the user: "make compiled_for(x)/with_dynamic(x) the only way to do the cast"). Constructors make or keep, and refuse a change.
- **Of two explicit casts, the caller's winning, or an error:** not chosen (the user: "The library wins"). The later cast wins.
- **A function of several signatures stored as a `Dynamic` of all of them** (SciML's `FunctionWrappersWrapper`), for TraitDifferentialEquations' Jacobian at the duals: not needed. A `Dynamic` function at another signature is the same function there, through a pointer of its own; the problem keeps the function at two bounded parameters.
- **A write through a view always storing the user's object** (the review, F5): not chosen; it drops a cast written back. A write stores what reads back the same.

### The `where` variable, kept values and the abstract result: options not taken (2026-11-11)

Decided by the user on principled choices set against Rust, Swift and Mojo.

- **A `where` variable the body uses makes the method open at the argument** (compiled per type whatever the attribute; Rust's and Mojo's rule, the proposal of open issue 163). Not taken: it overrides the attribute the caller chose. Swift's rule is taken: the variable is the value's type under either attribute, read at run time in code compiled once.
- **`keep`'s `Dynamic{X}` stored in a slot typed by the trait** (what was built). Replaced: the same lines stored a box at the prompt and the object in compiled code, so `isa`, `==` and `hash` on the stored item answered differently (open issue 175; `experiments/attic/docs-examples/keep_at_prompt.jl`).
- **A box that is transparent to questions about its object** (`isa`, `==`, `hash`, dispatch at the object's other traits; Swift's `any`). Not taken: `x isa T` is `typeof(x) <: T` in Julia, and a box that answers for its content breaks that.
- **Storage typed by the trait as the only erased storage** (the attribute lost there). Not taken alone: a caller's choice of `Compiled` or `Dynamic` should carry through a library's mixed storage. `Kept{X}`, one concrete type with the attribute beside the object, carries it; it is the kept form of 2026-10-21 (the user then: "One concrete type"), as a declared storage type.
- **A result of an abstract type that is not a trait as a fault of fully typed code** (`AbstractTypeError` in the mode; mine, 2026-11-07). Replaced: fully typed code is exactly the code that compiles ahead, and a build compiles such code. The type is a fault where it is used, at the caller's call.
- **Assignment into storage typed by the trait unwraps a `Dynamic{X}`** (written into the reference on 2026-11-11). Not possible: a `Dynamic{X}` is a member, and Julia stores a member without calling `convert`. A method `convert(::Type{T}, ::Dynamic{<:T})` is never reached there, and its definition logs 7,005 invalidation entries (`experiments/implementation/w149/convert_probe.jl`). Replaced by the rule that `keep` is not used into such storage.
- **`Kept{X}` as a member of `X`** whose attribute a plain call reads. Not taken: the attribute of a plain call is a function of the method and the argument types, so a value's bit cannot decide it; a member would also be stored as it is in storage typed by the trait. `Kept{X}` is storage, read by `k[]`, `unwrap` and `kept_call`.
- **A `Kept{X}` assigned into storage typed by the trait stores its object** (a method `convert(::Type{T}, ::Kept{<:T})`). Not taken: the method invalidates 6,863 log entries of plain code at the library's load, against 65 without it (`experiments/implementation/w149/`). `unwrap(k)` is assigned there.

### One way to erase: the attribute, replaced (2026-11-15)

- **What it was:** each trait argument had an **attribute** at each call, `Compiled` or `Dynamic`, carried in no type. Five steps decided it, strongest first: a cast written at the call (`compiled_for(x)`, `with_dynamic(x)`, lowered to `Core.attributed_call`), what the value carried, the library's default (`@nospecialize` at the argument, the module's `dynamic`), the trait's default (`@default_dynamic`, `@default_compiled`, with an exception for Julia's own types), and the scope's fallback (`first_seen` in a trait module, `Compiled` elsewhere). `keep(x)` stored an argument with its attribute, `Kept{X}` held a member with an attribute in one type, `kept_call` called under it. Three reports listed what went wrong: `detect_unused_casts`, `detect_kept_storage`, `detect_dynamic_fallbacks`. A closed build turned the defaults to `Compiled` where a call knew the type.
- **Why replaced** (the plan's D-1; the user, 2026-11-15: "Yes please. Build the compiler for P1 and be cogniszent of finding principled ways of making the design fast."; P1 of [the review](../reviews/2026-11-15-conceptual-design.md), its §3.2 and its addendum):
  - **The attribute was in no type, so it was lost wherever only types travel:** an untyped parameter (open issue 162, GT-4: NetworkDynamics' steady state 436–475 ms against 228–257 ms, E-310, E-314), a record made before the signature is known (159), a library's own type around a user's function (161), a closure or a higher-order function (165), storage (`Kept{X}`, open issue 175), a build (E-387: one rule for a session, another for a build; 184 (e), 185).
  - **It differed in meaning, not only in speed:** through a box a call that passed the argument on dispatched on the box, through the attribute on the object; `sum(keep(t))` raised under one and gave a result under the other (165).
  - **The ports' casts in library code asked for Julia's own function barrier** on a value read from storage or returned by an operation (TraitTables `src/TableCore.jl` 75, 90, 188; TraitCSV `src/CSVCore.jl` 123); the ports erased by the box 94 times against 12 casts (the synthesis §3.2).
  - **The rule with one decider was the cited precedent from the start.** Rust's `dyn Trait` and Swift's `any P` erase by a value's own type, and the plan of 2026-10-20 for `Compiled` and `Dynamic` named them ([the plan](../../attic/writeup/plans/2026-10-20-dynamic-and-compiled.md), §1b). The design took a rule with several deciders first.
  - **A typed caller reached code compiled once** where the trait's default was `Dynamic` (GT-6: 8.3 ns against 2.38 ns with `compiled_for`, E-374).
  - G-8: five steps, of which the ports used three.
- **What replaced it:** two kept forms, the box `Dynamic{X}` and the wrapper `compiled_for(x)` returns, both members; the value's type decides; a trait that erases by default boxes a plain member by a forwarder Julia makes where the method is defined; storage keeps the form given ([traits §7.4 to §7.8](../reference/traits.md#74-the-two-kept-forms-the-box-and-the-wrapper), [§8](../reference/traits.md#8-storage); [compiler §6.3](../reference/compiler.md#63-the-forwarders)).
- **Measured on the prototype in the library** (W-151, E-401 to E-407; [evidence §1](../../attic/writeup/design/evidence-2026-11-18.md#one-way-to-erase-the-prototype-in-the-library-w-151-e-401-to-e-407)): parity where types are known; NetworkDynamics' workload not worse; a late load ends nothing more; the choosing annotations fall 7 to 1 (TraitDifferentialEquations) and 3 to 1 (NetworkDynamics). Lost: a plain member boxed at each call, 25.4 ns against 7.3 ns (GT-19), until the compiler decides the box's membership when it compiles (E-407: 9.5 ns where it does).
- **What it costs:** a kept form is not the object (`typeof`, `===`, `isa`); a box is a restricted view, a member of its trait and supertraits only; a wrapper can meet an ambiguity a box hides; erased code stays at the trait it was erased at. [Traits §7.4](../reference/traits.md#74-the-two-kept-forms-the-box-and-the-wrapper) states each.
- **Not taken:**
  - *P1 as the review first wrote it* (the box at a library's door, the caller's override out of the language): a caller who wants code per type would need the library's own switch, which the user ruled out on 2026-10-21 ("The type ODEProblem has to store the function and if compiled_for(f) is lost on storage this forces us back into the library provided switch").
  - *P1′, one default and one cast* (a method's `@nospecialize` erases at its entry, `compiled_for(x)` at a call skips it): still a bit beside the call, lost through an untyped parameter.
  - *The wrapper's narrow reach* (the wrapper sees what the box sees): the user chose the wide reach (2026-11-15: "If a subtrait provides a higher performance specialisation we don't want to miss that."), which is also one wrapper type made in plain code.
  - *`Kept{X}` kept as an inline form of `Vector{X}`* (mine, 2026-11-15): with the choice in each element's type, a container typed by the trait holds what `Kept{X}` held; an element of `Vector{Kept{X}}` was a pointer and a flag, of `Vector{X}` a pointer; and `Kept{X}` was no member, so code had to call through `kept_call`.
  - *The attribute's path kept for a plain member at a call* (GT-19's proposal (c)): a bit beside the call again, for one row of the gate that the compiler recovers.
  - *`@default_dynamic` as a hook on every method definition, in the library* (the prototype's note): the definition hook cannot narrow a method, and a method cannot be redefined while an image is built. Julia's method definition makes the forwarder instead ([compiler §6.3](../reference/compiler.md#63-the-forwarders)).
  - *A forwarder compiled per member type with a fast path in the library for a member by its definition* (`:new` where the declared supertype chain holds the trait, E-407): it serves one form of membership, where the compiler's decision serves all.
  - *`with_dynamic(x)` kept as a function:* a box needs the trait, which a value-level function cannot know; `Dynamic{X}(x)` is written where it is known.
  - *In building the compiler's part (W-160, mine; [evidence §1](../../attic/writeup/design/evidence-2026-11-18.md#one-way-to-erase-the-compilers-part-w-160-e-436-to-e-444)):*
    - a bit of the runtime that marks a trait's default, read by `jl_method_def`: the library owns the contract, so the runtime asks it (the expansion hook), as it asks at a member's first use;
    - the statement's "cannot throw" flag as the carrier of inference's proof to code generation: a store's flag covers its bounds check too, so a store into a `Vector{Shape}` kept its run-time membership test (88 ns, E-441);
    - the forwarder's box made by a library function: in code compiled by facts a call with an argument typed by the set is a run-time site, 670 ns a call; the box is made by `new` in the forwarder's body;
    - the membership walk's conservative path at a bound the signature sets (the kept forms): each membership ended every instance of the methods at the kept forms, the check's among them (E-439: 14 entries at the ODE port's load); the replay at the method's own signature keeps them (E-444);
    - the check reading the instance a box's call runs whatever its signature: on `next` that is the attribute's instance at the trait for a trait without the default, whose code hides an undeclared field read (the library's `test/attribute.jl`); such a method is read apart.

**Terms retired:** *attribute* (of an argument at a call), *cast*, `keep`, `Kept{X}`, `kept_call`, *fallback by scope*, `first_seen`, the module option `dynamic`, `@default_compiled`.

### `Callable`'s result bound by an equation, rejected (2026-12-11)

Open issue 275 proposed binding `Callable{A, S}`'s `S` by an equation, `S = return_type(Self, A)`, as `eltype` binds a family's `T`, so that `mymap(f::Callable{Tuple{T}, S}, v::Vector{T})::Vector{S}` could be called with a plain closure. Rejected (the Opus review of 2026-12-11, item 3):
- a run-time value's type (`Vector{S}`) would follow inference's precision and limits, the world (a later method of a callee) and the setting (a session's limits and a build's differ), where Julia keeps its semantics free of inference (`map` widens from the values);
- it is a membership's parameter computed by the compiler, which [the review of FT-6's findings](../reviews/2026-12-09-ft6-findings.md) rejected (item 3);
- dispatch binds at each call, so it needs an inference per dispatch, or a cache that a later method must invalidate.
The case was wrong Julia (`UndefVarError` in a plain session too). The rule is [traits §9](../reference/traits.md#9-functions-callable)'s: another argument binds `S`, and a method that uses an unbound one as a value is reported where it is defined. Kept in mind, not proposed: `S` from a function's declared signature (rule 5), which is data, not inference, but needs an edge, since a narrower declaration added later would change the binding.

### `Callable` by its methods, replaced (2026-11-15)

- **What it was:** a function was a member of `Callable{A, S}` where it had a method at `A` (`hasmethod`). Subtyping read the function's methods as its memberships, with a fixed point for a question that reached itself; a method definition began or ended a membership, and a call that matched no method at `Callable` held an absence edge to the function's dispatch. So dispatch picked among methods by a function argument's signature. A call of an argument declared `Callable{A, S}` was rewritten to check `A` and `S`, in every instance (C-90).
- **Why replaced** (the plan's D-2; the user, 2026-11-15: "Okay, accept the change."; P7 (c) of [the review](../reviews/2026-11-15-conceptual-design.md) and its third addendum):
  - The ports never dispatch by a function's signature: no two methods are told apart by it; seven pairs use membership as a guard beside an untyped fallback (E-398).
  - What reading the method table cost: a pointer per call that was never built (C-61), positives not folded outside dispatch (C-62), a check that follows the argument's name, not the value (C-90, open issue 182), a method at a struct's family against a method at `Callable` (184 (d)), and the narrowing of absence edges, which took the ODE port's session from 2.75 s to 1.25 s (E-372).
- **What replaced it:** every function is a member of every `Callable{A, S}`; the signature is checked where the function is boxed or a wrapper enters; the box asserts the result on return ([traits §9](../reference/traits.md#9-functions-callable), [compiler §7.4](../reference/compiler.md#74-callables-call)).
- **Given up,** as the user accepted it: dispatch by a function's signature (the user, 2026-11-06: "I think we need dispatch to pick by signature"); the check of a struct parameter's bound, which now holds every function (the constructor with a `Callable` argument checks); a `where` variable that only the function's methods bind (none among the census's 20 methods, read and not checked mechanically).
- **Not taken** (mine, 2026-11-15):
  - *Every type a member,* so that a callable struct needs no declaration: a method at `Callable` would then outrank an untyped method for every value, and a number given there would fail at the box where it reached the untyped method before.
  - *A wrapper's calls rewritten to assert `S`,* as for an argument's calls before: the check followed the argument's name, not the value (182); a wrapper is the caller's choice of the function itself.
  - *A wrapper unchecked at `S`* (GT-24 (a); mine, W-161): the entry's inference of the function's result at `A` folds where the function's type is known, and refuses at the line that passes it a function whose every result lies outside `S` (E-500, E-501).
  - *The wrapper's test written into the method as written* (mine, W-161): the expansion hook answers methods and does not rewrite a body; an entry method at the wrapper's form that tests and invokes the method as written puts the same test at the same place ([compiler C-146](../reference/compiler.md#deviations) for where it is not made).

### `IO`'s declared results on its contract, replaced (2026-12-11)

FT-6b put Base's declared results of `write`, `read`, `unsafe_write` and `unsafe_read` on `IO`'s contract, which plain inference reads at a receiver typed `IO`: 17 plain results narrowed and the split asserted them, so a package's stream returning another type would raise where plain Julia returns its value (GT-40). The contract keeps `Any` (open issue 171), and the declarations are read where declarations are read and in a closed build ([compiler §7.5](../reference/compiler.md#75-io)). Rule 10's check already reads the declarations in a method of either fully typed mode, so a package's forwarding stream is within there; in a plain module it is wider, which is silent (the Opus review of 2026-12-11, probe A).
- **A closed build that asserts a member's result disjoint from the declaration** (2026-12-11), an assertion that always fails at run time. Replaced: the build's members by use are final, so the branch is known when the program is built, and the build refuses it and names it ([compiler §7.6](../reference/compiler.md#76-a-closed-build); gate `n89_declared_disjoint`). A branch that is only wider keeps the assertion.

### `Equatable` at Base's open abstract types, replaced (2026-12-12)

FT-6 made `Number`, `AbstractChar` and `AbstractString` members of `Equatable`, so that `x == y` at any number or string is a `Bool` in fully typed code. A membership at an open abstract type takes every type anyone declares under it: Symbolics' `Num <: Real`, whose `==` returns an expression, could not comply with either of `==`'s declarations, and could leave neither set (the Fable review of 2026-12-11, finding 7). Replaced: the members are Base's concrete types and closed families, a package's type joins by `@implement`, and a concept such as "a number" that combines properties is a trait of its own ([traits §10.4](../reference/traits.md#104-bases-declared-signatures)). `Number` promises nothing code can rely on, which is why generic numeric code did not compose; the design does not restore that promise by fiat.

### A `TraitBase` with functions of its own, rejected

A wrapper of Base for fully typed code, with its own `show`, `iterate`, `getindex`, `==`, would let the wrapper be typed without touching Base. It splits the ecosystem: Base's functions are every package's extension points, so a type would need its methods in both, and plain code and fully typed code would no longer share them (the design note, rule 21). Taken instead: Base's own functions get declared signatures, and the surface is a namespace that re-exports them, so seeing only the surface costs no method twice ([traits §10.5](../reference/traits.md#105-the-fully-typed-surface-traitbase)).

### `Iterable` with repetition in its contract, replaced

`Iterable{T}` promised that iteration repeats and leaves the collection unchanged. A `for` over a `Channel`, an `eachline` or a reader's rows then had no trait to bound it in fully typed code. Swift's `Sequence` against `Collection` and C++'s input against forward ranges draw the line the other way ([the comparison](other-languages.md) §14.2, proposal 8). Replaced: `Iterable{T}` promises one pass, and `Reiterable{T}` adds repetition ([traits §10.1](../reference/traits.md#101-basetraits)).

### `Equatable` inside the numeric trait, replaced

"A number" was to combine `Equatable` with arithmetic. GHC took `Eq` out of `Num` so that values such as symbolic expressions could be numbers, and Swift lets a vector be additive without being numeric ([the comparison](other-languages.md) §14.3, proposal 11). Replaced: the numeric hierarchy leaves equality and order to their own traits, and code that compares writes both bounds ([traits §10.6](../reference/traits.md#106-the-surfaces-traits)).

### Further options not taken

- **A cache in place of the `Dynamic` split:** not an option. The split is the only path that inlines and types each branch's result; a cache can only make the fallback cheaper.
- **What follows the split** (E-145, 2026-10-21; chosen: a table of the call's targets keyed by the value's type, [compiler §4.3](../../attic/writeup/reference/compiler.md#43-what-follows-the-split-the-table-of-a-calls-targets)). Not chosen:
  - **the dynamic call** (built until then): 40 to 90 ns and an allocation per element at 16 to 64 types, since Julia's four-entry per-site cache thrashes;
  - **a longer split:** a loop's code grows to 19 KB at 16 types and 190 KB at 64, and compiles in 15 and 41 ms per site;
  - **a per-site cache** of (type, pointer) pairs: it thrashes beyond its size (40 ns at 64 types with 8 entries);
  - **a table per trait** shared by its operations: fewer tables, but its pointers could not be typed by the site's arguments; the table per call signature is Julia's way of compiling per signature;
  - **the split's "default case"** (the call of `f` at the value's declared type as the last branch, composed in TraitWorld with `known_type`): a call at an abstract type is not a fact, so the facts mode would never emit it in trait code; and the library would re-decide what the compiler knows ([the review](../../attic/writeup/reviews/2026-10-21-what-follows-the-split.md) finding 1–2).
  - Optional, not built: **a witness carried in the value** (up to 1.5× faster on large mixes, 8 bytes per value) and **recompiling with the observed types** ([compiler §3.3](../../attic/writeup/reference/compiler.md#33-further-work-on-mechanism-3)).
- **Explicit wrapping at the call,** `f(ColTable(x))`. Rejected: adopting traits would change every caller.
- **Function types in the type system,** `Float64 -> Float64`. A far larger change to Julia than one trait whose only operation is checked at every call.
- **A trait's name in a field as specialized by default** (`f::X` an implicit parameter, erasure written `Kept{X}`; open issue 54, option (d)). Not taken: a struct's type would depend on its fields' types by default, so a new model compiles the stack again (NetworkDynamics erased its batches for this, pushback P4-1); and it reverses the meaning of a trait's name in a field ([traits §7.2](../../attic/writeup/reference/traits.md#72-a-traits-name-as-a-storage-type)).
- **A `Keep{X}` bound** for functions that keep a trait object: not needed, since keeping is detected (s23, the user: "If feasible, detection is the way").
- **A user's vector copied element by element into a new vector of trait objects** at a `Vector{<:X}` argument (open issue §2.11). Not taken: a pass over the data, and writes no longer reach the user's vector; a collection bound takes the vector as it is (traits §8.3).
- **The casts' names (open issue 160; [compiler §6.9](../reference/compiler.md#69-casts-and-keep))**
  - **Reserved names,** as `ccall`: in a call's arguments they are the casts whatever the scope binds, and a definition or a local of either name is a lowering error. Replaced: a reserved word breaks plain code that uses the name. The ODE port's plain twin, which defines `compiled_for`, did not load.
  - **Macro forms,** `@compiled_for(x)` and `@with_dynamic(x)` at the argument. Not taken: lowering can test the binding where the call runs, so the spelling at the call stays a plain call's.
- **A generic `Callable`,** a signature with its own `where`, for one right-hand side called at `Float64` and at duals of a chunk chosen at `init` ([fresh ideas for SciML](../../attic/writeup/plans/2026-10-28-fresh-ideas-sciml.md) §2.1). Not taken: a `Callable` names one signature; the contract is checked where the function is boxed ([traits §9](../reference/traits.md#9-functions-callable)).
- **`rewrap(g, f)`,** a function changed with its attribute kept ([the annotation audit](../../attic/writeup/reviews/2026-10-28-ports-annotation-workarounds.md), candidate 8). Moot: no value carries an attribute.
- **Polymorphic inline caches at run-time sites,** per site, with feedback ([the plan](../../attic/writeup/plans/2026-10-19-inline-caches-plan.md)). Not built: a split's branches and the table behind it are the two pieces a site needs; recompiling with observed types stays optional.

## 4. The facts rule and G2

### Layering and its workarounds: interface packages, trait wrappers, calls upward, doors, replaced by the facts rule

**Layering (until s23).** Ordinary code may use the trait world; the trait world uses only itself. This is, word for word, the C++0x rule that helped end definition checking in C++ (HOPL4 §6.2.5; [`other-languages.md` §4](other-languages.md#4-generic-code-is-checked-at-its-definition)). The research of s22 predicted that layering would be attacked for gradual adoption and for scaffolding (prediction 2), and the design answered with wrappers and calls upward.

**Its workarounds, in turn:**
- **Interface packages (rev 1004, 2026-10-14).** Code not written with traits was reached only through an interface package: a trait half with traits, bounded functions and handles, and an ordinary half of declared calls that also hid the outside package's globals. Doors had a direction: outward (logging, display, stdout, as dynamic calls upward without an inference edge) and inward (eval, deserialization, reflection, only as declared calls with a checked result). A trait package sealed itself, and an interface package sealed what it wrapped: a later definition that would pirate a sealed package was refused at precompile, load or definition. The opt-out was plain Julia ([`../design-findings.md`](../../attic/writeup/design-findings.md) §3; session note 16).
- **Trait wrappers (rev 1058, 2026-10-15; in use in sessions 20–22),** one per package, with implementations as delegates, replaced interface packages. Calls upward (`@call`, `@handle`) and sealing over views (pirates refused at load) went with them. Built in the representation form (`experiments/interfaces`, pinned before keys).

**What replaced them: wrapping by facts (s23, the user: "Full go-ahead for the 'wrap by facts' strategy").** Code compiled for the trait world, and every callee compiled for it, depends on the method table only through dispatch facts at concrete signatures; calls with non-concrete argument types dispatch at run time; no invalidation is skipped. The trait world may call any Julia code. Each callee was compiled into the trait world's cache or called through a pointer into plain Julia's code, a choice that affected speed only. On pirates, the trait world followed plain Julia, with strict mode as an option. Evidence E0–E3; validated in s24 (G1 up to the assumptions A3–A5, G2 for trait-world code with nothing skipped; acceptance 16/16, `g2all` 0 lost; `FactsInterp` in TraitWorld c62efbf). Wrapping by facts is the facts rule of today, moved into Julia's compiler (next topic but one).

**Removed from TraitWorld (s25, b60b126):** the machinery's skip filter, sealing, trait wrappers, declared calls (`@call`/`@handle`), doors, the layering check, the native piracy audit and guard. The patched Julia kept the hooks, opt-in, until pieces 2 and 4 were reverted.

**Why.** The facts rule makes the restriction unnecessary. Trait code calls any Julia code directly, with ordinary values; only the trait object is confined. That is what C++ wanted and could not have with definition checking.

**What dissolved with them:**
- whether wrappers offer conversions for foreign types, once implementations never convert (s23): there are no wrappers;
- in the review of s23 (`../reviews/2026-10-16-wrapping-under-keys.md`): F2 (implementations in ordinary modules have no place in the layering), F4 and F8 (sealing), F5 (the wrapper's role for foreign types), F7 (opaque values handed down);
- prediction 2 of `../record/other-languages-research-2026-10-16.md`.

### The facts policy as package code, replaced by the facts mode in Julia's compiler

**The package policy (s23–s28).** TraitWorld carried its own compiler policy: an external `AbstractInterpreter` (`FactsInterp`, in `facts.jl`) with its own cache, run in a frozen compiler world, with view caches per key, warm-ups, site caches and trampolines.
- **View caches per key** gave first calls of about 3 ms in every load order (s21, on 1.12). On stock 1.13.2 with a view cache, `summarize` recompiled for 71–74 ms once CSV and Makie were loaded (3.3 ms in s21 on 1.12); it was unclear whether 1.13 or TraitWorld caused it (`experiments/baseline-1.13.md`). They were deleted with the policy (`viewcache.jl`, TraitWorld c533f3a).
- **Bare invokes and trampolines (s27).** Policy code never ran native code through bare `MethodInstance` invokes: such an invoke named the policy's CodeInstance, or called a trampoline that found or compiled it; the callees were compiled after the outermost inference, so images kept them; calls that only throw kept plain Julia's code; on stock Julia the trampoline called plain Julia's code (a19ba7e, 2e408cc, 1fdc36d). It strengthened G2 for code reached through recursion cycles. Retired in s29 with (B) and (C).
- **The machinery's registries** (`trait_fields`, `projection`, `op_*`, …) were declared with `@max_methods 1` and sentinel methods, so code compiled at abstract types held no edge to them, and trait modules registered with the invalidation filter when they started (s23). The filter half went in b60b126; the `@max_methods 1` pattern stays until piece 7.
- **A closed build replaced the policy's call by the plain call** (s25, found by the first binary; TraitWorld 893f0bb), so that entries from session images were inferred again for the closed world. Retired in s29: an artefact of the generator path, with nothing to replace under (B).
- **Assumptions of the package's interpreter:** A4 (no method defined concurrently with compiling trait code) and A5 (the generator's behaviour). Part (B) removes them; the interpreter is deleted. "Identical or error" now rests on A3 alone.
- **Pointer calls into plain Julia's code** as one of two ways to reach a callee went too: under (C) every callee reached from facts code runs facts code, and the pointer form survives only as `Callable`.
- `verify_main` in a session did not scan the workers behind the policy's `invoke` of a CodeInstance (it counted them as static calls), so only a trimmed build showed them. It now scans `:facts` code by owner (TraitWorld 3db6592).

**Where the policy's compiler code lived (s26).** Julia's Compiler keeps the interpreter in an abstract field (`InferenceState.interp::AbstractInterpreter`), so the compiler code TraitWorld's image held for `FactsInterp` had abstract edges such as `cache_owner(::AbstractInterpreter)`. Any package that defines its own interpreter broke them. REPL defines one (`REPLCompletions.REPLInterpreter`), and in an interactive session REPL loads before TraitWorld, so the image's compiler code failed validation and the first new key cost 5.9 s instead of 0.13 s. GPUCompiler, Enzyme, JET and Cthulhu define interpreters too. Julia's own compiler avoids this by running in `jl_typeinf_world`, frozen at the system image. A workaround, TraitWorld depending on REPL, was not recommended: it fixes REPL but not the other interpreters.

**The policy in the platform (s26, the user), superseded in s28.** The policy's compiler compiled with the system image and run in a frozen compiler world, like Julia's own, as a prototype: a patched system image with TraitWorld in it (`experiments/sysimage`). Measured: with REPL first, a new key's first call 0.22 s instead of 5.9 s; TraitReport's work after OffsetArrays, StatsBase and Unitful 1.7 s instead of 5.4 s; startup 0.125 s against 0.10 s.

**What replaced it: the facts policy in Julia's compiler** (s28, the user; plan `../plans/2026-10-17-policy-in-compiler-plan.md`): (A) facts as a mode of Julia's own inference, (B) a second cache owner, (C) owner-aware dynamic dispatch, with (A) measured before committing to (B). (A) was first a forked Compiler package (`experiments/factscompiler`), then ported in-tree in s29 (julia-1.13 880ae49dad, c3415abde6), with (D) added. TraitWorld's own policy and its interpreter code are deleted (TraitWorld c533f3a). The checks use Julia's `NativeInterpreter`, run in the compiler's world (julia-1.13 bb82a82bbf, TraitWorld f79727c), so no package defines an interpreter that REPL's could break.

### Code in the wrong owner

The facts mode makes "who compiles this code, under which rules" a property of each method. Before each piece of code had the owner it needs ([`performance.md`](../../attic/writeup/design/performance.md#1-every-piece-of-code-has-an-owner-and-its-performance-follows-from-the-owner)), code in the wrong owner caused most of the large regressions:

| Code | Owner it had | What that cost | Owner it has now |
|---|---|---|---|
| The compiler, called from facts code (TraitWorld's checks) | `:facts`: everything a facts frame calls was compiled by facts | the abstract interpreter ran as type-unstable facts code, 6× slower | plain, whoever calls it (module flag "never by facts" on Compiler) |
| TraitWorld's machinery (checks, finding builders, hooks) | plain | invalidated by every big load, then re-inferred in a larger method table: 2 s per new implementation | facts (`@machinery`, the per-method mode) |
| The compiler's code for the checks' custom interpreter | plain, run at the latest world | invalidated by loads, JIT-compiled again: 3.7 s | the compiler's own world (a `NativeInterpreter` with its own cache owner; Base reflection runs it in the typeinf world) |
| The first-call check's inference of a worker's call graph | a private cache (`_CheckOwner`) | 3,100 CodeInstances per new key, shared with nothing and never in an image | the code that runs (reflection by facts: shared with the worker's compilation and kept in images; TraitWorld 93c8a08) |

Earlier causes of the same kind, found in s26: the policy's compiler code failing validation when REPL loads first (above), and the machinery's internal functions as native code that large loads invalidate (`@implement` 1.2–1.7 s after loads, 0.6 s without). Moving `@implement`'s expansion and checks under the policy (TraitWorld a5e4778) gained little, because their run-time sites reached native internal functions.

**The piracy guard** (`_check_once`, the prototype's stand-in for rule 4) audited a worker's signature at its first call and after any world change, which cost tens to hundreds of milliseconds after large loads. It was removed in s25.

### Facts at non-public functions, dropped

**What it was (s26, the user).** In code compiled under the policy, a call at abstract argument types of a function that is not `public` (nor exported) in its owner's module was recorded as a fact, as at a concrete signature: only the owner adds methods to its internal functions, and extending another package's non-public function would count as piracy. In implementing it, it was scoped to calls from the same package (TraitWorld 6bcca9f): applied to Base's internals, which packages extend as a matter of course, it let OffsetArrays, StatsBase and Unitful invalidate trait code. With it, `@implement` took 0.09–0.21 s without loads and about 0.52 s after (against 1.2–1.5 s after CSV, DataFrames and CairoMakie, and 0.64 s without, before).

**Why it went (s27, the user: decision 3).** Rule 3 lets a package that owns a type extend another package's internal function at that type, so such facts broke G2: acceptance check G2.1 failed with the rule (`JULIA_TW_INTERNAL_FACTS=1`) and passes without it. The speed it bought came from bare invokes running native code, fixed in s27 (TraitWorld eef27bc; acceptance 16/16). The consistency review of s27 had also found that the rule was in no note, broke Theorem 2's premise as stated, and still recorded Base-internal calls from Base code as facts.

**Taken up again in another form (2026-11-15, the plan's D-9): owner-only functions** ([facts §1](../reference/facts.md#term-owner-only), [§3](../reference/facts.md#3-fact-signatures)).
- *Why the earlier rule was unsound.* It recorded a fact at a non-public function's abstract signature, while ownership left another package free to extend that function at its own type: such a method was no pirate, since its definer owned a type in it. So a definition by a non-stakeholder could change the fact, Lemma O failed for the abstract signature, and G2 broke (acceptance G2.1). It also reached Base's internals, which packages extend as a matter of course.
- *Why this one is not.* It changes the definition of a pirate together with the fact rule: a method of an owner-only function by anyone but its owner is a pirate, whatever types it names. Then Lemma O holds at every signature of such a function: a method that is no pirate is its owner's, and its owner is a stakeholder of every call of it. Such a pirate is followed by default, with Julia's invalidation (G1 holds), and refused in strict mode and under `no_pirates`.
- *Its scope:* by default only the functions of a trait module, neither exported nor `public` ([below](#owner-only-by-default-in-every-module-that-declares-facts-not-taken-2026-11-15)); Base's internals stay outside. The acceptance case that failed (now `AC_15_type_value_extension.jl`) extends a function of a module that declares nothing, so it stays as it is.
- *The measurement that made it worth taking up again:* E-396, a seventh of a port's run-time sites and a fifth to two fifths of idiomatic trait code's are at such functions.

**The alternative recorded with it, (b): run-time dispatch under the policy.** A run-time site looks up and invokes the policy's code for the run-time types, so that dynamically reached code, ordinary code included, is protected too, at the cost of changing "run-time sites behave as plain Julia" and a cost per call. It was built in the package in s28 (TraitWorld 1d93677) and is part (C) of the compiler today.

### Asserted effects: three rules in turn

1. **s28, in the package:** facts fold where Base's asserted effects fold (`../explorations/dataframes-port-lessons.md` 1.2; TraitWorld c62e23e).
2. **s29, the compiler as built:** under the facts mode, asserted effects are trusted only in Base and Core methods, at method and statement level. An assertion over a run-time site let a plain caller fold a facts method's result that no edge records (acceptance G1.10).
3. **Today (the implementation review of 2026-10-19, `../reviews/2026-10-19-compiler-implementation.md`):** no asserted effect applies to a frame with a run-time site. One rule; it also covers a Base method asserted over a run-time site (G1.19; julia-1.13 feaad9e45c, 67f5c0bcc8).

### The setting in a package image's key, not needed

- **The option:** key images by the setting, as Julia keys them by its code-generation flags (W-69, adopted by the clean-up of 2026-10-27).
- **Why not:** with the mode the owner (W-22), a CodeInstance of owner `nothing` is plain and one of owner `:facts` is compiled by facts, in either setting. An image built under one setting is correct under the other, which compiles the code of its own default owner that it misses ([facts §11](../../attic/writeup/reference/facts.md#package-images)). The test bed keeps a depot of its own for speed.
- **Before W-22,** under `all` code compiled by facts shared the default owner with plain code, so an image's code under `nothing` meant different things in the two settings.
- **What stands (2026-12-05):** the key is still not needed for correctness. For speed, each setting keeps its package images in a directory of its own (`compiled/v1.13-facts` under `all`), the depot of its own that the test bed kept by hand ([compiler §2.5](../reference/compiler.md#25-the-setting-all)).

### The setting `all` as a test bed only, replaced (2026-12-05)

- **What it was:** `all` was a test bed, not a user setting (s29, the user; plan P-c): in the Compiler copy it changed values (`map(f, Real[])` gave `Vector{Any}`), and it gave plain code the protection the thesis attributed to traits. A session under it compiled Base's start by facts every time: 24–26 s (E-275, E-547).
- **Why replaced** (the user, 2026-12-05: "On Q-3 I agree with option (a). Implement it, merge e547, and make all available to the user."): people should be able to try the design on their own packages, as they are. The values it changed are plain inference's again (`return_type`, [facts §7](../reference/facts.md#7-return_type-and-reflection)); a system image written under the setting starts a session in 0.23 s (E-547, E-548).
- **What replaced it:** the setting `all`, `julia --compile-by-facts=all`, with its system image `sysfacts` and package images kept apart ([facts §13.2](../reference/facts.md#132-the-setting-all)).
- **Not taken:**
  - *The spelling `--compile-by-facts=no|all|traits`:* `traits` is the product setting; the flag names what differs from it.
  - *Base by facts in the product setting:* plain code keeps all of Julia's behaviour there (facts §13.1); the setting is the user's choice.
  - *A key in the image's flags:* the cache header's flag byte is full; a directory keeps the settings apart with no change to the header.

### `return_type` at run time by facts inference in the product setting, replaced

- **The option:** in the product setting, run-time `return_type` asked a plain `NativeInterpreter`, which hands facts methods to facts inference: one cache for plain code, but a facts method's run-time answer could be wider than the folded one (26 of 907 queries in D, 414 of 6,554 in C, E-190).
- **Why replaced:** plain inference in `PlainRTInterp` at run time too gives one answer, plain Julia's, at no measurable cost in the sessions (E-190).

### Concrete evaluation kept within a mode

- **The option:** a plain caller of code compiled by facts gets constant propagation only; concrete and semi-concrete evaluation do not cross, so the caller's edges stay on the constant's path (the agent building W-33, 2026-10-21; open issue 52).
- **Why not:** the wider edge, to the callee's whole facts CodeInstance, costs little. Such a CodeInstance is invalidated only by a change to a fact it rests on, and inlining already crosses with the same edge. Crossing folds more (loops, lookups that constant propagation cannot evaluate) and infers less (the user, 2026-10-22: "trait code is never (rarely) invalidated, right? So the trade-off is actually mild?").

### W-101, the code slot: options not taken

Choices made while building W-101 (2026-11-07), each recorded in [the decision log](../record/decisions.md) §9 as mine and listed in [open issues §1](../open-issues.md#3-the-agents-choices) as input to the synthesis. The plan: [plans/2026-11-07-w101-the-code-slot.md](../../attic/writeup/plans/2026-11-07-w101-the-code-slot.md).

- **One slot per (MethodInstance, calling convention), written when a CodeInstance of it compiles and when one is invalidated** (the draft's §7.7). Replaced by a slot per call site that holds the CodeInstance it last called, checked against the task's world at each call:
  - nothing writes the slots at compile or invalidation time;
  - code in an older world still finds that world's code;
  - an image's slots start empty.
- **A new field on the CodeInstance for the result edges.** Not taken: the record lives on the analysis results, which images already keep, and no core type changes ([compiler §3.1](../reference/compiler.md#31-the-record)).
- **The mark as a flag beside a valid world range.** Replaced by a lowered `max_world` with the flag: every cache that checks worlds misses a marked CodeInstance with no change of its own (dispatch, `invoke`, `cfunction`, the slots).
- **Revalidation only where code is about to run** (dispatch, `invoke`, a `cfunction`, a slot's miss). Not taken: a caller invalidated above a marked callee infers it again, and the mark is lost; inference's cache miss revalidates too (compiler §3.3, at the time).
- **A slot at every static call during the compiler's own bootstrap.** Not taken: the call targets of the compiler compiling itself need not be cached, so a slot's miss could find no code; that code binds every call (C-67).

### G2's predicate and the code slot: options not taken (2026-11-15)

The plan's D-5, D-6 and D-7 ([the plan](../plans/2026-11-15-next-iteration.md) §2; [the review of 2026-11-15](../reviews/2026-11-15-conceptual-design.md) §4.3, §4.7 (e) and its second addendum). The rules now: [facts §2.2](../reference/facts.md#22-g2-stable-caches); [compiler §3.2](../reference/compiler.md#32-g2-as-a-predicate), [§3.3](../reference/compiler.md#33-one-compiled-code-per-result).

**G2's predicate**
- **The G2 bit one level deep:** every dispatch edge at a fact signature, every inlined callee's own bit, result edges anywhere; G2 claimed for all code compiled by facts, with the exception of a facts caller's edges into plain code. Replaced by the deep class: the bit did not tell which code unrelated loads end. Of the forks' 49 instances the nine loads ended, 40 carried it, and no instance of the deep class was ended (E-395). It also missed instances that rest on bindings alone (open issue 187).
- **The deep class computed by a walk where it is read** (the image's keep rule, strict mode, the counts; E-395's tool). Not taken: the bit decided at a CodeInstance's finish from its edges' bits gives the class with no walk, since callees finish first.
- **A callee named by its MethodInstance alone counted in the class** (E-395's walk followed CodeInstance edges only). Not taken: such an edge holds a backedge, so the callee's invalidation reaches the caller from whatever code the callee gets (E-416 (b)).
- **The demand rule** (the review's P3, second part): a request from code compiled by facts asks for a deep-G2 callee, and a callee outside the class is inferred again by the facts rule for that caller. Not taken now: more than half of a port's facts instances rest on such a callee, through 1,596 callees in 385 method names; inferred by facts all the way down, a fifth of 701 direct callees get a wider result (E-395). Looked at again after Base's surface (the plan's stage 5), by its gate's share.

**A call that only throws** (the plan's D-6; the review's second addendum)
- **Dispatched when it runs, from code compiled by facts:** a call at a fact signature with one method whose result is `Union{}` emitted as a dynamic call, its result kept and asserted, holding its fact and no edge to the callee. Not taken (mine, 2026-11-15; [open issue 194](../open-issues.md#2-design)):
  - its reach: the forks' own image instances in the class go from 1,983 to 1,986 of 4,799, upstream by facts from 1,382 to 1,383 (E-416 (c)). E-395's 61 % and 63 % took the rule at plain callers in Base too;
  - its edge: a method-table edge at the call's signature is not reached by a redefinition of the callee at the same signature (Julia invalidates a replaced method through its instances' backedges), and an edge to the instance carries the callee's own invalidation too;
  - its residue: where a change below the callee makes it return, the site raises a `TypeError` where plain code goes on.
- **The same with no edge at all** (the plan's wording, "a run-time site"). Not taken: a stakeholder's edit of the callee that makes it return would never reach the caller.
- **The same with the result `Any`.** Not taken: the code after the call becomes reachable, and a value merged with it loses its type: `x < 0 ? throw_inexacterror(…) : reinterpret(UInt, x)` is `Any`.
- **The same in code of either policy:** open, [open issue 194](../open-issues.md#2-design) (b), GT-21.

**Base's surface by the census** (the plan's D-8, stage 5; W-157, E-476 to E-480)
- **The boundary flag on Base's methods above a culprit** ([compiler §2.2](../reference/compiler.md#22-the-method-flag)). Not taken: a boundary gives code compiled by facts a facts copy of that one method; its callees keep their plain code, so a culprit further down keeps the copy out of the class. Only a fix at the culprit, or the demand rule, which copies down the chain, moves it.
- **The throwing helpers left untyped, with a call that only throws taken as a run-time site** (above). Replaced by patches to the helpers, which keep plain code's results and moved the share further (E-478).
- **`Base.inferencebarrier` in an error path** (no edge at all to the exception's constructor). Not taken: the call is then dynamic in plain code, which a closed build refuses; specializing the helper keeps it static and a fact.
- **Ownership by declaration of Base's functions that no package extends** ([facts §3](../reference/facts.md#3-fact-signatures)). Not taken in stage 5: it changes who is a pirate for Base's functions, against D-9's default, and buys under a point alone (E-476, E-478's what-if); a proposal of [open issue 218](../open-issues.md#2-design).

**The code slot** (W-101, built 2026-11-07; [the section above](#w-101-the-code-slot-options-not-taken))
- **What it was:** a static call that held only a result edge to its callee loaded its target through a slot of its own, checked against the task's world. When the callee was invalidated through its own edges, such a caller was marked, not invalidated, and revalidated at its next lookup where the callee's new result was equal. The compiler listed the result edges apart (`ResultEdges`); `JULIA_CODE_SLOT=0` turned it off.
- **Why it was built:** E-261 estimated that it would keep a quarter of what loads invalidate, and 56–91 % of the facts callers of invalidated plain code; E-265 put the forks' session after its loads at 0.2–0.3 s with it against 0.7–1.0 s without, on the earlier build.
- **Why it went:** on the nine unrelated loads its marks kept one instance and no time, for the forks and for upstream compiled by facts (E-393). It cost 8.5 % on Base's `precompile` test and 15 % more machine code in TraitWorld's image (E-283), and the defect of E-389 (copies of compiled code) came from it. Under the deep class no code in the class rests on a callee that can be compiled again to an equal result; what was left of its purpose is plain code under Revise, which is not the design's claim (the synthesis' decision 5).

**Terms retired:** *code slot*, *mark* and *revalidation* (of a caller), *result edges listed apart*.

### Further options not taken

- **Guarded devirtualization at run-time sites, postponed (2026-10-19):** a failed guard leaves its site on the slow path, silently, until the caller compiles again: a permanent cliff decided by what loaded when ([the speed plan](../../attic/writeup/plans/2026-10-19-principled-speed-plan.md) §2). Refined (2026-10-20, the user): the objection is to the permanent slowdown, and it goes away if the caller is compiled again in the background with the observed types and the new code is swapped in. In that form it is Optional ([compiler §1.6, §3.3](../../attic/writeup/reference/compiler.md#33-further-work-on-mechanism-3); [open issues](../open-issues.md) item 37).
- **The edge-level rule:** compile only concrete calls against the current methods and make abstract ones dynamic. Rejected in s22 for its cliff at abstract calls and for having no closed world for AOT. Adopted later in substance as the facts rule (s23, s28): the cliff is accepted as run-time sites, recovered by traits, and AOT is restated through declared targets.
- **Absorbing dependencies:** each package brings its ordinary dependencies into its own world. Rejected: two packages that absorb Makie conflict as soon as one defines a recipe.
- **Facts code calling compiler functions in the compiler's world** (open issue §2.27). Not taken: as a general rule it would break packages that extend the compiler for their own interpreter types; the edges to plain compiler code cost cacheability only, measured at 0.
- **Folds recovered by a mechanism,** where the facts rule had rightly stopped them. Three were designed:
  - **a compiler primitive that runs the library's member check inside inference** and fixes the result in the caller (W-40; [the plan](../../attic/writeup/plans/2026-10-26-w40-member-builder-fold.md) and its two reviews): a deadlock under the inference lock, records that crash edge walkers, the wrong world, load order. Gone with memberships in the type system.
  - **concrete evaluation over run-time sites, with the dispatches it performs recorded as edges** (W-56; [the plan](../../attic/writeup/plans/2026-10-27-w56-recorded-concrete-evaluation.md) and its review): unsound, since the static dispatch decisions inside the code that runs escape the recorder.
  - from [the memo on Base's introspection layer](../../attic/writeup/plans/2026-10-27-w57-type-introspection-layer.md): **kinds inferred plainly for every function** (G2 then loses "a new type at a kind" wholesale); **an assertion as the asserter's promise** (G1 fails at a redefinition below an asserted method); **Base's type helpers plain whoever calls them** (a new exception to G2).
  - Taken: Base's type-introspection helpers read fields with builtins and call each other by `invoke`, so they hold no call at a kind ([Julia's changes](julia-changes.md)).
- **`return_type` after loads:** freezing its answers at the first call; an optimizer for the answer cache (tried: it widened answers); a guarded fold. Not taken ([the plan](../../attic/writeup/plans/2026-10-19-return-type-after-loads-plan.md)); the rule is [facts §7](../reference/facts.md).
- **A module's option set after its methods ran, refused** (2026-12-06): the policy would stay as first read, and a later change would raise. Not taken: a session that re-evaluates a module (Revise) changes the option legitimately, and Julia's other compiler options apply to the code compiled from then. Taken: the change clears the policies cached on the module's methods' instances ([compiler §2.1](../reference/compiler.md#21-the-module-option)).
- **Owner-only functions** ([facts §1](../reference/facts.md#1-terms)) are the form in which "facts at non-public functions" (above) returned, once ownership gave the rule that was missing.

## 5. Ownership, pirates and strict mode

### Strict mode: variants not chosen

- **`HiddenMethodError` at calls** that would select a pirate from outside the code's dependencies (the views design), rejected in s25. It was the first reading of the user's request; a hostile review found that it needs a second cache, checked run-time calls and a cache owner per mode, and reduces no invalidation (`../explorations/strict-mode.md` §5).
- **"Never invalidated" by a skip predicate** for pirates, rejected in s25: it gives up rule P, and the refusal mode gives the same without it (`../explorations/strict-mode.md` §5).
- **Strict mode protecting plain code of packages, TraitWorld and trait modules' entries** (the prototype until 2026-10-28): narrowed to code of the facts owner and the plain code it rests on ([the strict-mode note](../../attic/writeup/plans/2026-10-28-strict-mode-on-facts-code.md) §3). The guarantee is about trait code; the wider scope refused pirates that change no code of the facts owner. Option (b) of its review, no edges from facts code to the compiler's code, would remove a class of plain code from the walk but changes a decision of the user's; listed for W-71.
- **Strict mode at load by the candidate index** (the decision of 2026-10-27): replaced, while the index waits for the store (PE-8), by validation's own record, which names the edge and the methods that match now (the note §2, §4).
- **Raising, not reporting, a pirate loaded before an image:** not possible without undoing a load halfway. A stronger form, the affected trait module's entries raising the recorded error when called, would be new machinery; not taken.
- **Strict mode as the default:** not chosen for now. The default session follows pirates, and strict mode is the stated guarantee's switch ([the rationale §2.5](../design.md#25-the-default-following-pirates-and-what-it-gives-up)).
- **Strict mode as an option only (s25)**, then the base of the framing (s29, the user: "Strict mode first for framing is yes"). The s25 statement: a method definition (at the prompt, by `include`, or an image's methods at load) is refused if it would win at a concrete fact held by trait-world code and its package is not a stakeholder of that signature; trait-world code is then never invalidated by a pirate; G1 holds; nothing changes at run time; if pirates never win, it never errors. The user: "I would love a mode that makes defining a winning pirate an error. If pirates never win then we never error." Prototype: TraitWorld 7b328a5 (`src/strict.jl`), 32 tests; `g2all` refused nothing, 0 misses; +0.54 s on a 4.1 s load of CSV, DataFrames and CairoMakie.

### Sealing, rejected

**What it was.** Sealing a package against later pirates (interface packages and trait wrappers, above). Later, the facts-mode recovery test (`../plans/2026-10-17-policy-in-compiler-plan.md` §3) suggested sealed abstract types and sealed functions, so that calls at abstract types become facts.

**Rejected (s28, the user).** The notion should leave the project entirely. One should not seal an abstract type but use a trait instead: the trait's declared signatures and result types, checked for every implementation, are the closed contract. The `isa` branches plain Julia emits over a known set of methods come from the call-site split instead: an operation on a `Dynamic` value branches over the registered implementations (at most four) and falls back to a dynamic call. TraitWorld's `sealed_call` exemption for its own machinery went with (D) ([`../open-issues.md`](../../attic/writeup/record/issues-closed.md), 2.26).

### Split packages: restructuring, or implementations, instead of joint owners

- **The case:** DiffEqBase defines methods of SciMLBase's functions on SciMLBase's types (`__solve`, `__init` on `AbstractDEProblem`; `Base.isempty(::CallbackSet)`): 28 pirates by the letter, NonlinearSolve and NonlinearSolveBase 22, OrdinaryDiffEqCore 3 (E-153's census). A trait module refuses them.
- **Restructuring:** move each method to the package that owns the function or a type (the solve front end into SciMLBase, or the abstract problem types into DiffEqBase). It changes SciML's package structure and its dependents.
- **Implementations instead of methods:** declare SciMLBase's interface functions as a trait's operations, and let DiffEqBase implement the trait for its own types. It works where DiffEqBase owns a type; where both the function and the types are SciMLBase's, there is no owned type to implement for.
- **`delegate!`:** data for strict mode only; it does not lift the refusal in a trait module.
- **Chosen: joint owners**, declared by the owner (the user, 2026-10-21: "if building joint ownership is simpler than restructuring SciML that is the pragmatic choice").
- **What a different structure would allow** (the inside-out plan of W-32, P6, Appendix A; none made). Eight one-line moves remove a pirate by the letter each, but no declaration, since DiffEqBase and OrdinaryDiffEqCore are named as joint owners anyway:
  - `Base.isempty` on `CallbackSet` and the two abstract callback types (DiffEqBase `callbacks.jl:81`, `:84`, `:85`) into SciMLBase, which owns the types;
  - `SciMLBase.isfunctionwrapper` and `unwrap_fw` on `FunctionWrapper` (DiffEqBase `DiffEqBase.jl:116`, `norecompile.jl:26`) into SciMLBase, which then depends on FunctionWrappers;
  - the `SciMLBase.isadaptive(alg) = false` fallback (OrdinaryDiffEqCore `alg_utils.jl:312`) into SciMLBase: it changes SciMLBase's contract (`false` where a `MethodError` came before);
  - `SciMLBase.interp_summary` (OrdinaryDiffEqCore `interp_func.jl:73`) narrowed to `Union{OrdinaryDiffEqCache, StochasticDiffEqCache}`; narrowing to `OrdinaryDiffEqCache` alone breaks showing an SDE solution;
  - Enzyme's `inactive_noinl` rule for `check_error!` (OrdinaryDiffEqCore `enzyme_rules.jl:25`) into `SciMLBaseEnzymeExt`.
  - Related: `promote_tspan` (DiffEqBase `solve.jl:858`) could move into SciMLBase; `Base.resize!(::LinearSolve.LinearCache, i)` (OrdinaryDiffEqDifferentiation `linsolve_utils.jl:124`) is a true pirate, to move into LinearSolve or replace by a function of OrdinaryDiffEq's own (Differentiation stays plain in P6); on the plotting side, Makie's moves into ComputePipeline and ShaderAbstractions.
- **Implementations instead of methods** remove none of them: a pirate names no type its definer owns, and an implementation follows ordinary ownership.

### A pirate silent unless strict mode is on, replaced (2026-11-15)

- **What it was:** outside strict mode a winning pirate was followed silently, as in plain Julia; the code it ended was compiled again, and nobody learned of it (open issue 177 (c); [design §2.5](../design.md#25-the-default-following-pirates-and-what-it-gives-up), "who learns").
- **Why replaced** (the plan's D-12, confirmed by the user's adoption of the plan, 2026-11-15; P7 (d) of [the review](../reviews/2026-11-15-conceptual-design.md)): the invalidation that ends the code holds the method and the code already, so telling costs nothing where nothing ends. Deep-G2 code is ended by nothing but a stakeholder's change or a pirate (E-395: no deep-G2 instance ended by nine unrelated loads), so a report there names exactly the pirates that cost such code.
- **What replaced it:** three tiers: reported by default, refused in strict mode, silent only by choice ([traits §12.2](../reference/traits.md#122-pirates)).
- **Not taken:**
  - *Strict mode on by default:* it refuses at a definition, so a session's order of loads decides which package fails, and an image's load reports rather than refuses (traits §12.3); GT-2 prices its check at a load.
  - *A report of every pirate by the letter:* 821 of 55,532 package methods in E-399's session are pirates by the letter, and most end nothing.

### Owner-only by default in every module that declares `facts`, not taken (2026-11-15)

- **What the plan's D-9 wrote:** each function of a module that declares `facts`, neither exported nor `public`, is owner-only by default.
- **Why not taken** (GT-23, choice (c), mine, 2026-11-15; E-431): declaring `facts` is the porting path's first step, one line in an existing package. Under that default the step changes who is a pirate: in E-431's session of the upstream packages by facts, 86 methods by CSV, DataFrames and StructArrays of Tables' internal interface (`istable`, `getcolumn`, …) would be pirates, 15 of them relied on by code compiled by facts. The library's own lowering would make 8 more, in a member's module at the library's internal functions.
- **What is taken:** the default holds in a trait module, whose option `owner_only` `@trait_module` turns on ([facts §3](../reference/facts.md#3-fact-signatures), [traits §12.2](../reference/traits.md#122-pirates)). A trait module states its interface by `export` and `public`.
- **Not taken either:**
  - *(a) No default; the declaration only:* the facts at a package's own helpers (E-396's run-time sites) would wait for each package to declare them.
  - *(b) The default with a list of exceptions by package:* a list of packages in the compiler's rule.

### Base's internals open to every package, replaced (2026-12-05)

- **What it was:** Base's functions and types that it neither exports nor declares `public` took methods from anyone, so a call of one at an argument typed `Any` or at a kind was a run-time site in code compiled by facts. In the compiler compiled by facts such calls were a fifth of a workload's dynamic calls (E-549).
- **Why replaced** (Q-3, the user, 2026-12-05: "On Q-3 I agree with option (a)."): the census shows what packages extend: 120 internal names, 557 methods, against 11,536 methods of public names, over CSV with DataFrames and NetworkDynamics with CairoMakie (412 modules). Declared `public`, the rest closes as Julia's `public` keyword intends (E-549: 20 % fewer dynamic calls in the compiler by facts).
- **What replaced it:** Base and its submodules carry the option `owner_only`, with the census's names `public` ([facts §3](../reference/facts.md#3-fact-signatures)).
- **Not taken:**
  - *(b) Only Julia's internal modules that packages do not extend:* the census shows most extend nothing; the gain is in Base's own functions.
  - *(c) Leave Base open.*
  - *The standard libraries closed too:* whether they are owners of their own is open issue 19, and no census of them is made.

### Further options not taken

- **Only winning pirates refused in trait modules,** under strict mode, as for plain code (open issue 20). Not taken: a trait module is new code, and refusing every pirate there is checked at the definition, independent of load order (Rust's orphan rule). The port's core, wrapped bottom-up, stayed free of pirates (E-155).

## 6. Checks and messages

### Concreteness required for every trait, made opt-in

- **What it was:** the prototype required concreteness for every trait and checked every field of the receiver type, declared or not (review of s27, `../reviews/2026-10-17-consistency-fresh-eye.md` §1). The sentence "a `DataFrame` cannot conform, since it is not deeply concrete" (TraitReport README) stated that prototype limit.
- **The options:** (a) required by default with a per-trait opt-out, matching the prototype and pay-off 3 as then stated; (b) opt-in as written, with the check narrowed to the key. (b) was recommended, since nothing in the facts proofs needs concreteness and abstract keys are sound as run-time sites. Session 27 measured the independent rationale: column code on `Vector{AbstractVector}` loses compiled code to loads (PlainTables loses 17 of 49 methods), `Vector{Dynamic{Column}}` loses none.
- **Decided (s27, decision 1; the user: "Per trait", "silent unless trait sets @warn_on_abstract or @concrete_only"):** opt-in per trait (TraitWorld 87c1fc1).
- **Three macros, then one declaration (s29, change 7):** `@concrete_only`, `@warn_on_abstract` (in two forms) and `@error_on_abstract` were to be replaced by one declaration with a level, the per-parameter grain to come later as its argument.
- **Replaced (2026-10-21, the user):** concreteness per part. A trait names the parameters and `Self` it requires concrete (`@enforce_concrete_only T Self`, or warns, `@warn_on_abstract`), and a bounded function the parts of its arguments; concrete mode got spellings of its own (`@enforce_fully_typed`, `@warn_not_fully_typed`). The reason: a guarantee the trait's author states per part, where one level for a whole trait or module could not say that `P` must be concrete but `U` need not. `@concrete_only` and `@error_on_abstract` are refused with the new spellings. Traits §11.

### The classification, replaced by the instance at the box (2026-11-15)

- **What it was:** each method at a trait was **classified** per argument, fully bounded or unbounded, by one inference at the trait with the compiler's check interpreter (`DefinitionCheckInterpreter`, an ephemeral cache), which recorded every use of the argument outside the contract. A list of forms counted as inside: the contract's operations and fields, passing on to an argument typed by the trait, `Dynamic{X}(t)` and `keep(t)`, `===` and `isa` against the trait, an equation's function. Storing the argument at a struct parameter or capturing it in a closure made a method unbounded, and constructors that set a parameter bounded by a trait were exempt. A member's check inferred each serving method in a cache of its own, kept its answers as the library's records, and made them again at a load without inference; strict mode inferred an image's checked calls again at its load.
- **Why replaced** (the plan's D-3, confirmed by the user's adoption of the plan, 2026-11-15; P2 of [the review](../reviews/2026-11-15-conceptual-design.md), its §3.5):
  - Four engines asked one question (the member check, the definition-time check, strict mode at a load, the fully typed check), each an inference with its own interpreter, cache and time.
  - The reading at the box agreed with the classification at 157 of 165 methods; the seven the classification alone reported were a stored value, an adapter, `promote_op`; both found four of five mistakes, and the fifth (`typeof(t)`) is no fault at a box (E-397).
  - Its costs: 0.5 to 0.7 s at each edit (GT-12, E-391); strict mode's inference at a load, 67 ms of 180 ms (GT-2, E-382); a method below an operation's body that widened a result was not seen (open issue 115); a keyword method at an intersection was refused (184 (c)); `sum(keep(t))` was accepted and differed by attribute (165).
- **What replaced it:** a method is bounded when its instance at the box makes no call, with a value at the box, that finds no method or only throws; the check reads that instance, which is the code a box runs; a member's check is its serving instances, kept with edges ([traits §7.3](../reference/traits.md#73-bounded-methods), [§5.10](../reference/traits.md#510-checks); [compiler §6.7](../reference/compiler.md#67-the-definition-time-check)).
- **What it costs:** "bounded" is wider: `typeof(t)` and `Wrapped(t)` are bounded, since they act on the box. That is consistent: the classification's other purpose, code per key, is Optional (the keys' page).
- **Not taken:**
  - *Fully typed at the box as the definition, every run-time site a fault:* a call left to run time that finds a method when it runs is Julia's function barrier (E-397's `setproperty!` with a name that is no constant); the prototype's fault classes keep it (mine, 2026-11-15).
  - *The check without the box,* reading the record of the instance compiled once at the trait: it needs the attribute (the review's §4.2, last paragraph).
  - *A check at a method's first call* for what the box cannot see (a trait whose parameters the signature leaves open): a second engine at a second time; such a method is not read.

### Further options not taken

- **The member check against the call's assertion, rejected (2026-10-29, the user; open issue 101):** accepting a member's result that infers wider than declared but not disjoint, since each call on a trait object asserts the declared type anyway. It moves an error from the declaration to the first wrong value. Its case, DataFrames' `RepeatedVector`, infers wide because of an abstract field; the fix is there.
- **The fully typed check (W-142; [compiler §2.7](../reference/compiler.md#27-fully-typed-mode))**
  - **A second walk in the library with the closed build's rules written again.** The library's walk of the session's inference was the check. Six of thirteen small programs differed from the build, in three patterns (`experiments/implementation/w142/`): the session leaves to run time what a build resolves by the members; the walk took a call inside Base as resolved where the build found a hole; the build has a limit the walk had not. Two rule sets drift. Not taken: the check is the build's own code run in the session. The walk is kept for what the build does not give, the root cause in the user's code.
  - **The check in a child process:** a real build with the output thrown away. Exact by construction. Not taken: it checks only what a build's process can load (a file's `main`, a package's function), not a function at a signature in a running session; it takes a process start and the loads; and the modes' check in compiled code cannot wait for it.
  - **The check ignoring calls inside Base.** The first check of TraitTables' table program listed 25 calls inside Base's `show` that the build does not have, because the build script replaces that method. Skipping calls below Base would agree there and hide Base's real holes ([open issue 179](../open-issues.md#2-design)). Not taken: the check reads the build script's replacements into an overlay method table, one list read by both ([open issue 181](../open-issues.md#2-design)).
  - **Defining the build's replacements in the session,** for the check's world only, and deleting them after. Not taken: replacing `show(::IO, ::Type)` invalidates the session's compiled code, twice.
- **Errors (open issue 177; [traits §11.3](../reference/traits.md#113-errors-and-their-messages))**
  - **The trait's method throwing a `MethodError` by hand** for a member's call outside the declared signature. Replaced by `OperationError`: Julia prints "This error has been manually thrown" for a thrown `MethodError`, and lists the trait's own method as the first candidate.
  - **The trait's method leaving such a call to dispatch,** so that Julia raises its own `MethodError`. Not taken: the trait's method leaves a further argument untyped on purpose ([lowering §2](../reference/lowering.md#2-trait)), so it takes the call.
  - **A check's error with its backtrace cut at the library's entry.** Not taken: a backtrace that is edited hides frames a library's author needs. The error is returned to the code at the user's line (the macro's own code, the runtime at a definition) and raised there.

## 7. Caches

### Caches across sessions: combination caches and view caches, removed

Two caches kept code compiled in a session for later sessions. Both were built for plain code and the package policy, and both are gone. The question they answered is W-66's: a cache keyed on facts and their origins ([decisions](../record/decisions.md) §5; closed open issue §2.72).

- **Combination caches** (session 20, `poc/interfaces/ComboCache`, commits 71c9b68, ff3ca4f; `session-notes/2026-10-15-20-crash-recovery-and-m8.md`). A session started with `--trace-compile` wrote its compilations; a detached builder generated a package that loaded the session's packages in the session's order with the recorded statements as its workload, and built it; `ComboCache.auto()` loaded the largest matching combination after each `using`. The cache was keyed by the packages, their versions and **the load order**, because plain code's validity depends on it: built in another order, the replay stored nothing for Makie's code. End to end: read, summary, plot and PNG 0.21–0.24 s after loading, against about 15 s without. Not continued when the design moved from package policy to the facts mode, which removes the load-order dependence for code compiled by facts.
- **View caches** (sessions 21–29, TraitWorld `viewcache.jl`): a package image per representation recorded in the session and flushed at exit, with an invalidation filter injected into the loader on stock Julia ([`../explorations/runtime.md`](../../attic/writeup/explorations/runtime.md), x12: `summarize` 3.5 ms against 31.8 ms with CSV and Makie loaded before). Deleted with TraitWorld's own policy and stock support (TraitWorld c533f3a, s29; [open issues](../open-issues.md), closed §4 item 1).

### Validation remembered for an unchanged environment, set aside

W-64 (julia-1.13 30a89bc2fe, f1866b9d4e; [the note](../../attic/writeup/plans/2026-10-27-remembered-validation.md); [its soundness review](../../attic/writeup/reviews/2026-10-27-remembered-validation.md)) recorded each image's validation outcome under a chain key naming the method table, and skipped the method lookups of code recorded valid in a later session with the same key. It saved 0.6–0.8 s of a 3.7–4.3 s load and about 0.5 s of the session (E-186), with a chain key in the runtime, a file store, a second sentinel in the walk and a soundness argument that took a review to get right. Set aside by the rule for performance work ([decisions](../record/decisions.md) §5, the user, 2026-10-27): it is not enabled by facts or traits, and its gain is moderate for its complexity. The change lives on julia-1.13's branch `w64-remembered-validation`. The principled lever for the load is open issue 73's facts images without edge validation under strict mode, which facts enable.

### The cache across sessions keyed on the environment, retired

W-62 (TraitWorld branch `session-cache`; [the cache note](../../attic/writeup/plans/2026-10-27-session-cache.md); [its design review](../../attic/writeup/reviews/2026-10-27-cache-design.md)) kept the code a session compiled, of both owners, in generated packages keyed on the whole environment (manifests, preferences, the Julia build) and split by dependency set, validated by Julia at load like any image's code. Off-workload sessions: the trait demonstrators 2.4 → 1.07 s, the facts-compiled SciML core with CairoMakie 19.4 → 6.1 s (E-180). Retired (the user, 2026-10-27) for the cache keyed on facts and their origins (W-66): the environment key empties the cache at any manifest change, the store is per environment and unbounded, the parts cost about 8 ms each at load, and nothing in it rests on the facts rule.

### Validity of a stored entry by fingerprints of the stakeholders' methods and a candidate index, replaced

Decided on 2026-10-27 for the facts-keyed cache (W-66; [decisions](../record/decisions.md) §5): an entry valid when, per fact, the fingerprint of the stakeholders' methods of the fact's function (F2) is unchanged, and when no method from outside the stakeholders that intersects a fact is new, gone or changed (the candidate index). E-195 kept all of C's 2,143 entries across an unrelated update. Replaced on 2026-10-28 by the user's answer to open issue 80, after [the store's review](../../attic/writeup/reviews/2026-10-28-facts-cache-store.md) (M1): Julia's validation of loaded code (`verify_method_graph`) checks dispatch at every edge exactly, plain edges included, handles recursive groups and world ranges, and takes a fast path on most facts edges. F2 hashed every Base method of a Base function, since Base is a stakeholder of each, and a plain callee's edge treated as a fact was not sound. The fingerprints stay for content (F1, F3, embedded values).

### Further options not taken

- **A store of optimized IR** for the cache keyed on facts ([the store's note](../../attic/writeup/plans/2026-10-28-facts-cache-store.md)). Paused: code generation is twice inference on the session measured (E-205), so a store's vehicle would be machine code.
- **A cache across sessions, not built for a time** (the user, 2026-11-14: "We don't build the cross session cache now. The measurement campaign should contain workloads that would exercise it and break down times in such a way that we can make a clear judgment."). On the table and ODE sessions no library code was left for it to hold: the images held it (E-372, [the proposal](../../attic/writeup/plans/2026-11-14-cache-across-sessions.md)). Replaced on 2026-12-05 (the user: "Build it."), after E-554: under `all` 5.8 of the 6.6 s a REPL session over upstream packages compiles is deep-G2 code compiled again in every session.

### The store as built, against W-62 (2026-12-05)

- **The vehicle is W-62's:** generated packages of the session's code, split by dependency set, validated by Julia at load ([the plan](../../attic/writeup/plans/2026-12-05-session-store.md); [its review](../../attic/writeup/reviews/2026-12-05-session-store.md), finding 10). W-62 was retired for four reasons; the store answers them:
  - *the environment key emptied the cache at any manifest change:* the key is the packages the code names, and a list has no build id; only an image is per set of builds, and a later session compiles it again from the list;
  - *the store per environment and unbounded:* lists are shared across environments; a budget of statements and a size cap;
  - *the parts cost about 8 ms each at load:* an image loads in about 1 ms (the review's probe A2); the key drops packages another key package requires;
  - *nothing in it rests on the facts rule:* the key's argument does (compiler §9): the stakeholders of a deep-G2 root's facts are in its packages' closure, so a writer that loads them compiles what any session would.
- **Not taken now:**
  - *A content key and a loader of the store's own* (facts §12's intended design): machine code independent of the builds it calls into needs its own relocation; F-27, C-52.
  - *Every root, the G2 bit aside:* the frontier keeps the stored class the deep class; recording roots outside it is measured in E-555.
  - *Loading an entry at the first compile miss of its key,* not at a package's load: a session would pay only for what it uses; a proposal.
  - *On by default in the product setting:* its plain code is mostly outside the deep class, and its trait packages' images hold their code.
  - *Packages' precompile workloads off by default, the store in their place:* precompiling halves (74 → 39 s) and the images shrink by a third, but the session with the store filled takes 7.3–7.6 s against 2.9–3.1 s with workloads, and its first run 34 s, past plain Julia's 13.84 s (E-556). The workloads put the packages' own plain code into their images; the store keeps only the deep class. Proposal: PE-37.

## 8. Compiling ahead

### A closed build's rules as a list, and fully typed in two words, replaced (2026-11-15)

- **What it was:** three mechanisms side by side: facts in a session, plain inference, and a closed build's list of rules of its own (compiler §7.6: the attribute's defaults turned, the split over every member, a cast that branches, `Core.attributed_call` refused, code inferred again in rounds). "Fully typed" meant what a closed build compiles, wider than code with no run-time site in a session, and the narrower sense had no word (GT-17).
- **Why replaced** (the plan's D-10, mine, 2026-11-15; P5 (a) of [the review](../reviews/2026-11-15-conceptual-design.md)): the three differ in one input, which calls count as settled. Listed as rules, each case was found and added on its own: a program with no member left an operation unresolved (open issue 184 (a)), `invokelatest` needed the build script's rebinding (181 (b)).
- **What replaced it:** what is final is the one input ([facts §3](../reference/facts.md#3-fact-signatures)); the closed rules follow from it ([compiler §7.6](../reference/compiler.md#76-a-closed-build)); a trimmed build is the facts rule with everything final ([facts §13.3](../reference/facts.md#133-trimmed-binaries)); fully typed has the setting as its parameter ([traits §14](../reference/traits.md#14-concreteness-and-fully-typed-mode)).
- **Not taken:** GT-17's proposal (b), a closed build that refuses what a session leaves to run time: one notion, but plain programs that build today under `--trim` would be refused.

### The composing claim narrowed to the API bound by a trait or concrete, rejected (2026-12-09)

- **The option:** a program builds ahead where it uses only the part of its packages' API that is concrete or bound by a trait, and the guarantee says nothing of the generic part.
- **Rejected** (the user: "a caller cannot see which kind an API is"): a call `p.modulate(v::Vector{Float64})` does not say whether `modulate` is concrete or generic, so a guarantee that needs the caller to know is no guarantee. The rule is put on the packages instead ([open issue 273](../open-issues.md#4-design)).

### An existential opened once per value read, not taken (2026-12-09)

- **The option:** a value read from a place with a trait's open parameter is opened once, and every use of it shares the type (`put3!(c, get3(c, 1))` passes).
- **Not taken** ([the review of FT-2's findings](../reviews/2026-12-09-ft2-findings.md), item 3): the build splits per call and keeps no link between two calls on one value, so a check that passed it would disagree with the build; keeping the link would need the compiler to insert a barrier after every read, code per member. Opened at each use, a method at the trait opens it once (Julia's function barrier), as Java's capture conversion and Swift's existentials do.

### A membership's parameter read at the member's first use, rejected (2026-12-09)

- **The option:** `HasTLength{L}`'s `L` read from `lengthtype(T)` at each member's first use, so a membership at an abstract type (`AbstractArray`) gives each subtype its own length type, and `UnitRange{BigInt}` is a member at `BigInt`.
- **Rejected** ([the review of FT-6's findings](../reviews/2026-12-09-ft6-findings.md), item 3): parameters are structural so that subtyping reads no method. A parameter computed at first use leaves `Vector{Int} <: HasTLength{Int}` unknown to inference before that use, and the common case loses its fold. The wide ranges break `AbstractArray`'s interface: they stay members at `Int` whose check fails at first use, as Rust leaves them out of `ExactSizeIterator`.
- **Also not taken:** a membership chosen by specificity, the narrower `@implement` at `UnitRange{BigInt}` winning over the one at `AbstractArray`: two memberships of one type at two instances of a trait make the instance a value belongs to depend on which declarations are loaded.

### A place typed by an abstract type, a set by use at every site, rejected (2026-12-09)

- **The option:** in a closed build, every place typed by an abstract type that is no set (`Any`, `Exception`, `AbstractString`) is a set by use, its members the types stored at it, so `showerror(io, e)` builds.
- **Rejected** (the review of FT-6's findings, item 1): a site that also receives a value the build does not follow (a builtin's result, a foreign call's, a value the runtime made) would count that value as every value of its type, as W-191's runaway did for `Column`. The rule taken counts only closed sites, and refuses the others.
- **Also not taken:** `IO`'s `write` results joined in a build only, leaving the session's `Any` (item 2): the results are the same in both, and a declaration says so in both.

### A build's queue bounded by a count of a method's named instances, then by a count of their depths, replaced (2026-12-19)

- **What it was:** the build's queue, which every native output runs, followed an invoke that names its method instance for at most four instances of one method (julia 42681be784), then for instances at most four distinct depths of their signatures (7313196285, W-191).
- **Why replaced** (W-194, mine; [open issue 302](../open-issues.md#5-implementation-and-measurements), E-618, E-619): a count of instances cut a split's branches (`csvdf`'s 28 cell types compiled 4); a count of depths assumed that a recursion over growing types grows deeper, and one that grows a tuple's length, a union or an integer parameter keeps one depth, so the queue never ended: Julia's `Compiler/inference` test ran out of memory, and a package whose code reaches such a recursion was never written.
- **What replaced it:** the bound inference itself puts on a recursion ([compiler §7.6](../reference/compiler.md#76-a-closed-build)): the queue's chain of instances as inference's stack, `type_more_complex` where the call's edge repeats.
- **Not taken:** compiling the call past the bound at the signature inference limited it to, one instance for every later step ([open issue 303](../open-issues.md#5-implementation-and-measurements), its proposal); a package image that follows no named instance, as Julia's does not (the decision log §14: an invoke is no dynamic call, its target's code runs).

### The library's own call of its `__init__` at a trimmed build's load, replaced; a call in a build driver, every module's `__init__` early, and a new field of a module, not taken (2026-12-19)

- **What it was:** the library called its own `__init__` in its module's body where a trimmed build loaded it from its source.
- **Why replaced** (W-197, mine; open issue 312; E-633, E-634): a module's body does not run where the module loads from its image, and every build loaded the library from its image: the build's process had no hook, so it checked no member, expanded no definition and made no record of the memberships images activated; a system image's process had the same gap.
- **What replaced it:** the library's module, a mark the image keeps; Julia runs that module's `__init__` wherever a process loads it ([compiler §10.1](../reference/compiler.md#101-definition-and-image-hooks)).
- **Not taken:** a call in `juliac-buildscript.jl` or `make_executable`'s driver (one driver among several, and the case missed was a load path, not a driver); running every module's `__init__` in a build's process (it changes plain packages' builds: their state made in the build and kept in the output, an `atexit` hook registered twice); a new field of `jl_module_t` for the mark (a layout change, where a bit of `trait_options` is copied into the image as it is).

### A member check at `Equatable` that passes where Base declared the member, and a contract of the library's for `Equatable`, not taken (2026-12-19)

- **The case** (W-198, mine; open issue 314; E-640): the member check read only the library's contracts, so it refused Base's `Rational` and `Complex` members of `Equatable` at their first use, and skipped `Equatable` among a trait's supertraits.
- **Not taken:** passing the check where Base's own declaration made the member (open issue 314's proposal): it would accept a family member whose `==` may be `missing`, the fault the set exists to refuse; giving `Equatable` a contract in the library's layout, as `Comparable` has: a second contract of one set, beside the declared signatures that name it.
- **What was built:** one check, the declared signatures that name the set, read wherever a member is checked ([traits §10.4](../reference/traits.md#104-bases-declared-signatures)).

### The member queue's unbounded check ahead, replaced; a member past its bound refused or checked by inserted code, not taken (2026-12-19)

- **What it was:** the member queue asked the hook for every (member type, set) inference noted, bounded only by one answer per pair.
- **Why replaced** (W-196, mine; open issue 305, [closed](../../attic/writeup/record/issues-closed.md); E-626, E-627): a member whose operation's code reaches a member one level deeper, in a branch never taken, kept the queue checking deeper members without end at a session's first call and in a closed build's check.
- **What replaced it:** the bound inference puts on a recursion, along the queue's chain of members ([compiler §10.4](../reference/compiler.md#104-the-member-hook)); a member past it is checked at its first use by dispatch.
- **Not taken:** refusing a member past the bound (a fault would refuse a program whose deeper member no run reaches); a check inserted into code the inliner keeps static (a mechanism the design does not have, where dispatch already checks a first use); the call past the bound typed `Any`, as a failed use is (the check of the member that noted it reads the result, and would fail a member that holds: open issue 307 for the failed use).

## 9. Changes to Julia, reverted or moot

### The bounds check's refinement at a stand-in redefined in `Compiler` at run time, replaced; a lattice layer of the check's own, not taken (2026-12-20)

- **What it was:** the bounds check's first call redefined `Compiler.conditional_change` with `Core.eval`, its new branch reading the check in progress from a global.
- **Why replaced** (W-192 move 2, stage ne3, mine; E-654): a precompile process refuses evaluation into the closed module `Compiler`, so the check could not run at a module's end while a package precompiles; in a session the redefinition ended code compiled before it, and the second call compiled again.
- **What replaced it:** `conditional_change` takes the interpreter, its default the lattice's rule; the check overloads it for its own interpreter ([compiler §11](../reference/compiler.md#11-changes-useful-without-traits)).
- **Not taken:** the lattice as the argument that dispatches, a lattice layer of the check's own (every lattice operation would need a forwarding method at the layer).

### The invalidation filter and other Julia pieces, reverted or moot

**A global invalidation filter**, ignoring later definitions, is unsound for ordinary code. The prototype's filter was Julia pieces 2 (the invalidation policy hook, the old trait-world filter, both halves) and 4 (the post-inference hook). The facts compiler superseded them, and both are reverted (julia-1.13 c4f7e76a2f); `Compiler/src/reinfer.jl` is upstream's again, and their commits remain in the branch's history (4d8eeebc19 to 87dcf22015).
- What the filter did, measured in s23: it protected code from a definition only if the definer owned no type in the code's signature (review F1, fixed in 280612ed2f; before, a user's redefinition of its own implementation left the worker stale). CSV and DataFrames loaded after TraitMakie invalidated no PlotCore code and 14 machinery methods (285 on stock). CSV, DataFrames and CairoMakie loaded after TraitDifferentialEquations still invalidated 2–4 ODECore methods and 323 machinery methods: pirates of Base (OffsetArrays, StatsBase, Durations), which invalidate by design, and owned methods (InlineStrings, Unitful) reaching Base methods compiled for trait-world callers, which the insertion half did not protect.
- Wrapping by facts settled it in s24: with nothing skipped, 0 facts-owned CodeInstances were lost to any of twelve loads, in any order (`../explorations/wrapping-by-facts.md`, "Validation").
- **Better invalidation precision** alone is largely upstream in Julia 1.12, and not enough on its own.

**The Julia work list of s25** (`../explorations/julia-support.md`, "Review for wrapping by facts and strict mode"): drop pieces 2, 4 and 6 (a dispatch check in codegen) from the upstream list; keep 1, 3, 5, 7, 8 and 9–12; add 13 (instrumentation of foreign CodeInstances); no trimming piece for foreign CodeInstances; in the order 10, 9, 11 (through 1.13's declared `CompilerPlugins.typeinf` hook), 12, 5, 13, 1, 3, then 7 and 8. The first upstream proposal was to be "first-class foreign cache owners" (5, 9–13). Superseded in s29 (change 9 of the decisions review) by the work list of [the compiler reference](../reference/compiler.md).

**Pieces 11, 12 and 13 are moot,** artefacts of the external interpreter. Piece 11 was deferred in s27 over two obstacles: 1.13's `typeinf_edge` cannot join a policy frame to a native caller's stack (so the replacement ran the owner's inference synchronously), and the barrier for asserted effects over run-time sites (G1.10) had no place in the plugin replacement (`../explorations/julia-support.md`, last section). Under (B) it is moot. Piece 16 (`@interpreted`) belongs to the deferred AOT annotations.

### Stock Julia support, dropped

**What it was (s23).** The move to Julia 1.13.2: TraitWorld ran on stock 1.13.2 and on the patched build (`julia-1.13/`, a worktree of `julia/` on `trait-world-1.13`, built in s23). On stock, strict mode's 32 tests and the hook tests were skipped (343 tests patched, 308 stock, in s25; 364 and 319 in s27), and overrides after an implementation were refused at checkpoints (declarations, a trait module's end, a signature's first call, `check_overrides`) rather than when the method is defined, which needs a hook at method insertion.

**Dropped (s29, the user; plan P-b).** TraitWorld requires the patched build; its stock-only paths go. Stock Julia appears only as a baseline, and says so. The checkpoint `check_overrides` remains in the code beside the definition hook (`TraitWorld/src/hooks.jl`, `_override_violation`).

### The inliner changes: a facts-only form, then a narrower general form

- **First, under facts only (s29, the performance phase).** An invoke kept the fact signature: the inliner did not widen a non-inlined call to its compileable signature in facts code (julia-1.13 da4726c5cc); and an inference cycle's members inlined each other in facts code only (4102b7a7a7), so that the plain baselines stayed stock, although it would help plain recursions too. As written, the first overrode `@nospecialize` for non-inlined calls from facts code and missed concrete-`Vararg` facts. The general form proposed for upstream: prefer an existing exact specialization.
- **The first version of the performance note said both were harmless in plain Julia** and needed only a facts version. The review (`../reviews/2026-10-19-performance-phase.md`, A1, verified on stock 1.13.2) showed otherwise: a varargs `@inline` wrapper inside a two-type recursion runs 56× slower in plain Julia too (22.5 ms against 0.40 ms, 16.8 MB against 0 bytes), with the same `Vararg{Any}` specializations.
- **Ungated (the user: "Apply to all code"; julia 61852d8fb1).** A first general form, "keep any exact specialization inference made", crashed the system image build: an exact specialization at a non-concrete signature is not code to call. Restricted to dispatch tuples, it then also overrode Julia's widening of kinds (a `Type{Float64}` passed to a `::DataType` argument), the review's B2: that changed what the certificate sees and grew the system image by 2.2%. The final rule keeps the exact specialization only when the compileable signature merely widens a varargs tail; the system image grows 0.4%. So the plain baselines are patched-plain, and stock comparisons use the stock binary.

## 10. Libraries and ports

### Automatic differentiation by a library-owned dual number, superseded

In s23, TraitDifferentialEquations was to use a dual number type owned by the library (`LDual{N}`, option 2), with ForwardDiff joining the trait world later through a trait wrapper. Superseded in s24 by wrapping by facts: Rodas5 uses ForwardDiff's own `Dual` with the solver's tag, called directly (TraitDifferentialEquations 702402d). AD in the review of s23 (F10) dissolved with it.

### Further options not taken

- **An error naming the `using` when code loaded on demand is reached below top level** (open issue 77, option (b)). Not taken: it changes the API; entries through `invokelatest` keep upstream's calls at no measurable cost (E-182).
- **Old APIs above a lean core: options not taken** ([the memo](../../attic/writeup/plans/2026-10-27-lean-core-old-apis.md) §3):
  - **package extensions only:** `hist(x)` would need `using StatsBase` first. Rejected for functions; right for a key's implementation.
  - **a registry of implementations by key, loaded at first use** ([the exploration](../../attic/writeup/explorations/load-on-demand.md)): more than needed. Loading stubs for functions and extensions for keys, with entries through `invokelatest` (E-182).
  - **old recipes translated into the core's form.** Not taken: they run as upstream's plain code above the core, through a hand-over.
- **A port-side fix set aside as "a step around the design",** when it applied a rule of the references: the eraser at DataFrames' display entry (E-323). The misreading led to `IO` as an open set ([chapter 2](#2-memberships-and-implementations)); the eraser at the author's entry is the idiom ([the lessons of the episode](../../attic/writeup/reviews/2026-11-09-io-porting-lessons.md), L6).

## 11. Plans, claims and terms

### Plans, thresholds and settings superseded

- **The plan of s23:** TraitWorld at the current design, then the demonstrators (TraitDifferentialEquations, then TraitMakie), then an upstream proposal; wrapping and sealing later. Superseded by the order of work in [state §6.3](../state.md#4-what-is-next).
- **The plan's numeric threshold for `all` (P-a):** a go/no-go rule of at most 5% mean slowdown and no group above 20%. Replaced as the criterion by the user's principle that a slowdown is tolerated if a trait redesign recovers it (s29), and then moot (change 9): `all` is a test bed, so (B) is needed regardless of BaseBenchmarks. The principle governs trait code and the plain code it reaches.
- **`--compile-by-facts=all` as a user setting.** Made a test bed (s29, plan P-c): in the Compiler copy it changed values (`map(f, Real[])` was `Vector{Any}`), and it gives plain code the protection the thesis attributed to traits. The in-tree mode answers a run-time `return_type` by plain inference in its own cache owner (`PlainRTInterp`), so `map(f, Real[])` is `Vector{Float64}`, as in plain Julia.
- **The forks (demonstrator 4)** were paused at M5 (s29, the user: "Pause the forks for now"), then run on the new compiler.
- **Workload extensions written by hand** (the forks' `CSVDataFramesInlineStringsExt`) are a workaround, to be replaced by AOT from declared targets ([traits §13](../../attic/writeup/reference/traits.md#13-compiling-ahead)).

### Claims withdrawn

- **"Performance: no cliffs"** as a section of the notes. Its claims are restated by [the rationale §2](../design.md#2-the-argument-in-four-steps) and measured in [`evidence.md`](evidence.md).
- **"Loads do not change speed" as a property of traits.** The control showed that load protection belongs to the facts rule, for any code ([`evidence.md` §1](evidence.md#1-the-guarantee)).
- **Numbers of earlier prototypes** that the current documents no longer cite: first calls through view caches ("about 3 ms in every load order"), first-call numbers from before s29, and a 2.09 MB trimmed binary of `experiments/world` that predates keys and has not been rebuilt. The evidence log in session order is [`../design-findings.md`](../../attic/writeup/design-findings.md).
- **The research's "Ours" column of s22** (`../record/other-languages-research-2026-10-16.md`) describes the design of that date: compiled "per representation", "dynamic operations, dynamic call (per conformance)", no storable dynamic value, "owner, or a delegate the owner names (rule 3)", "the image of the package that chose the type (rule 4)", "dynamic Julia, above the trait world". [`other-languages.md`](other-languages.md) has the current column.

### Terms retired

| Old term | Now | Changed |
|---|---|---|
| conformance (the noun) | implementation | 2026-10-19 |
| implementing type, implementing value | receiver type, receiver | 2026-10-19 |
| representation, projection | key: code compiled for what the bound can see | s22 |
| layering, trait wrappers, calls upward, sealing | the facts rule: trait code may call any Julia code | s23–s29 |
| the trait world and ordinary code, as worlds | trait code and plain code, compiled by facts or plainly | s29 |
| open method, `@open` (a method that uses its argument beyond the contract) | unbounded method, `@unbounded`; *open* is kept for traits and types, where it says who may join | 2026-11-12 (open issue 176) |

The verb stays: a type still *conforms to* a trait, and the query is still `conforms(T, X)`. The glossary's [retired terms](../../attic/writeup/glossary-retired-terms.md).

### Further options not taken

- **Speed gates with numbers:** the goal's task within Python + 1 s, in five stages ([the plan](../../attic/writeup/plans/2026-11-08-python-speed.md)). Retired (the user, 2026-11-09: "Okay the speed plan goals were too ambitious. We hereby retire all strict speed gain gates we have been working under. We still care about speed but there is no concrete goal to try to achieve, and we are more interested in principled holistic/broad gains enabled by facts and traits rather than in patching details here and there.").
