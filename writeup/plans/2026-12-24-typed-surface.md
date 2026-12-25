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
- each call has a *key*: the method, and for each argument the definition of the function it is, or that it directly holds (a `Generator`'s). A call is taken for a recursion of a frame only where the two keys are equal. `map` over `f` that calls `map` over `g` is none;
- where a call is still limited, its widened result does not depend on the cache.

**Why it ends.** A program has finitely many methods and function definitions, and a key looks at a fixed depth and at the places the method declares. So there are finitely many keys, and a chain of calls without end meets one twice. There it is limited as before.
- The fixed depth is needed. A key that looked at every place in the types would not end: `f(g) = f(x -> g(x))`, begun with another function `a`, gives `b{a}`, `b{b{a}}`, `b{b{b{a}}}`, and each differs from all before it at the place where `a` stands. The same holds for `f(itr) = f(Generator(b, itr))`.
- What a function captures is therefore no part of the key.

**The second half is the harder one.** A call that is limited gives a result that is not cached, and the frames between it and the recursion's start are inferred again when they are asked for alone. Then the limit does not apply, or applies one step later. After the keys, what is left are the calls whose key is equal and whose types grow: `show` of a wrapper that prints a larger array is one, and is no recursion without end either. Two ways, to be decided by a count of what is left in the ports and the packages of `comp`:
- the check refuses to rest a "yes" on a cached result where the same call, inferred in its place, would be limited: the stricter answer, the same in each order;
- a limited frame between is inferred again from its own start, once, and that result is taken: the more precise answer, with a bound on how often.

- **Where:** in the compiler, under the facts policy and in closed builds. Plain code's inference stays as it is (facts §2). Whether Julia should have the rule for all code, through its hook `recursion_relation`, is a proposal for upstream. The hook is asked only where the limit is a soft one (`edge_matches_sv`), so the rule belongs beside it, not in it.
- **What could show it wrong:** inference that takes much longer, or does not end, on code with many closures. So the gate holds growing chains (`f(g) = f(x -> g(x))` begun with another function, and `f(itr) = f(Generator(b, itr))`), two alternating ones, and the time of inference over the ports.
- **The others:** Rust's and Swift's checkers read a function's declared signature and never its body, so the question does not arise. Where Rust's compiler works on something that may not end, it has a fixed depth, 128 by default ([`recursion_limit`](https://doc.rust-lang.org/reference/attributes/limits.html), which names macro expansion and auto-dereference), and an error, not a wider type.

## 3. The surface's families, by what they need

| Family | What it needs | The others |
|---|---|---|
| Functions that take a function (61 uses) | §2, and a result by the function's own: `map(f, xs)` over `T` with `f` known to give `S` is a container of `S`. `S` is inferred at the call, not declared | Rust: [`map<B, F: FnMut(Self::Item) -> B>`](https://doc.rust-lang.org/std/iter/trait.Iterator.html); Swift: [`map<T, E>(_ transform: (Element) throws(E) -> T) throws(E) -> [T]`](https://developer.apple.com/documentation/swift/sequence/map(_:)) |
| Making and filling arrays (156) | At `Vector{T}` with `T` open: `collect`, `copy`, `similar`, `append!`, an array literal and a comprehension keep `T` | Rust: [`FromIterator`](https://doc.rust-lang.org/std/iter/trait.FromIterator.html), the target type named by the caller |
| Predicates and ranges (275) | `>`, `>=`, `!=`, `in` follow from `Comparable` and `Equatable`; `isempty` from `Iterable`; `a:b` over `Int` and `eachindex` are ranges of `Int` | Rust: `PartialOrd`'s and `PartialEq`'s provided methods |
| Tuples, pairs, keywords (135) | Syntax: settled by the tuple's type, listed as field access is | — |
| Text (104) | `string(x)` a `String`; a value's text by `show`, over the types a program can meet. §4 | Mojo: [`Writable`](https://mojolang.org/docs/std/format/Writable/), whose `print` takes `*Ts: Writable` |

**What the path from the CSV file to the binary asks for** (stage `chk4`'s count, `experiments/implementation/chk4/README.md`; 31 of the 104 entries that do not pass wait for a declaration of Base's):

| Declaration | Entries |
|---|---|
| `Float64(x)`, `Int(x)` and `convert` to a number, at a number trait | 14 |
| `getindex`, `length`, `iterate` of a container known by a trait, with the element's type; `getproperty` | 12 |
| Arithmetic at two types: `+ - * / min max sqrt`, `literal_pow`, at a `T` and a `Float64` | 3 |
| `any(f, v)` at a vector of boxes | 1 |
| `string(x)::String` | 1 |

- **`convert` comes first.** It is also what is left of the wrong acceptances: a store into a typed place converts, and Base does not say at which types it can (finding 776). Rust's `From` and `Into` are the model: a conversion that can fail has another name.
- **Logging** needs `shouldlog` and `handle_message` at `AbstractLogger`: `@info` in a package is refused in a build and passes in a session (784).
- Asked for by the test programs, not by the path: `map(f, v)`, `accumulate` and `cumsum` with the result of `f`; `+` at a `Union{T, Missing}`.

## 3a. Stage `decl`: the declarations the path asks for

**Built and merged** (`experiments/implementation/decl/README.md`, E-985; the review: `writeup/reviews/2026-12-24-decl.md`). Three of the rules below changed on the way: arithmetic beside a `Float64` gives `Union{T, Float64}`; `Float64(x)` has a set of its own, `Floatable`; `copy` is stated at `Array` alone, for another array's copy is what its own `similar` makes. Open: logging, which needs a contract of an abstract type without methods (884).

**What it is for.** 31 of the 104 entries on the path from the CSV file to the binary do not pass because Base states nothing at an open number or container (the table above). Until they do, the packages under the session are not fully typed, and the session's verdict rests on reading their code at the program's types. `convert` is also the largest class of code that is accepted and then raises (776).

**The rules, to be tried against the count before they are built:**
- **A declaration states what holds for every member, and each member is held to it.** Where Base's own types do not all keep it, the declaration is wrong, not the types.
- **A conversion is stated by its target.** `convert(T, x)::T` holds always; what has to be known is that a method exists and can return at the source's type. To a number trait: from the literal types a program writes (`Int`, `Float64`) and from `T` itself. A conversion that raises for some values (`Int(1.5)`) is Julia's and stays allowed, with its result stated: the check promises that a method exists, not that it never raises. Rust splits these in two (`From`, `TryFrom`); Julia's one name is kept, for a package's code must stay ordinary Julia.
- **The result of arithmetic at two types** is stated only where one of them is a number that a program writes, with the member's own type as the result where Julia gives it for every member. Two members of unknown types need a promotion that both declare: refused as today.
- **A container's element type is the contract's parameter,** never `Any`.
- **Logging:** `shouldlog` and `handle_message` at `AbstractLogger`, or the build's replacements in all three checks; the way that gives one verdict in session, precompilation and build (784, 819).

**What could show it wrong:** a member of Base's or a port's that does not keep a declaration; plain code that dispatches, infers or is invalidated otherwise than on v1.13.2 with no library loaded; a check that gets slower for everyone.

## 4. Printing (stage `prt`; findings 762, 763)

**Built** (`experiments/implementation/prt/README.md`). The rule held for every reader but those that give the default `nothing`. Where only `IO` is known of the stream it was not enough: `get` and `haskey` need declared results there (811), which is work for this surface.

**What builds today** (`experiments/implementation/surf/print.jl`, `logs/print.log`; 22 types, each by `println`, by interpolation and at the prompt's `show`): numbers, symbols, ranges, structs, and unions with `missing` or `nothing` print. Arrays, dictionaries, sets, pairs, tuples and named tuples do not, although every type is known. The causes are few, and none is a missing contract:

| Cause | Refused |
|---|---|
| **The properties of an `IOContext` are values of type `Any`:** `get(io, :typeinfo, Any)`, `haskey(io, :compact)`; a property is written as a `Pair` whose type is made from the value | arrays, dictionaries, sets, pairs, tuples, named tuples |
| `typeinfo_implicit` is called in the session's latest world | arrays, by interpolation |
| `inferencebarrier(X)`, written to spare a session compile time | matrices |

**The rule.** A property is read at the type of the default that the reader gives (`get(io, :compact, false)` is a `Bool`; at a default that is a type, it is a type). Base's readers already rely on it. So the repair is a few replacements of Base in a build, beside those of stage `err`. They are of how a property is read and written, not of `show` for each type. A session does not change.

**What stays open is a value whose type is not known** (an element of a `Vector{Any}`, a field typed `Any`). It prints by stage `err`'s printer: Base's plain types as in a session, any other by its type's name. A type's own `show` cannot be found there, since nothing in the program says which types come.

**In a package,** where the value is open: `show(io, x)` at an `x` known by a trait needs a contract that says how `x` prints. The surface declares it once: a type is printable by its `show(io, x)`, with the result dropped.
- Rust: [`Display`](https://doc.rust-lang.org/std/fmt/trait.Display.html), whose `fmt` takes a [`Formatter`](https://doc.rust-lang.org/std/fmt/struct.Formatter.html): the options of printing are its methods, each with a type (`alternate` a `bool`, `width` an `Option<usize>`). That is the rule above.
- Mojo: [`Writable`](https://mojolang.org/docs/std/format/Writable/).
- To decide with the counts of stage `chk4`: whether every type is printable, as in Julia, or a package says it of its open argument, as in Rust. In Julia each value has a `show`, so the first needs no declaration by users; what it must exclude is a `show` that is not fully typed.

**What could show it wrong:** a text that differs from the session's. So the stage compares every case with the session's text, to the letter.

