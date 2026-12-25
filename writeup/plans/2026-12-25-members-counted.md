# Counting a program's members from code that does not rest on the count

**Status:** adopted, 2026-12-25, the main session's design; the proxy runs first. Built as a stage of its own after `keep` is merged (E-989). It repairs finding 955.

## What is wrong

A closed build splits a call at a trait over the members that the program uses. It finds them by reading "its own compiled code for the types it forgets" ([compiler](../reference/compiler.md) §7.6, "Members by use"). That code was optimised under the count so far. Where a split over `Dog` alone is inlined, and the struct that held the `Pet` is taken apart, no store of the `Pet` is left to read. The build accepts, and the binary dies with a `MethodError`; the check says "fully typed".

```julia
mutable struct Held; a::Animal; end
hears(h::Held) = loud(h.a)
hears(Held(Pet(n)))              # the session: 41; the binary: MethodError
```

**The pattern:** a conclusion is drawn from code that was changed by assuming the conclusion. Finding 952 is its neighbour: there the evidence is seen, and the code that rested on the old count is not made again.

## The rule proposed

**The evidence for a member is read from code that no count has changed:** the inferred code of every call that the program can reach, before optimisation, whether the call is inlined later or not.
- A place that forgets a type counts it, as today; the list of places (§7.6) stays.
- A call's callees are followed as inferred, not as they are left after inlining.
- A branch that inference proved dead by the count alone still counts. One that is dead whatever the members are does not.
- What is evaluated while compiling (semi-concrete interpretation, `:foldable` calls) counts what its code forgets, or is not done where a split lies below it.

**What Rust does:** its collector reads what the code uses, which "can depend on optimizations". It also keeps the items that code mentions, computed "before any optimization-level-dependent optimizations", of which "the key property [...] is that it is optimization-independent" ([PR 122568](https://github.com/rust-lang/rust/pull/122568)). It was added since optimising dead code away hid errors. And for a trait object it instantiates all methods of the trait, "even if they never get called anywhere" ([the collector](https://doc.rust-lang.org/nightly/nightly-rustc/rustc_monomorphize/collector/index.html)), so no program lacks one.

## The alternatives, to be judged first

| | Read where | For | Against |
|---|---|---|---|
| a | the inferred code before optimisation, over all calls (the proposal) | one place; does not depend on the optimiser | the unoptimised code must be kept until the end of a round; dead code counts more members, so binaries grow |
| b | noted by inference at each statement | no second reading; members are known earlier, perhaps in fewer rounds | a note must travel with every answer taken from a cache, which is what failed in 952 |
| c | at the split: a value of a known type that meets no branch is counted | small | finds only what reaches a split with its type known; a value whose type is lost on the way is missed |

(c) is cheap as a tripwire beside (a): it names a program that (a) missed, at build time, in place of a crash.

**After the proxy** (`experiments/implementation/mem/README.md`, branch `mem`): the rule holds. Over six programs, 484 corpus rows and 960 generated programs none is newly refused; the largest growth is 0.65 %; no generated program differs (26 and 20 on the base). Three changes, adopted:
1. The note is read once from the finished frame, before inlining, and not at each statement: only there is a value's origin known. So it is (a)'s code with (b)'s carrying.
2. A branch that is dead by the count alone need not count. If its condition can become true, the count has grown and the branch is inferred again.
3. A union that flows into a union flows part by part.

**Added to the stage:** findings 943 to 947, places that no list has, and their rule: where the count cannot follow a value, the set is saturated and the build says which place did it. A limit that saturates must not refuse ordinary programs: each saturation over the ports, comp and the corpus is counted and named.

**The rounds** go to the architecture review: with a member counted from the moment its frame is inferred, 4 rounds become 2 or 3, the check's inference gets 9 % faster and cannot get more than 38 % faster that way, since the first round is most of it. In a build, inferring again only what read a set that grew may give more.

## What decides

1. The reviewer's generator (480 programs, `experiments/implementation/kept-review/`, and as many with new seeds): no accepted binary differs from its session. The base fails in every batch of 40.
2. The cases d1, d4, d6, b1, b3 are right. A gate holds them.
3. The four trimmed programs and the target session's binary: 0 errors, equal output, size at most +3 %, build time at most +10 %.
4. The first check in a new session no slower than `keep` leaves it, 2.0 to 2.15 s, by more than 10 %.
5. The rounds, before and after. If the members are known after fewer rounds, that is the way to a faster check, and the architecture review takes it up.

**Decided (mine), after [the review of `keep`](../reviews/2026-12-25-keep.md) §4: (b) is the rule, (c) the verifier's assertion.**
- (a) misses frames at constants and what is interpreted or evaluated while compiling, which have no inferred code of their own, and it counts code found dead later.
- (b)'s one weakness, that a note must travel with every answer, is what `keep` repairs (951, 952): the notes belong to the answer, and whoever takes it takes them by one function. The evidence for members becomes one more kind of note. Results of compile-time evaluation and of semi-concrete interpretation are noted too.
- (c) refuses, or begins another round, where a value of a known type meets no branch.
- The test: `kept-review/differs.sh 1000 12 40` prints 0 programs that differ. The base has 26 of 480, all of them by this rule.

**What would show the rule wrong:** programs that build today and are refused, since dead code now counts a member for which a call is unresolved. The count of these over the ports and comp comes first, by a proxy, before the rule is built.
