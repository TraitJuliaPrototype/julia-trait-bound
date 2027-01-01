# Types as sets, and the way from Julia to Rust

**Status:** a note for discussion; not a rule, and not a proof. The user, 2027-01-01: "Is there a mathematical way to study and discuss type system issues such as this and our traits?"; "Can we look at plain Julia's generic code as one end of a spectrum and Rust as another and show how we interpolate the two?"; "Yes please." One choice in it waits for the user (§5), one is proposed (§3).

**In short:**
- Two relations and seven laws describe what our traits do to Julia's types. The faults of `tjoin`, finding 1228 and the hole that Julia 1.14 closes are each one broken law.
- Julia and Rust differ on separate axes, not on one line. Three statements say what it means that we lie between them. The third is false today, because of unions.
- So the decision on unions is: does the third statement hold for every type variable, or where the author asks for it?

## 1. The model

- **A world** `w` is a set of methods and a set of memberships. Loading adds to it; `delete_membership` and a deleted method take away.
- **A type `T` stands for a set of values, `⟦T⟧w`.** For a trait `X` it is the values whose type is in `X` in `w`, so it grows with the memberships.
- **Two relations between types:**
  - `S ≤₀ T`, *declared*: Julia's subtyping by declared supertypes. It does not know `w`.
  - `S ≤w T`: the same with the memberships of `w` as further steps. It contains `≤₀`.
- **Two equivalences:** `S ≡₀ T` and `S ≡w T`, each relation both ways. With `S` in `X`, `Union{X,S} ≡w X`, but not `≡₀`.
- **A type value** is a value too: `⟦Type{T}⟧` is every `U` with `U ≡₀ T`.

## 2. The laws

| | The law | Where it was or is broken |
|---|---|---|
| L1 | **Sound.** `S ≤w T` implies `⟦S⟧w ⊆ ⟦T⟧w`. | Julia before 1.14: `Type{Tuple{Int}} <: DataType`, though `Tuple{S} where S<:Int` is in the first and no `DataType` (finding 1236) |
| L2 | **No question sees the spelling.** If `S ≡₀ S'`, every question answers the same for both. | the cause of the same hole: the rule asked for the kind of the type *as written* |
| L3 | **Growth.** If `w ⊆ w'`, then `≤w ⊆ ≤w'`. So a "yes" ends only when something is taken away, and a "no" by any addition. Each recorded "no" needs an edge, and a removal must end each "yes". | findings 442, 470, 934 (removal); 426 (a "no" with no edge) |
| L4 | **What outlives `w` asks `≤₀`,** or carries its worlds. | finding 1202; gate n408 |
| L5 | **A type lies under its own wrapper.** `W{A}` can be made only where `A` met the bound of `W`, so `W{A} ≤₀ W`, whichever relation the bound was met by. Rust calls this *implied bounds*. | finding 1228, repaired by stage `wrap`; what is left is 1273 |
| L6 | **One equivalence** serves `==`, `hash`, `Type{T}`, type parameters and the keys of dispatch. | finding 1227: `==` at the top level uses `≡w`, all others `≡₀` |
| L7 | **A join is an upper bound and does not depend on `w`.** | the rule of finding 1200, which holds; before it, 1164 and 1203 |

**What the checker says** (E-1024, 2027-01-01; `experiments/tools/laws/`, 219 and 113 million questions at random worlds on two builds). It asks a build each law, makes each violation small, and asks v1.13.2 whether it is plain Julia's. On `next` it finds ten new rules of faults (1247 to 1256) and nothing that they do not explain. It corrects the laws above:
- **The aim is "nothing beyond plain Julia's".** v1.13.2 itself breaks transitivity, L5, L6 (equal types with two hashes) and L7 (a join that is not above both), each at types with a variable whose bound is not written (1320).
- **L2 is too strong.** `===`, `typeof(T)` and `T isa UnionAll` see the spelling, and may. It holds for which values a type has, and for its place in `<:`.
- **L2 and the bounds of a variable contradict each other** (1248). `Vector{X}` and `Vector{T} where X<:T<:X` are one type, but the bounds ask memberships and a parameter does not, so the second takes `Vector{Union{X,Int}}`. *Proposal:* a variable whose two bounds are one type stands for that type alone.
- **L3, growth, holds for `<:` and `isa`, not for dispatch:** a new membership can make a call ambiguous.
- **L5 and transitivity together ask for more than stage `wrap` gives** (1273).

**Why a join cannot do better.** With `S` and `D` both in the traits `X` and `Y`, and unions set aside, `X` and `Y` are both upper bounds, and neither is below the other. There is no least one to choose. An intersection `All{X, Y}` would be one, but it changes with every membership loaded (L7). So the join goes to the declared tree, and that is often `Any`.

**Which relation each operation asks**

| Operation | Relation |
|---|---|
| `<:`, `isa`, dispatch, bounds of a method's variables | `≤w`, with an edge |
| `typejoin`, inference's joins and limits, "recorded already?", a field declared again | `≤₀`, `≡₀` |
| equality inside a type parameter, `isa Type{T}` | `≡₀` (gate n45; E-1022) |
| `==` at the top level | `≡w`, the exception |

## 3. Finding 1227: `==` of types

**Proposal: `==` of types asks `≡₀` everywhere.**
- It follows from L6 (which v1.13.2 breaks elsewhere, 1320, but not here). `Union{X,S} == X` is then false, as the hashes, `Type{X}` and a type parameter say already.
- "Each is a subtype of the other" stays what it is, and can be asked: `A <: B && B <: A`.
- It agrees with Julia 1.14, where `Type{T}` is by definition every type `==` to `T`.
- **Cost:** one assertion of gate n45 ("at the top a membership counts"). Plain code sees nothing: without a trait the two equivalences are one.
- **What would show it wrong:** code in the ports that compares a trait with a union by `==` and is right today. Not looked at yet.

## 4. From Julia to Rust

| Axis | Plain Julia | A method at a trait | A fully typed package | Rust |
|---|---|---|---|---|
| A type variable stands for | any set of values | any set of values | one type that values have; at a mixed type the call is checked (1161, on hold) | one type |
| Generic code is checked | when it runs | at its definition, at the trait's box | at its definition, whole | at its definition, whole |
| Where a proof is missing | a call at run time | a call at run time; refused where the scope says `bounded` | refused | refused |
| A caller may rely on | the callee's whole body, as inferred | the operation's declared result | declared results across packages, inferred ones within | the signature |
| Who may declare a membership | no such notion | the trait's or the type's owner; a pirate's is followed | the same; strict mode refuses a pirate that wins | the trait's or the type's owner |
| Two methods that both fit | the more specific | the more specific | the more specific | not allowed |
| Code is made | per type of the values | the same; once for a box | the same | per type; once for `dyn` |

- **The last two rows do not move with the others.** We keep dispatch on all arguments, and code may look at a value's type. So our right end is not Rust. It is a language with Rust's checks and Julia's dispatch.
- **The fourth row has a language between the two:** Blood checks callers against a summary inferred from the body ([the research note](../record/other-languages-research-2027-01-01-blood.md)).

**"We lie between" means three statements:**

- **E1, the left end.** A program with no trait means what it means in v1.13.2. *Standing:* held by tests (E-1017: 208,015 pairs of types; Julia's own tests), with the exceptions that [facts §2.1](../reference/facts.md#21-g1-identical-or-error) names.
- **E2, between.** A step to the right only adds errors. It never changes a result. This is what the literature on gradual typing asks of a language whose types are optional. *Standing:* G1, "identical or error", says it for how code is compiled. For the package check it is meant; I did not find it written in the goals, the facts or the traits reference.
- **E3, the right end.** A generic method that passes the check never lacks a method, whatever members it is given, now or later. *Standing:* **false.** Unions break it (1118, 1181, 1206), a box at an operation on two values of `Self` (1182, 1184), and a result that a later method makes unprovable (1163; stage `result`).

## 5. Unions, in these terms

**The question is what the variable ranges over.** For a trait `X`, Julia's `T <: X` says `⟦T⟧ ⊆ ⟦X⟧`, a *subset*. Rust's `T: X` says that `T` is *one of the types* in `X`. A union of two members passes the first and not the second.

**When the difference does not matter.** Call `Self` *alone* in an operation if it is the type of one plain argument, or the plain result, and appears nowhere else.
- If `Self` is alone in every operation of `X`, a union of members has all of `X`'s operations: each value brings its own.
- **Two limits, found by the model in Lean** (E-1027). *A box:* a plain result `Self` is not safe there. The operation gives the object and not a box, so `f(x::T) where {T<:Again} = Vec(again(x), x)` raises (1264). *A member that holds a union:* `Vec{Union{M,S}}` is one type and a member of `Col` by `Vec{T} where T`, and the member's own method may need two values of one type (1181).
- It is not alone in `+(::Self, ::Self)`, `push!(::Vector{Self}, ::Self)`, `zero(::Type{Self})`, or a result `Vector{Self}`. There a union may lack the method.
- **So the trait's declaration tells whether the question arises, and 1182 and 1184 are the same question as 1181.** Rust's rule for which traits allow `dyn` is of this kind.
- **What the criterion does not cover:** code that makes a type from a value (`w = [v[1]]`, `Dict(x => 0)`), also with no trait at all (1162).
- It is not finding 1149, which asked whether the operations have a method at the union and was wrong at `zero(Union{Int,Float64})`. This one reads the declaration only, and `zero(::Type{Self})` fails it.

**Why the criterion holds: sums and products** (the user, 2027-01-01: "is the whole algebra of types with unions, structs and enums as sum and product types stuff relevant here?"). A struct or a tuple is a product, `A × B`. An enum is a sum, `A + B`: one of the two, and which one is kept.
- **A function out of a sum is a function for each part.** So an operation with one plain `Self` has, at `A + B`, just the methods that the members bring.
- **Two places of `Self` make products of sums:** `(A + B) × (A + B) = A×A + A×B + B×A + B×B`. The members bring the first and the last. The two in the middle are the `MethodError`s of 1118 and 1181. With `n` parts and `k` places there are `n^k` cases, and the members bring `n`.
- **Tuples distribute over a union, vectors do not:** `Tuple{Union{A,B}}` is `Union{Tuple{A},Tuple{B}}`, and `Vector{Union{A,B}}` is no union of vectors. So `Self` inside a `Vector` is not alone.
- **Julia's `Union` is not a sum. It merges equal parts.** A union of different concrete types is as good as one, since each value knows its type. But `Union{Missing,T}` at `T = Union{Missing,Int}` is `Union{Missing,Int}`, and one level is lost; an `Option{Option{Int}}` keeps both. So in generic code `Union{Missing,T}` does not mean "missing, or a `T`" for every `T`.
- **`OneOf{U}` and `Option{T}` are sums that are one type.** The membership check at `OneOf{Union{A,B}}` asks for all four cases (1211).
- **A box of a trait is a sum over its members, and an open one:** every membership adds a part. A closed build closes it, which is why it can branch over the parts. A generic method is the product: one function for each member. E3 says that no factor is missing.

It names the missing cases, and a check can count them. It does not choose between B, C and D. It does speak for a rule both can keep: *unions for values, a sum type where a type variable needs one type.* It is silent on mutation, on worlds and on subtyping between the parts.

**What the model in Lean says about the choice** (E-1027, 2027-01-01): E3 is false under each option as worded, and each but today's can be repaired. The comparison, and what it changes in my proposal, is in [the note on unions](2026-12-26-unions.md) §8.

**What is left to decide.** The laws do not choose the quantifier. They say what each choice gives:

| | E3 holds |
|---|---|
| `T` is one type always (option C of [the note on unions](2026-12-26-unions.md)) | for every checked method |
| `T` is open, checked where a call is mixed (B) | never by the signature alone; each mixed call is checked |
| both, and the author writes which (D) | where `@enforce_concrete_only T` is written, if it keeps out every type that holds a union (1265). Not for traits in which `Self` is alone: the two limits above |

The criterion makes D cheaper than that note says: the annotation is needed only where `Self` is not alone, or where the code makes types from values. The checker could say so at the definition. How many methods of the ports that leaves is not counted.

## 6. Order of inference (findings 954, 959)

If every step of inference is monotone on an order with no infinite ascent, the least solution of a cycle is the same wherever inference enters it. Two entries give two answers, so a step is not monotone. The candidates are the limits on recursion and on the size of types. A verdict with one answer is either defined from the least solution, or from a limit that does not look at the order. This says where to look; it repairs nothing.

## 7. What it does not do

- It says nothing about time, size, messages or the porting work.
- It proves nothing about the code. Julia's full subtyping is undecidable, so a proof covers a small core ([Belyakova and others, PLDI 2024](https://julbinb.github.io/files/papers/pldi2024_dec-julia-sub.pdf)). The plan for one: [a formal semantics](2027-01-01-formal-semantics.md).
- [The proofs](../design/proofs.md) of G1 and G2 take subtyping as given. The laws state what they take as given.

## 8. A checker of the laws (stage `laws`, E-1024, at work)

A tool in `experiments/tools/laws/`: it makes small types, wrappers with bounds and memberships at random, and asks each law of a build: L1 by values, L2 by two spellings, L3 and L4 before and after a membership is added and taken back, L5 to L7 directly. The laws that name no trait run on v1.13.2 too, as a control. It would have found 1228: the types of the earlier random pairs had no wrapper whose bound a membership meets.

## Sources

- Julia: [subtyping defined](https://hal-univ-tlse3.archives-ouvertes.fr/INRIA/hal-01882137) (Zappa Nardelli and others, 2018); [world age](https://arxiv.org/pdf/2010.07516v2.pdf) (Belyakova and others, 2020).
- Rust: [a-mir-formality](https://rust-lang.github.io/a-mir-formality/), an executable model of its types and traits.
- From memory, not looked up: semantic subtyping (Frisch, Castagna, Benzaken); gradual typing and its criteria (Siek and others).
