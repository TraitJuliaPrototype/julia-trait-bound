# The typed surface of Base and the standard libraries

**Status:** draft, 2026-12-24; the main session's. The user, 2026-12-12: "If we have a trait surface for Base (and StdLib) we can define trait modules that only import TraitBase so you are guaranteed to go through the fully typed surface, and then grow it bit by bit."; 2026-12-24: "Be guided by Rust, Swift, Mojo (also in the design of the fully typed trait surface of Base and Standard Lib)." It takes order 3 of [the plan of one session](2026-12-24-one-session.md). What the surface is: [traits §10.5](../reference/traits.md#105-the-fully-typed-surface-traitbase); what it holds: [§10.6](../reference/traits.md#106-the-surfaces-traits). The evidence: `experiments/implementation/surf/README.md` (E-976).

## 1. What a declaration of Base is for

A call at concrete types needs none: inference settles it. A declaration earns its place in three cases, and only there:
1. **The argument is open:** a value known by a trait, a variable of a package's method. Then Base's method is not known, and the declared result is all there is.
2. **Base's answer is wide or unstable at types that are known.** Then the caller's code is not fully typed through no fault of its own.
3. **It is the edge of what is checked:** the check stops at a declaration, so it does not read Base's code again for every package.

So the surface is not a list of names to work through. The counts say where packages meet its edge; the entries that fail say what to declare.

## 2. A function handed over is no recursion (stage `rec`, first)

**The fault** (findings 739, 733, 759): `map` in a function handed to `map` loses its element type, and whether it does depends on what was inferred before.

**The rule.** Code that is fully typed, or compiled for a closed build, gets the same types whatever was inferred before it. For that:
- a call of the same method is a recursion only where the functions in its arguments are of the same definitions, in the same places. `map` over `f` that calls `map` over `g` is none;
- where a call is still limited, its widened result does not depend on the cache.

**Why it ends:** a program has finitely many function definitions. A chain of calls without end meets a definition a second time at the same place, and is limited there as before.

- **Where:** in the compiler, under the facts policy and in closed builds. Plain code's inference stays as it is (facts §2). Whether Julia should have the rule for all code, through its hook `recursion_relation`, is a proposal for upstream.
- **What could show it wrong:** inference that takes much longer, or does not end, on code with many closures. So the gate holds growing chains (`f(g) = f(x -> g(x))`), two alternating ones, and the time of inference over the ports.
- **The others:** Rust's and Swift's checkers read a function's declared signature and never its body, so the question does not arise. Where Rust's compiler works on something that may not end, it has a fixed depth, 128 by default ([`recursion_limit`](https://doc.rust-lang.org/reference/attributes/limits.html), which names macro expansion and auto-dereference), and an error, not a wider type.

## 3. The surface's families, by what they need

| Family | What it needs | The others |
|---|---|---|
| Functions that take a function (61 uses) | §2, and a result by the function's own: `map(f, xs)` over `T` with `f` known to give `S` is a container of `S`. `S` is inferred at the call, not declared | Rust: [`map<B, F: FnMut(Self::Item) -> B>`](https://doc.rust-lang.org/std/iter/trait.Iterator.html); Swift: [`map<T, E>(_ transform: (Element) throws(E) -> T) throws(E) -> [T]`](https://developer.apple.com/documentation/swift/sequence/map(_:)) |
| Making and filling arrays (156) | At `Vector{T}` with `T` open: `collect`, `copy`, `similar`, `append!`, an array literal and a comprehension keep `T` | Rust: [`FromIterator`](https://doc.rust-lang.org/std/iter/trait.FromIterator.html), the target type named by the caller |
| Predicates and ranges (275) | `>`, `>=`, `!=`, `in` follow from `Comparable` and `Equatable`; `isempty` from `Iterable`; `a:b` over `Int` and `eachindex` are ranges of `Int` | Rust: `PartialOrd`'s and `PartialEq`'s provided methods |
| Tuples, pairs, keywords (135) | Syntax: settled by the tuple's type, listed as field access is | — |
| Text (104) | `string(x)` a `String`; a value's text by `show`, over the types a program can meet. §4 | Mojo: [`Writable`](https://mojolang.org/docs/std/format/Writable/), whose `print` takes `*Ts: Writable` |

The declarations of each family are written when stage `chk4` has counted the entries that fail by cause.

## 4. Printing

To write: `show` over a closed set, after stage `err`, whose work on `showerror` over a program's exceptions is the first case of it.
