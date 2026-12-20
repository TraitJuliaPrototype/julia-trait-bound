# The end state: what fully typed packages give

This page shows what the design gives once fully typed packages are built: in a session, in package images and the store across sessions, at a load, and in a build. It states no rule. The rules are in the references, and the numbers are in [the evidence](evidence.md). How far each claim stands is in [the goals](../goals.md#2-where-each-axis-stands), and what is built is in [the state](../state.md).

Each claim carries its status:
- **measured**, with its experiment;
- **built**, in the code but not measured as a whole;
- **expected**, which follows from the rules but is not measured.

## 1. The claim

A program whose own code is fully typed, and which uses only fully typed packages, builds ahead with 0 errors. The caller does not need to know whether an API is concrete or generic. The binary behaves as the session does ([the fully typed packages](../plans/2026-12-09-fully-typed-packages.md), rules 15 and 18; [G-6](../goals.md#1-the-goals)).

## 2. Three layers, one check

```mermaid
flowchart LR
  subgraph L[The layers]
    direction TB
    FT["Fully typed packages<br/>declared signatures, each method checked once"]
    F["Facts<br/>settled calls: only an owner or a pirate redirects them"]
    T["Traits<br/>abstract types that types join later, with a contract"]
    FT --- F --- T
  end
  C(["The package check<br/>once per package, at precompile"])
  S["In a session<br/>prompt code as in Julia; loads end no settled code"]
  I["Package images and the store<br/>code kept with no workload; the verdict kept"]
  B["Binaries<br/>compiled for the members the program has"]
  L --> C
  C --> S
  C --> I
  C --> B
```

- **Traits** ([traits §3](../reference/traits.md#3-traits-are-abstract-types)). A trait is an abstract type that types join later. Joining one behaves like defining a method: it is owned, invalidated and kept in images the same way. Generic code gets a contract it can be checked against.
- **Facts** ([facts §3](../reference/facts.md#3-fact-signatures)). A call that only the owner of a type in its signature, or a pirate, can redirect is settled. Code built from settled calls is compiled once, and no unrelated load can invalidate it.
- **Fully typed packages** ([traits §14](../reference/traits.md#14-concreteness-and-fully-typed-mode)). Every public function has a declared signature, and every method is checked once, when the package precompiles. The check reads each bounded type variable as an opaque stand-in under its bound ([traits §14.1](../reference/traits.md#141-the-opaque-stand-in)). A package that passes passes for every caller, so packages that pass compose.
- **The setting a user sees:** Base and the standard libraries compiled by facts in the system image, and the store across sessions on. This is the architecture moves' move 4, which touches Base's guarantees for plain code and is measured before it is built ([the plan](../plans/2026-12-13-architecture-moves.md)).

## 3. Where the check is paid

- **At a package's precompile,** once per package, at the module's end ([traits §14.3](../reference/traits.md#143-the-package-check)).
- **Its verdict is used three ways:**
  - **dependents:** a dependent's check stops at the package's declarations and at its passed check;
  - **the build:** a closed build reads the verdict instead of checking again;
  - **edits:** a method defined after the module's end is checked where it is defined.
- **Its cost is precompile time.** That sets G-6 against G-4: the fully typed packages' §4, "What it costs".

## 4. Interactive use in a session

- **Code at the prompt is as in Julia** (built). Untyped code works, and calls fully typed packages as it calls any package. The guarantee holds where a module opts in. `fully_typed(f, argtypes)` at the prompt tells whether a program's `main` would build ([traits §14](../reference/traits.md#14-concreteness-and-fully-typed-mode)).
- **An error comes at its own line** (measured, E-362, E-518). A mistake against a contract is reported where it is made, when the method is defined, naming the trait, the operation and its declared signature. Plain Julia reports it at a later call, or not at all.
- **A load ends no settled code.**
  - Measured (E-564): unrelated loads end 10 of upstream CSV's and DataFrames' 3,476 own image instances compiled by facts, against 426 of 4,694 in plain Julia.
  - Expected: for a fully typed package, about none. A fully typed package runs without pirates, so only an owner adding a method can redirect a settled call (the fully typed packages' §4).
- **An edit costs a check** (measured, [GT-12](../open-issues.md#gt-12-the-definition-time-check-runs-at-each-edit)). An edit of a fully typed module's method is checked, and so is the code that reaches it. An edit at a trait takes 0.24 s, against 0.07 s for a plain method (E-512).

## 5. Caching code

- **Package images with no workload.**
  - Measured (E-375): a member's package compiles the trait's methods at its own type, so two independent packages first used together find the combination in an image, with no workload naming it.
  - Expected: every method is inferred at its declared signature while the package precompiles, so its image holds all of its code ([traits §16](../reference/traits.md#16-compiling-ahead-closed-programs)).
- **Generic code is compiled at the caller's types** (expected). Code over a type variable is compiled in the caller's image or the store, as Rust compiles a generic function in the crate that uses it.
- **The store across sessions** keeps code whose calls are all settled. For a fully typed package, that is nearly all of its code.
  - Measured (E-555), a REPL session over upstream CSV and DataFrames under the setting `all`: 2.74–2.93 s with the store, against 7.26–7.50 s without it.
  - The baselines: 12.09–12.14 s in plain Julia, 0.70–0.73 s in pandas.
- **The check's verdict is kept in the package's image** (expected), so a dependent's check reads it after a load and never checks the package again.

## 6. Loads

- **Less to verify** (expected). Fully typed code stays valid whatever else loads, and it rests on its callees' declarations rather than on their inferred results. A load restores and verifies fewer dependencies between compiled code.
- **An image across a dependency's update** (expected, not in the rules).
  - An image is keyed by the builds of every image below it ([facts F-27](../reference/facts.md#16-deviations)), so an update compiles its dependents again.
  - A fully typed caller rests on its callee's declarations. Its image could stay valid across an update that keeps them, as Swift's module interfaces keep a library's clients binary-compatible.
  - That needs a change to how an image is keyed. It also trades run-time speed (calls typed by their declarations, not by their callees' results) for fewer compiles. It waits for a measurement on a fully typed port's session (the fully typed packages' §4).
- **A cache keyed by content,** shared across environments, is not in the design. The record of each inferred call serves part of one, and leaves compiler C-52's gaps.

## 7. Compiling ahead

- **Binaries** (measured, E-565). The four demonstrators' programs build with 0 errors and print their sessions' output, 2.9 to 5.5 MB. Their plain twins do not build.
- **The verdict feeds the build** (expected). A closed build infers once, counts the members the program has, and compiles generic code for each, as Rust and Mojo do ([compiler §7.6](../reference/compiler.md#76-a-closed-build); the architecture moves' move 5).
- **Inference that scales as Rust's** (expected; the fully typed packages' §3).
  - A call is typed by its callee's declaration, without inferring the callee.
  - A specialization puts the concrete types into the checked body, instead of inferring it again.
  - The check's cost then grows with the code, not with the combinations of types.

## 8. What it costs

- **Precompile time:** the package check (§3).
- **A dispatch in erased code** (measured, E-513). A value kept in a box pays a dispatch per operation. Where types are known, a call costs what plain Julia's costs, and `compiled_for(x)` gives full speed on request.
- **Porting:**
  - declared signatures for every export;
  - Base's fully typed surface, `TraitBase`, has to cover what a package uses. Where it does not, the port writes a small surface package of its own until a tier covers it (the fully typed packages' rule 26);
  - a refusal of code that would build is porting cost, counted, each explained by its bound.
- **A check at each edit** in a fully typed module (§4).
