# Fully typed packages: the rules that make compiling ahead compose

**Status:** adopted (2026-12-09), being implemented (W-192). Its implementation plan, also a proposal: [2026-12-09-fully-typed-packages-implementation.md](2026-12-09-fully-typed-packages-implementation.md). Proposed by the user, drawn up with the main session after [the review of G-6's composing claim](../reviews/2026-12-09-aot-composing-goal.md). Adopted for implementation (the user, 2026-12-09: "I want you to start implementing the plan we have for the fully typed design."); a rule may change where the work shows it must, reviewed by an Opus agent and recorded as mine. The goal it serves: [G-6](../goals.md#1-the-goals); the issue: [open issue 273](../open-issues.md#4-design).

## 1. What it is for

- **The claim:** a program whose own code is fully typed, and which uses only fully typed packages, builds ahead with 0 errors. A public function of a fully typed package compiles as `main`, the case where the program adds nothing. The caller need not know whether an API is concrete or generic.
- **Why the check as it is does not give it:** it checks the instances a session compiled, not a package's functions. Composing packages makes instances no package checked ([open issue 273](../open-issues.md#4-design): five patterns; the review: seven more).
- **The idea:** a package's every entry is checked once, at its declaration, and every value that crosses its boundary is typed by a declaration. What varies by the caller's types goes through a declaration too. Julia's way of adding behaviour by defining methods stays: where it is declared, it is checked.

## 2. The rules

Items marked *(exists)* are in the design now; the rest are proposed.

### A. The modes

1. **`@enforce_fully_typed` is strict:** each rule below is enforced; a violation is refused, at the method's definition, the package's load or the build.
2. **`@warn_not_fully_typed` reports:** the same checks, reported, not refused.
3. **Report only where the one who receives it can act.** An ambiguity between two packages, reported when both are loaded, which the user resolves by defining the method.
4. **The check at a signature stays** *(exists)*: `fully_typed(f, argtypes)`, for a program's `main` and an exported entry ([traits §14](../reference/traits.md#14-concreteness-and-fully-typed-mode)). It is how rule 9 is checked, and the program's half of rule 18.

### B. A fully typed module's public surface

5. **Every exported or `public` function has declared signatures,** `f(a::T₁, …)::T₂`, one per form of call (`getindex(df, col)` and `getindex(df, row, col)` are two). Keyword arguments and varargs are declared too.
6. **A declared type is built from concrete types, traits and `where` variables,** each parameter bound at every depth: `Vector{Any}` and `Vector{Real}` are not concrete in this sense.
7. **Each `where` variable is bounded or parametric:**
   - bounded by a trait, whose own parameters are bounded in turn (`Column{T} where T <: CellType`);
   - or parametric: the method, checked with the variable as an opaque type that has no methods, calls nothing that needs a method at it. Builtins resolve at every type and pass: storing, loading, tuples, `===`, `typeof`. The check follows callees: a `Dict{K, V}` with `K` open calls `hash` at `K` and fails.
   - **A type test narrows the stand-in, branch by branch.** In the branch where `x isa S` holds, `x` is a fresh opaque type under `S` (under the intersection for nested tests); in the other branch the stand-in stays as it was. So the branch is checked against `S`'s contract: `x isa Number ? g(x + 1) : x` fails where `Number` has no contract with `+`, and passes at a trait that has one. `typeof(x) === Int` narrows to `Int`. A test by methods (`hasmethod`, `applicable`) narrows to no type and is a fault; a generated function at an open value is refused. The stand-in is mutable: a singleton would fold `===` to `true`.
   - So `map(f::Callable{Tuple{T}, S}, v::Vector{T})::Vector{S} where {T, S}` is fully typed: it calls `f`, whose signature is declared, and stores what `f` returns. It is Rust's `fn map<T, S>(f: impl Fn(T) -> S, v: Vec<T>) -> Vec<S>`: a variable needs a bound only where the code uses its values.
8. **The fields of exported types follow rule 6.** So a value that crosses a package's boundary is concrete or declared.

### C. Methods

9. **Every method of the module is checked at its signature when it is defined,** not only at the instances compiled: also its methods of other packages' functions for its own types (`Base.show(::IO, ::MyType)`), and paths that only throw.
10. **A method another package adds to a declared function lies within one of its declared signatures,** and is checked at its definition against the declared result. A method outside every declared signature is refused.
    - Where the declared argument type is a trait, a type gets its behaviour into the function by joining the trait.
    - Where it is concrete, only the function's owner adds methods.
11. **A non-public function of a trait module is owner-only** *(exists: the default, [facts §3](../reference/facts.md#3-fact-signatures))*.
12. **A fully typed module runs under `no_pirates`:** a pirate is refused, not followed.

### D. Code at a set, and generic code

13. **In code at a set, a call that takes the set's value goes to an operation of the set, a declared function (rule 5), or an owner-only function.** A call of another package's undeclared function (Base's `show`, `length`) goes through an operation, as BaseTraits does for `iterate` and `length`. Otherwise the member's owner, a stakeholder of every signature that names the member (Lemma O), changes what the code at the member runs.
14. **The same for a value whose type contains a parametric variable** (`similar(v)` with `v::Vector{T}`): the call goes to a function whose result is declared in terms of the variable. For Base's container functions it waits on rule 23; until then rule 19 catches it.

### E. The check itself

15. **A "no method" is a failure:** every call that has no method at the types it knows, in code reached from a checked entry, not only one at an opaque stand-in or a counted member; not a warning about a call that can only throw. A path that raises an error on purpose stays fine. Under `@enforce_fully_typed` it is refused, under `@warn_not_fully_typed` reported. So `sum` over a type with `+` and no `zero` is refused, as in Rust, though it runs on every vector that is not empty: the remedy is the contract (a numeric trait that asks for `zero`).
16. **A trait with no member yet does not pass code vacuously:** in a method at the set, an operation's call is typed by its declared result, so the code after it is checked.
17. **An ambiguity between two packages' memberships or methods is reported when they are loaded together** (rule 3).

### F. Composing, and the path to it

18. **The claim** (§1): a program whose own code is fully typed (rule 4 at `main`) and which uses only fully typed packages builds ahead with 0 errors, and no counted member meets a "no method".
19. **A check where behaviour is added, the second net:** a package's precompile checks, at its own types, the code of the packages it adds methods to. It widens what a membership's package compiles now *(exists for memberships, [traits §16](../reference/traits.md#16-compiling-ahead-closed-programs))*. It catches rule 14's residual and reports it to the type's owner.
20. **The porting path:** a fully typed `TraitPkg`, and a slim `OldPkg` that keeps the plain API, forwards into `TraitPkg` and boxes values where they enter. `OldPkg` is outside the guarantee; a program that builds ahead uses `TraitPkg`. A caller sees which one it uses: the package is named where it is loaded.

### G. Beyond the packages: parts of the goal

21. **The part of Base that fully typed code reaches is fully typed, by declarations on Base's own functions, not by a wrapper.** A package can keep its plain API in a slim `OldPkg` (rule 20), because its functions are its own. Base's functions (`show`, `iterate`, `getindex`, `length`, `==`) are the extension points of every package: a `TraitBase` with functions of its own would split the ecosystem, a type needing its methods in both. So Base is made fully typed in place, in three parts (rules 22, 23, and the fixes here):
    - **Fixes where Base's own code is untyped,** each found by a build's verifier: `println` to `stdout` ([open issue 272](../open-issues.md#4-design), built), Base's terminfo lookup (built), `@sync`'s `Channel{Any}` (open issue 271), `repr` in error messages, an exception caught and printed.
    - **Base's internals are owner-only** *(exists, [facts §3](../reference/facts.md#3-fact-signatures))*: Base can rewrite them fully typed behind its public functions, and no package notices.
    - A tool that counts the calls left to dispatch in Base that fully typed code reaches sizes the work (E-368 counted 71 % of Base's exported signatures at broad types fully typed, in a session, on an earlier head).
22. **Base's public functions get declared signatures** (rule 5): the main tool, where anyone adds methods for their own types, the result follows from the arguments, and every value has a method (a fallback covers every type). Among them: `show(io::IO, x)::Nothing`, `print`, `showerror(io::IO, e::Exception)::Nothing`, `string(x)::String`, `repr(x)::String`, `hash(x, h::UInt)::UInt`, `==(a, b)::Bool`, `isequal`, `convert(::Type{T}, x)::T where T`, `length(x)::Int`, `ndims(x)::Int`, `displaysize(io::IO)::Tuple{Int, Int}`; the generic container functions (`similar`, `map`, `push!`) in terms of their variables (rules 7, 14).
    - **A method is checked against the declaration where it is defined** (rule 10). A method of a plain package that breaks it is reported to that package's author (rule 3); in a fully typed module it is refused.
    - **A fully typed caller checks the declared result where not every method is checked:** one type assertion at the call, which raises where a plain package's method breaks the declaration. The answer is Julia's or an error, as for `Callable`'s declared result ([compiler §7.4](../reference/compiler.md#74-callables-call)). In a program whose packages are all fully typed, every method was checked at its definition, and the assertion folds away.
    - So code at a set may call them (rule 13), and `show(stdout, x)`, `showerror(io, e)` in a `catch` and `println(x)` are fully typed with no trait.
    - **A function may have several declared signatures, chosen by the argument's trait, and where they overlap the narrower one's result lies within the wider one's,** checked where they are declared. So the common case keeps a plain result and the general case stays possible, in one function:
      - **`==`: two declared signatures, the short name the `Bool` one.** `==(a::A, b::B)::Bool where {A <: Equatable, B <: Equatable}`, which most code branches on, and `==(a, b)::BoolLike` for the rest (`Missing`'s three values, Symbolics' expressions, elementwise results). `BoolLike`'s operations are the lifted `&`, `|`, `!` and `ifelse`. *Why:* a `Bool` matters for meaning, not for speed: `if`, `&&` and `||` take a `Bool` only, as in Julia, and nothing that compiles per member gives a `BoolLike` back as a `Bool`. Generic code that branches needs the `Bool` case, so it is the default; code that wants the lifted result asks for it.
      - **`length`: one trait, its length type a parameter the member fixes, the short name the general one.** `@trait HasTLength{L}` with `L = lengthtype(Self)` and `length(x)::L`, as `KVec{T}` fixes `T = eltype(Self)` ([traits §14](../reference/traits.md#14-concreteness-and-fully-typed-mode)); `const HasLength = HasTLength{L} where {L <: IntegerLike}`. A library written once for `HasLength` is checked at its definition with `L` an opaque stand-in under `IntegerLike`, so it serves every member, a `BigInt` range included; compiled per member, `L` is concrete (`Int` for an `Array`), so it is type-stable and as fast as plain Julia. Only at a box is `L` known as `IntegerLike` alone, the usual cost of erasure. Code that wants an `Int` bounds by `HasTLength{Int}`. It is Rust's associated type (`type Len; fn len(&self) -> Self::Len`), with the bound on it written where it is needed. *Why:* an `Int` matters for speed only, and compiling per member gives the speed back, so the general bound costs a library nothing at run time; a caller who knows `L` gets `L` exactly, where two declared signatures give it only "some `IntegerLike`". What remains is the author's: code bounded by `HasLength` stays within `IntegerLike`'s contract, which promises same-type arithmetic and conversion (`n + one(L)`); mixed arithmetic through promotion stays possible, its result known as `IntegerLike` only. The same shape serves `size`, `axes` and `eachindex`.
      - C++20 bounds such results by concepts for every caller (integer-like sizes, boolean-testable comparisons), and paid for it: casts throughout generic code, and integer-like types whose interactions took years of repair (P1964R0, P2393R1, LWG3610, LWG4417). Rust, Swift and Mojo fix the type and put the other behaviour under other names; Haskell has `length` and `genericLength`. Here one function serves both: for `==` by two declared signatures, for `length` by a parameter the member fixes, and only erased code, or code that asks for the lifted result, pays.
23. **Traits only where several functions must agree,** with contracts that promise results to use:
    - **existence:** code that calls `length`, `getindex` and `eltype` on one value needs the value to have all of them; a membership says so, a declared function does not;
    - **types that relate calls:** the iteration protocol (the state `iterate(x)` returns is the one `iterate(x, s)` takes; the element type agrees with `eltype`; today `Iterable`'s state is `Any`), indexing with `eltype`, arithmetic closed over a numeric type, `IO`'s operations that relate (today each returns `Any`, [compiler §7.5](../reference/compiler.md#75-io)). A trait's parameters carry these types.
24. **Past the split's bounds** (1024 members per argument, 64 for the product, [compiler §7.6](../reference/compiler.md#76-a-closed-build)), **a build takes a table of the members by use,** as Rust's `dyn` does, instead of refusing.
25. **The differences between a session's rules and a build's** (joins, `@nospecializeinfer`, the invoked code's policy) are the compiler's work, not the packages'.

## 3. What fully typed code allows for inference (expected, not built)

- **Rust checks each function once, within its body.** Every signature is declared, so a call is typed by the callee's signature without inferring the callee; a generic function is checked once against its bounds. Rust's build time goes mostly to monomorphization and LLVM.
- **Swift's type checker is the cautionary case** (the user, 2026-12-09: "swifts inference times not rusts"): it solves constraints over the whole expression, in both directions, with operators heavily overloaded and literals of many types, so `a + b * 2.0 + c` searches combinations of overloads, exponentially at worst ("expression too complex to type-check in reasonable time"). Mojo infers locally and forwards, without that search. (A recollection of Mojo's lesson, not checked against a primary source.)
- **Julia's inference reaches across functions.** To type a call it infers the callee at the argument types, recursively, to a fixed point over cycles, again for every specialization, from the untyped code; and it propagates constants, computes effects and decides inlining. It does no search over overloads (a forward analysis, a literal of one type), so Swift's exponential case does not arise. Its cost has the same shape, though: combinations. A union-typed argument splits, several multiply (a closed build allows 64 combinations per call and 1024 members per argument); a closed build's rounds infer again what saw fewer members; each specialization is inferred anew. The city report's build ran past an hour (E-567): `_narrowcolumninto!` 14,295 instances, `_combine_tables_with_first!` 10,760.
- **Fully typed code makes Rust's way possible.** Rules 5, 9 and 22 give every public function a declared signature and check each body once, at its stand-ins.
  - **Modular checking:** a call of a declared function is typed by its declaration; inference need not enter the callee.
  - **Instantiation, not inference again:** a specialization at concrete types can be made by putting the types into the checked, typed body, as Rust monomorphizes its typed intermediate code, with local refinements only (constants, inlining). It is valid because of rule 13: code at a set calls operations, declared and owner-only functions only, so at a concrete type no call can land on a method the checked body did not foresee. Plain Julia must infer again because there it can.
  - It also replaces the closed build's rounds for fully typed code: the members a body can reach are fixed by its checked calls, not found by inferring again.
- **The split bounds are a guard, as Swift's "too complex" is,** not a design: a call typed by its declaration does not choose among combinations; only code generation multiplies per member, as Rust's and Mojo's do.
- **The order** (the user, 2026-12-09: "Any work we do on the performance of inference and compilation comes after we have that."): the rules first; inference by declarations and instantiation after them, as performance work led by profiles.

## 4. What it would mean for loading and caching (expected, not measured)

- **Unrelated loads end none of it** ([G-1](../goals.md#1-the-goals)). A call in fully typed code is settled: only an owner of a type in its signature, or a pirate, can change where it goes ([facts §3](../reference/facts.md#3-fact-signatures), Lemma O). A fully typed package runs under `no_pirates` (rule 12), so only an owner can. Its code at its own types stays valid whatever else loads. Today the nine unrelated loads end none of the code compiled by facts whose calls are all at fact signatures; the 10 of upstream's 3,476 instances by facts that they end (E-564) are among the 744 that are not: each holds a call at a signature that is no fact, or rests on a callee that does, such as Base's code, compiled plainly in the product setting. A fully typed package would have all its code in that state.
- **What its image holds** ([G-3](../goals.md#1-the-goals)). Rule 9 infers every method at its declared signature while the package is precompiled, so that code can be in its own image, and a session compiles less at first use.
  - Code at a set is compiled once, at the box, in its own package; a member's package compiles the trait's methods at its type ([traits §16](../reference/traits.md#16-compiling-ahead-closed-programs)).
  - Code over a parametric variable is compiled at the caller's types, in the caller's image or the store, as Rust compiles a generic function in the crate that uses it.
  - The store across sessions keeps the code whose calls are all settled: for fully typed packages, nearly all of it.
- **Keeping images valid across updates.** A caller's code would rest on a callee's declaration (rules 5, 10), not on the callee's inferred result. An update of a dependency that keeps its declarations need not end the caller's image. Today an image is keyed by the builds of every image in its closure ([facts F-27](../reference/facts.md#16-deviations)), so an update compiles the caller's image again. With declarations as what the caller rests on, an image could stay valid across such updates, as Swift's module interfaces keep a library's clients binary-compatible. It needs a change of how an image is keyed, which none of the 25 rules makes. A load would also have fewer edges to restore and check.
- **What it costs:** precompile does more: rules 9, 15 and 19 check every method at its signature, rule 7 at opaque types, and an image may grow with the code compiled at declared signatures. Where it is large, it is a tension between G-6 and G-4, to record in [open issues §2](../open-issues.md#2-tensions-between-the-goals).

## 5. What it costs a port, and what is open

- **A port's surface:** in the forks' DataFrames 525 of 805 surface methods have an untyped or abstract-typed argument; in the ODE port 120 of 155 (the review's static count, a heuristic lower bound). Rule 20 lets a port keep that API in `OldPkg`.
- **Precompile time:** rules 9, 15 and 19 check every method at its signature, and rule 7 checks at opaque types. Not measured.
- **Open:** rule 14's residual until Base declares its container functions (rule 22); a type in two packages' traits (rule 17 reports, the user resolves); the residual of rule 19, two packages that know nothing of each other, which only the program's check sees.

## 6. The evidence to collect when it is taken up

- A gate: for each fully typed package, a program that calls its whole API, at its declared signatures and at member types defined only in the program, builds with 0 errors and meets no "no method".
- An audit tool in `experiments/` with a README: per package, the public methods without declared signatures, the variables neither bounded nor parametric, the results crossing a boundary that are neither concrete nor declared, the methods its own tests never compile.
- The review's smallest experiment ([its §5](../reviews/2026-12-09-aot-composing-goal.md#5-the-smallest-experiment)).
- One fully typed package against its plain twin (§4): the instances the nine unrelated loads end, what its image holds against what a session compiles at first use, its load time, its precompile time; and whether its dependents' images stay valid across an update that keeps its declarations.
