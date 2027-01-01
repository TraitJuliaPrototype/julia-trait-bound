# One live program: a direction for the long term

**Status:** a note for discussion. Nothing in it is a rule or a decision, and nothing in it comes before [the one session](2026-12-24-one-session.md) and the fully typed packages. One test is queued from it, for information only (§6). The user, 2027-01-01: "Write the future long term design discussion from above into a new document."

**In short:**
- Rust checks a finished program. Zig runs code before the program is finished. In Julia, checking, compiling and running can all happen in one program that is still changing. That is the direction: make this sound, and keep it.
- **Effects:** Julia infers them already. What is missing is an optional declaration that is checked, and effects that matter to people (files, the clock, random numbers).
- **Generated code:** the strongest use of Julia's mixed compile time and run time. Fully typed code refuses most of it today. The proposal: *free inside, declared outside.*
- **Hooks into the compiler** may compose badly. That is accepted.

## 1. What is different here

The user: "I think what we would want is something different: Use Julia as a starting point for a better language that embraces garbage collection and interactivity/live session code changes." And: "There is more here than the program that keeps changing: Zig has comptime for running code at compile time. Julia goes much further. Compile time and execution time are deeply intermingled. That enables a lot of things (like hooking into the compiler). The powerful symbolic and AD libraries are also a testament to that."

| | When code is checked | When code runs to make code | After the program has started |
|---|---|---|---|
| Rust | once, before the program is built; generic code against its bounds | macros, before types are known | nothing |
| Zig | generic code where it is used at a type | `comptime`, on values [known while compiling](https://ziglang.org/documentation/master) | nothing |
| plain Julia | when it runs | macros; generated functions, at known types; `eval` | all of it: new methods, types and compiled code |
| this design | once against a trait, and again when something the answer rests on changes | as Julia, with the limit of §4 | all of it |

- **Compiling is something a running program does.** A value known only at run time can become a type, and then compiled code. The demonstration does this: the schema of a CSV file becomes types, and then a binary.
- **Static checks usually assume a finished program.** A session never finishes. Here an answer carries the world it holds in and what it rests on, and is asked again when that changes. A program that keeps changing is one result of the mixture, not the whole of it.
- **Our own library is an example.** The bounds check is a second interpreter for Julia's compiler in an ordinary package (`TraitWorld/src/bounds.jl`, `BoundsInterp`).

**The claim to make, if the prototype carries it:** checks like Rust's, on a program that is running and changing.

**A direction for Julia, not a new language.** The packages are the main reason to start from Julia, and a new language would leave them behind ([the goals](../goals.md), G-7).

## 2. Who else is there

| Language | It has | It lacks, for this direction |
|---|---|---|
| [Elixir 1.20](https://elixir-lang.org/blog/2026/06/03/elixir-v1-20-0-released) | a live system, garbage collection, gradual types inferred without annotations | type signatures, still research there; not made for numerical code † |
| OxCaml ([memory](https://blog.janestreet.com/oxidizing-ocaml-locality/), [parallelism](https://blog.janestreet.com/oxidizing-ocaml-parallelism/)) | garbage collection with control of memory and of data races, in production use | a live session is not its subject † |
| Scala 3, [capture checking](https://scala-lang.org/api/3.x/docs/experimental/capture-checking/overview.html) | tracked capabilities, experimental | the same † |
| Dart | garbage collection, static types, [hot reload](https://dart.googlesource.com/sdk/+/stable/runtime/docs/hot-reload.md) under its JIT, native releases | no reload in a release; no session to compute in † |
| [March](https://march-lang.org/) | static types, native code, a prompt, hot deploy | reference counting, no tracing collector |
| Common Lisp with Coalton; Unison † | redefinition in a live image, with types on top; effects, and code named by its hash | |

- † from memory, not checked against a source.
- **Each part has active work. The combination** of garbage collection, static guarantees, a session with redefinition, and native speed **was not found in one language.** This rests on a few searches, so it is weak evidence that nobody is there.
- **Most new work is on "a better Rust"** (the user's reading; [the note on Blood](../record/other-languages-research-2027-01-01-blood.md) is one case).

## 3. Effects: inferred, and declared where wanted

The user: "So looking at Blood it seems one big idea is effects in the signature. Julia infers where Rust declares, so inferring effects with an optional effect declaration could be a future goal?"

**What Julia has.** The compiler infers effects for each compiled method: consistent, free of side effects, cannot throw, terminates, and others (`Compiler/src/effects.jl`). They serve the optimizer.

**What is missing:**
- *A declaration that is checked.* `Base.@assume_effects` is a promise nobody checks; a wrong one is undefined behaviour, by its own documentation.
- *Effects that matter to people:* reads files, asks the clock, draws random numbers, changes global state. Blood writes these as `needs`, and a test replaces them with `provide`.

**The proposal: inferred inside a package, declared at its boundary,** as results are.
- The natural place is an operation of a trait. A call left to run time has unknown effects today ([facts §9](../reference/facts.md#9-operations-on-a-value-typed-by-its-trait)). A declared effect would bound it, as a declared result bounds its type.
- A member's method is checked against the declaration, as its result is.

**What shapes it:**
1. *Fully typed code comes first.* One call with unknown effects makes every effect above it unknown.
2. *Declare only what is stable.* "Touches files" is a union over the calls made. "Cannot throw" depends on how much the optimizer can prove, so a new compiler version could refuse a right package. Effects of the second kind stay inferred.
3. *Functions as arguments.* `map(f, x)` has the effects of `f`. Koka writes this with [an effect variable](https://arxiv.org/pdf/1406.2061), and its author warns that inferring such types together with subtyping can become undecidable. Julia has an easier case: a function has a type of its own, so at known types the effects of `f` are known. What remains is a function known only by its trait: `Callable{A, S}` would have to state effects beside its arguments and its result.
4. *A declaration binds every later member.* An operation declared to touch no files refuses a member that writes a log.

**What it could give:**
- a build that says what a binary may touch;
- a test with another clock or file system, by Julia's scoped values †;
- in a session, callers that stay valid when a method is defined again with the same result type and the same effects. Julia and our facts rule end them today. Not measured; step 6 of the demonstration compiles 4 instances, so little is to be had there.

## 4. Generated code: free inside, declared outside

**The strain.** To check generic code once, its body must exist before the type is known. A generated function has no body until then.
- Zig gives up the early check: [errors can appear where the code is used at a type](https://tamnd.github.io/brain/write/book/zig/04/11.md).
- Fully typed code gives up the generated code: a generated function is refused at an open type, and allowed at concrete ones ([the fully typed packages](2026-12-09-fully-typed-packages.md), rule 7).
- So a package whose interface rests on generated functions at open types cannot be fully typed today.

**What symbolic and AD packages have met so far:**
- Symbolics' `==` returns an expression. That is why `==` has two declared signatures ([the alternatives](../design/alternatives.md)).
- ForwardDiff works in the ODE port, because a dual number is only a number type.
- [Enzyme](https://enzyme.mit.edu/julia/stable/) works on LLVM's code and Mooncake on [Julia's own](https://discourse.julialang.org/t/sirgrad-jl-source-to-source-ad-on-structured-julia-ir-loops-mutation-threads-gpu-kernels-juliac/144212.md). No run of either on trait code is on record.

**The proposal.** A generated function may do anything inside, and declares its signature:
- a caller is checked once, against the declaration;
- each generated body is checked against the declaration when it is made, as a type is when it joins a trait;
- a closed build checks every body it contains.

**What it keeps and what it gives up:**
- A caller that passes its check stays right whatever the generator makes. An error names the generator, not its caller.
- A faulty generator still fails late, at the first type it is wrong for. In the terms of [types as sets](2027-01-01-types-as-sets.md) §4, statement E3 holds for the caller and not for the generator.
- [MetaOCaml](https://arxiv.org/pdf/2309.08207) goes further: a generator that passes the checker makes only well-typed code. Its code templates are typed, and Julia's are expressions. Typed templates could be offered beside expressions, not in their place.

**Open:**
- Is a generator that reads more than the types of its arguments refused? Julia's manual forbids it to "*mutate* or *observe* any non-constant global state" (Metaprogramming, "Generated functions"), and nobody checks it. A checked effect (§3) could hold it to that.
- Can one declaration also cover `eval` of a function at run time, as symbolic packages use it?

## 5. Hooks into the compiler

**What is known.** A package can bring its own interpreter for Julia's compiler, and such packages disturb each other.
- Our compiler mode began as one. Any other package that defined an interpreter, REPL among them, ended the compiled code of ours, and a first call took 5.9 s where it had taken 0.13 s ([the alternatives](../design/alternatives.md), "The facts policy as package code"). Nothing gave a wrong answer. The mode is part of Julia's compiler now.
- The hooks follow the compiler's internals: [three changes in Julia's development version broke Mooncake's interpreter](https://github.com/chalk-lab/Mooncake.jl/pull/1272).

**The position** (the user, 2027-01-01): "If the compiler hooks compose badly that's fine." So:
- a stable interface for hooks is no goal of this design;
- a tool that reads or rewrites code is not required to keep the guarantees of trait code, and the guarantees are stated for Julia's own compiler only ([compiler §1](../reference/compiler.md): any other interpreter infers by its own rules).

## 6. The test (W-199, E-1026): for information only

The user: "Queue the test, but only as informative. If the compiler hooks compose badly that's fine." **It is no gate.** No stage follows from it, and no result of it changes a rule by itself. A fault it meets is a line in the findings, as any other.

**The question:** what happens when tools that read or rewrite code meet trait code, and a generated function meets a declaration?

**Baseline:** the same simulation as plain code on v1.13.2, its gradient by each tool, checked by finite differences. A tool that fails there is recorded and left out.

| | What is run | What is written down |
|---|---|---|
| 1 | Enzyme and Mooncake on the demonstration's simulation: trait code at known types, at a boxed member, through a `Callable` | right, wrong, refused, or an error, with its message; beside the plain twin |
| 2 | Symbolics: a right-hand side written as trait code, traced with symbolic numbers | the same |
| 3 | each tool loaded after the library | the library's compiled code that the load ends, and the first call after it |
| 4 | one generated function with a declared signature, called from trait code and from fully typed code | what each check says today; nothing is built for it |

- **When:** after stage `result` is merged, since its test at the call is part of what the tools would read, and when an agent is free that no planned work needs.
- **Size:** existing tools and scripts, one Sonnet agent. Depots in `/p/tmp`.

**What it gave** (2027-01-01, `experiments/implementation/hooks/README.md`; findings 1274 to 1279):
- **Every number that came out on trait code was right.** ForwardDiff, Enzyme, Mooncake and Symbolics work at known types, in a vector of a trait and through `compiled_for`, where the contract is declared in the number type.
- **At a box two tools stop with an error:** Mooncake at any box whose call goes through a split table, Enzyme at a boxed `Callable`. Each lacks one rule for a runtime function of ours.
- **Their load does not end the program's own compiled code.** It ends 11 to 48 methods of the library's checker.
- **A generated function's body is not held to its declaration** (1276). That is the piece of §4 that is missing.

## 7. What is weak today

- **The build's time:** the demonstration's binary takes 47 s, with 0 errors (E-1021, `experiments/implementation/ux2/README.md`). The cause is not known (finding 1233).
- **Control of memory:** Julia has little. OxCaml shows that a language with a garbage collector can add it later, and without giving up the collector.
- **A checked generic method can still lack a method** (statement E3 of [types as sets](2027-01-01-types-as-sets.md) §4). Unions are the main cause, and the decision on them waits for the user. Checks like Rust's need this statement, so the direction rests on it more than on anything else in this note.

## 8. The order, if it is taken up

1. The one session and the fully typed packages, as planned.
2. The decision on unions, which waits for the user.
3. Generated functions with a declared signature: the smallest step here, since the declaration, its check and the test at the call exist or are being built.
4. Effects, first as a report of what is inferred at a package's boundary, then as a declaration.
