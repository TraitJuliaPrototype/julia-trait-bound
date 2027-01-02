# A formal semantics of a small core

**Status:** adopted, 2027-01-01. The user: "Can we aim for a formalization of the semantics?"; "Yes please." to the plan below in short. It runs beside [the one session](2026-12-24-one-session.md), not ahead of it. Work item W-200, experiment E-1027. **Step 1 is done** (2027-01-01, `experiments/formal/README.md`): the core runs (790 lines), S4 is false under each option as worded, and B, C and D have a repair without a counterexample up to the sizes searched. **Step 2 is done** (2027-01-02, E-1031, the same README §8): of 5,760 random programs the model and the build agree on every subtype test, and but for 3 of 115,737 calls on the method and 4 of 115,583 runs on the end. Where they differ is the package check: the build's passes wrong programs in six ways with no union and no box among the values (findings 1310 to 1314, 1319). Next: step 3, S4 for option C first, since its check looks at no caller.

**In short:**
- A small model of the language that runs, in Lean; then the same random programs in the model and in the build; then proofs of four statements, checked by machine.
- The first version needs only enough to state one question: does a generic method that passes its check ever lack a method? That is the union decision, which waits for the user.
- It proves things about the model. Only the comparison says anything about the code.

## 1. What it is for

The work guards against being misled about the design, and against wrong architectural choices (`CLAUDE.md`). Each of these would have been found by a model that runs, before a build:
- a checked method that raises for a union (1118, 1181, 1206) or at a box (1182, 1184);
- a type that is not under its own wrapper (1228).

What a model gives that tests do not: a statement with all its conditions written out, and a counterexample or a proof for each option of an open decision.

## 2. What exists

| Work | What it has | What it leaves out |
|---|---|---|
| [Juliette](https://arxiv.org/abs/2010.07516) (Belyakova and others, 2020) | dispatch, definitions while the program runs, worlds as method tables. Evaluation is deterministic, and replacing calls by direct or inlined ones keeps the result. A model in Redex, compared with Julia on 9 small programs | types: subtyping is a parameter |
| [A Type System for Julia](https://arxiv.org/abs/2310.16866) (Chung, 2023) | Juliette with typed methods beside untyped ones, *protocols* (`@protocol length(a::AbstractArray)::Int`), and a proof of soundness | type variables; behaviour shared by unrelated types. The thesis names both as open, and a trait system as the better fit for the second (§6.1) |
| [MiniJl](https://arxiv.org/abs/1912.08255) (Belyakova, 2019) | subtyping of named types, pairs and unions as sets of tags, decidable, with proofs in Coq | type parameters |
| [Julia's subtyping, undecidable](https://julbinb.github.io/files/papers/pldi2024_dec-julia-sub.pdf) (2024) | a decidable part: signatures may quantify freely, types of values only by `Vector{<:X}`. Nearly all Julia code already keeps to it | memberships |
| [Our proofs](../design/proofs.md) | G1 and G2 on paper | subtyping, the package check, unions |

**What the thesis says for us** (read: the introduction, chapter 4's protocols and its theorem, the outlook):
- Its protocols are our operations with declared results, and its reasons for declaring them are ours: otherwise an error points at the use, and the fault is in the new definition.
- **Its theorem keeps a test that stage `result` builds.** Where methods were added after the check, the value a typed call returns is tested against the declared type when the program runs. Where none were added, there is no test.
- Its theorem leaves out a call that two methods fit equally well. Ours has to say what it does there.
- **Our work starts where it ends:** variables with bounds, and traits.

## 3. The core language

| In | Out, at first |
|---|---|
| structs with type parameters, one declared supertype each | mutation, arrays as such (a struct with fields of type `T` stands for one) |
| traits, memberships with variables and bounds (`@implement X Vec{T} where {T<:Y}`) | traits with parameters, supertraits |
| unions, tuples, `Any` | `Vararg`, `Type{T}`, lower bounds |
| methods with several arguments; signatures with bounded variables | keyword arguments, generated functions |
| operations with a declared result, `Self` in any place | several traits that state one operation |
| boxes of a trait | `Callable`, `All{X, Y}` |
| a test of a value's type (`x isa X`), reading a field, making a struct with a variable as its parameter | exceptions other than the ones below |
| definitions and memberships between top-level calls | definitions inside a running call (Juliette has them; the second version) |

- **A value carries its full type,** parameters included. So a `Vec{Union{Int,Missing}}` that holds an `Int` can be written, and that is where unions enter.
- **Two subtype relations,** `≤₀` and `≤w`, as in [types as sets](2027-01-01-types-as-sets.md) §1. Types of values keep to the decidable part above.
- **A call ends in one of:** a value; no method; two methods fit equally; a result outside the declared one. The four are kept apart in every statement.
- **The check** is the package check in small: a method is read once at a stand-in for each variable, and a call there is answered by a declaration or by a method that covers it.

## 4. The statements

| | Statement | Today |
|---|---|---|
| S1 | A program with no trait means what it means without traits (E1). | held by tests |
| S2 | Code compiled by facts computes what plain code computes, or raises (G1). | on paper |
| S3 | A definition by someone with no stake in a piece of code does not end its compiled code (G2). | on paper |
| S4 | A generic method that passes the check never reaches "no method", whatever is accepted later (E3). | **false** |

S4 is stated once for each option of [the note on unions](2026-12-26-unions.md) §4: A, today's rule; B, checked where mixed; C, one type always; D, the author says. Each time with what is left out of the promise.

## 5. The steps

1. **The first version** (one Opus agent, stage `formal`):
   - the core of §3, as definitions that run;
   - the known cases as examples: 1118, 1181, 1182, 1184 and 1206 pass the check and end in "no method" in the model, as in the build. A case that does not come out so is a fault of the model, and is repaired first;
   - S4 written for A to D;
   - a search through all small programs for a counterexample to each. One that is found is written as a Julia program too and run on the build.
   - **Done when** each option has a counterexample, or the number of programs searched without one, and the cases it refuses that are right.
2. **The comparison:** random small programs in the model and in the build, with the generator of the law checker (`experiments/tools/laws/`, E-1024). Each disagreement is a fault of the build, of the model, or of our understanding.
3. **The proofs,** in this order: S4 for the option the user takes; S1; S2, after Juliette's theorem on optimized tables; S3.

After step 1 the main session reports to the user. Steps 2 and 3 are started then, not before.

**The precedent for the whole:** [Cedar](https://arxiv.org/abs/2407.01688), Amazon's authorization language. An executable model in Lean, the product in Rust, random inputs to both. Proofs found 4 faults, the comparison and property tests 21.

## 6. Tools and places

- **Lean 4** (v4.37.1, pinned), without its library Mathlib. One definition runs and is proved about, and a proof needs no trust in the one who wrote it, an agent included.
- Lean goes to `/.lean/` in the workspace (661 MB packed), outside git. Nothing goes to the home directory.
- The model: `experiments/formal/`, with a README. No change to Julia or the library.

## 7. What it does not give

- **No proof about the C code** of dispatch and subtyping, nor about Julia's inference.
- **Not all of Julia's subtyping:** it is undecidable, so the model keeps to a part.
- Nothing on speed, messages or the porting work.
- A model can be wrong as the design can. It is small so that a person can read all of it: the definitions should stay within some hundred lines.

**What would show the plan wrong:** the known cases need features far outside §3; or the model follows every change of the design at the cost of a stage each time. Then it stays what step 1 made it.
