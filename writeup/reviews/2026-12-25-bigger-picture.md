# The bigger picture: a simpler Julia (E-992)

A second independent review: julia `next` 580bb7066a (`wt/keep-julia`), TraitWorld 5df2936, plain Julia v1.13.2
beside them. I built none of it. My own picture was written and committed first (`picture.md`, 5eeb708c), before
I opened the first review, its probes, the plan of 2026-12-24, the session notes, the findings list, the
alternatives or the lessons. Section 3 says what reading them changed.

**The marks.** **[V]** I verified it: in code (the place is given) or by a run of mine (the log is in `logs/`).
**[M]** Another stage measured it; I cite its log and did not run it again. **[R]** Reasoned, not verified.
Where a gain is claimed it says which kind: *simpler to implement*, *simpler to use*, or *faster*.

## The stages at work

**None of `mem`, `whole`, `ode`, `drops` is made unnecessary, and none should stop.** No step below conflicts
with what they build. What changes for each:

- **`drops`** has run the test that carries my first idea, and says so itself: of 238 memberships in real loads, 2
  join a type and a set that both existed, and both are the library's own **[M `drops` README, "The architecture
  review's two tests"]**. Its repairs are right for a session. What an *image* records of a negative would not be
  needed under step 1 below. So: merge it as it is, and add no further form of record for images (its "rule 5"
  edges for 2 % more pairs) before the owner has decided step 1.
- **`mem`** stays. A build that collects members from inferred code at a closed list of places is what any
  collector needs. What step 3 removes later is the rounds around the count, not the count.
- **`whole`, `ode`** are the substance of the direction (checked once, at the bound). `whole`'s own result, that
  typing saves a user no compilation **[M `whole` README]**, is the missing half of it: finding 909, which I rank
  higher than the list does (section 5, step 3).
- **`keep`** (merged): a check kept across sessions is needed only while "will it build" is a question about the
  whole program. Under step 3 it is not, for fully typed programs. No action now.

---

## 1. The picture

### In one sentence

**Kept code may rest only on what nobody but its own dependencies can change; then a thing that is kept is valid
wherever its key matches, and nothing has to guard it.**

Julia keeps compiled code, images and cache files, and guards each against the rest of the world: any package
loaded later may change what was kept earlier. The prototype proved that kept code *can* be made safe (the facts
rule, ownership), and then kept every guard and added its own. The picture is the same result, taken as the
language's rule instead of a property that is measured.

### Four rules

1. **Code that is kept rests on facts only.** A call whose method is known from the types; a function only its
   owner extends; a declared result. Not "these are all the methods that match this abstract call today". (The
   design's facts rule. Today it holds for trait code and under the setting `all`.)
2. **Only owners define, and it is checked where the definition stands.** A method names a function or a type of
   its definer. A pirate is refused, always, by its signature alone. (Today: followed and reported by default,
   refused in strict mode where it would win.)
3. **Every definition is new with its unit.** What a package defines names something the package defines. What
   an extension defines names something of each trigger. A membership gives a type the trait, not the trait's
   supertraits. A method on someone else's function may not rest on the definer's trait alone where values of
   older types fall under it (`show(io, x::MyTrait)`); at a box of the trait it may. (New. It is Rust's orphan
   rule.)
4. **A function takes methods from other packages only if its owner says so.** What is neither exported nor
   `public` is its owner's alone. (Today: the default in trait modules and in Base.)

Rules 2 to 4 say who may change a fact: its stakeholders, which are dependencies of the code that holds it. The
key of an image names its dependencies' builds. So an image is right wherever it loads.

**Development is the exception, and the only one.** The prompt, a package under Revise, and evaluation into
another module change things under running code. There Julia's present machinery (edges, backedges, worlds)
works as it does now. It is a tool for a person at a keyboard, with a person's budget of time.

### A session

- **Install.** Each package gets a key: its tree, its dependencies' keys, its settings.
- **Precompile.** The image holds the package's methods at their declared signatures, the tables of its members,
  and its check's verdict. A broken contract is an error here, at the line.
- **`using`.** The file under the key is mapped. Its methods and memberships are added. Nothing is looked up
  again, nothing is scanned, nothing ends. The order of loads does not matter.
- **The first call.** Package code is in images. The prompt's own lines are compiled as now.
- **Defining, redefining, editing a package.** Development: as now, and nowhere else.
- **A second session.** The same keys, the same files.
- **A binary.** Whether it builds was settled when each piece was checked. The build collects what is reached and
  compiles it; with the whole program in view it may make calls direct. It cannot find a new error in checked code.

### What no longer exists

*For a user:* invalidation at a load; a load that changes what loaded code does; piracy; the strict and the
default tier; a first call that is slow because of what was loaded before; a build that fails after the session
said it would work.

*In the implementation:* section 4.

### Two honest candidates

- **A, the confined guard.** Rules 2 to 4 for everyone; rule 1 only where it holds today (trait code, `all`).
  Plain packages keep Julia's speculation and Julia's guards. Loads only add *for code compiled by facts*.
  Nothing gets slower. Two policies, two system images and the validation of plain code stay.
- **B, one rule.** Rule 1 for all kept code. Plain code loses one thing: speculation over the methods of an *open*
  function at an abstract argument. It keeps it for its own internal functions (rule 4), and gets a type back
  from a declared result.

**I choose B as the picture and A as the first half of the way.** A needs no decision about plain code's speed
and already removes most of the load's work for trait code. B is what makes it "Julia, simpler" and not "a
second mode". Whether B's price is small enough is not known yet: section 6, experiment 2. Upstream is moving
the same way, one function at a time (section 7).

---

## 2. Where the leverage is, by what shows up in a session

| What | Where the weight is | Leverage |
|---|---|---|
| Install, resolve | Not read (Pkg's resolver). The manifest already holds a tree hash for each registered package | the key can be computed here |
| Precompile | One image per set of flags **[V `loading.jl`:1723, `CacheFlags`]**; a workload decides what an image holds | declared signatures in place of a workload (909) |
| Finding a cache | Up to 10 candidates per package **[V `loading.jl`:3372]**, each opened, its header parsed, each included file's time, size and hash compared **[V `stale_cachefile`, 193 lines; `any_includes_stale`:4103]**. 7 % of a stock load **[M E-185]** | found by key; the search only for a package under development |
| `using`: methods | Each new method is intersected with the existing ones and their specializations **[V `gf.c` `jl_method_table_activate`, 251 lines]**. 27 % of a stock load **[M E-185]** | skipped for a definition that is new with its unit |
| `using`: validation | Every edge of the image is looked up again **[V `reinfer.jl`, 660 lines]**. 34 % of a stock load **[M E-185]**; on `next` validation, memberships and methods are 1.92 of 5.25 s over five loads **[M dossier §4.5]** | not needed for code that rests on facts only |
| Extensions | A package loaded when its triggers are; no rule on what it may define | rule 3's clause; then it is an ordinary entry under a key |
| The first call | LLVM, 46.5 % of the target session **[M dossier]** | nothing of mine; I agree with the first review (fewer instances, a cheaper tier upstream) |
| The prompt and display | the first review's proposal 1 | agreed |
| Defining and redefining | edges, backedges, worlds | leave: this is what they are for |
| Errors | the check at the bound; `MethodError` at run time | agreed with the first review: one check |
| Threads and tasks | not examined. The only machinery the prototype adds here is the member check's queue, waits and leases, which the first review's proposal 2 removes | |
| Tests | deps are compiled again where the test's flags differ from the session's. Not examined further | a candidate, no evidence |
| A binary | the closed build infers the program in rounds; the session's check does the same to predict it | the verdict made local (step 3) |

---

## 3. What reading the others changed

**Agreed with the first review, in one line each:** one check, at the bound (its 2, 3, 6). The rounds become a
work list (5). The prompt's hand-over (1). A gate against the compiler's own code compiled in a session (8). The
facts rule, declared results and the absence edge as a form are right. I do not repeat them.

**Corrected in my own picture:**

1. *"No invalidation at a load" needs rule 1, not only ownership.* I wrote that a new unit's methods "name
   something no earlier code could name, so the scan has nothing to find". That is true for code that rests on
   facts. It is false for plain code: a new type's method does meet an earlier call at an abstract signature.
   Lessons §1 says it ("lost code is an open-world problem, not a piracy problem"), and `drops`' log shows it:
   of 793 codes that later loads end in the ports' session, the tool names a first cause for 16, and **every one
   is a call at an abstract signature**; 600 follow those, 176 have no cause named, 1 is a membership. In the
   run of stage `comp`'s packages, 230 of 230 named causes are abstract too, 165 of them calls at
   `Compiler.AbstractInterpreter` that the engine's own interpreter type ends **[M `drops/logs/lost-stage-main.log`;
   the classification is mine: no named cause is free of `Any`, an abstract type, a bare `Type` or a variable]**.
   So idea 1 holds in full only under candidate B, and for code compiled by facts under A.
2. *"No absences" was too much.* A guarantee that no membership ever ends code was tried and its payer was plain
   code's inference (lessons §1, GT-1). I do not propose it again. What I propose is narrower: a negative about
   a *concrete* type is final by ownership once both owners are loaded (rule 3), so an image needs no record of
   it. A negative about an abstract type is not a fact, and only code that rests on facts stops folding it.
   Plain code and development keep the absence edge as it is. Section 9 argues this against the recorded reason.
3. *"A binary is linked from the images' code" is withdrawn.* The quick build already takes the session's code,
   in 2.1 s after an edit **[M dossier]**. The closed build is 3.5 times faster on the heavy step because it
   knows the members **[M E-983, `fast/README.md`]**. And machine code that is independent of the builds it calls
   needs a relocation of its own (alternatives §7, F-27). What I keep of it: the closed world is an
   *optimization*, never a second set of rules that can refuse (step 3).
4. *Tables.* Witness tables were tried and removed for a real defect: a pointer runs in the latest world
   (alternatives §3). The table behind the split answers it for a session, and stays. My point is only about a
   *build*, where no world moves, and it is the first review's proposal 5, part 3. I build on that; I do not
   propose tables for a session again.

**Where I go further than the first review:**
- It looked at the middle (checks, rounds). It left loading, caches, ownership and the two policies as they are,
  and judged none of the owner's decisions wrong. Three of them are in question here (section 9).
- It could not judge the negatives. `drops` has since run its test 2; with my census this is enough for a rule
  (step 1).
- It asks that fewer callers be inferred again. I ask that the *verdict* stop being a property of the whole
  program (step 3).

---

## 4. The ledger

Sizes are the dossier's table (lines added to Julia, a reading of names) unless marked. "Goes" means the code is
deleted. "Confined" means the code stays for development and no longer runs at a load or a build.

### Julia proper

| Mechanism | Size | Under the picture | What takes its duty | Defects that cannot occur |
|---|---|---|---|---|
| Validation of an image's edges at each load | `reinfer.jl` 660 lines **[V]**; 34 % of a stock load **[M]** | **confined:** runs only for functions a development event has touched in this session (a set, empty in an ordinary session) | the key, and rules 1 to 3 | an image that loses code at a load; times that depend on the order of loads |
| The scan at each method's activation | 251 lines **[V]**; 27 % of a stock load **[M]** | **confined** to a definition that is not new with its unit: a redefinition, an edit | rule 3 | the same |
| Backedges of an image's code | put in at each load | **lazy:** put in at the first development event that needs them. Upstream did the same for bindings (57435, 65011 **[M dossier §5.2]**) | – | – |
| The search for a valid cache file | `stale_cachefile` and its helpers, about 600 lines of `loading.jl`'s 4,521 **[V outline]**; 7 % **[M]** | **confined** to packages under development (a path, not a tree hash) | the key | a stale cache that is taken; a valid one that is not found; ten files per package |
| Speculation over an open function at an abstract call (B only) | no lines go; it stays for sealed functions | **narrowed** | a declared result | the stream of one-function repairs upstream (section 7) |

For Julia proper the gain is mostly *faster* and *simpler to use* (no load order, no invalidation to hunt), and
only a little *simpler to implement*: the guards stay in the source for development. I say this plainly: the
picture deletes work and classes of failure in Julia proper, not many lines.

### The prototype

| Mechanism | Size | Under the picture | What takes its duty | Defects that cannot occur |
|---|---|---|---|---|
| The member check at first use, queue, waits, leases, reach | 1,752 + 181 + 389 in Julia, 1,825 in the library | goes (the first review's 2) | one check at the bound | 47 findings' class: order of first use, a wait inside inference |
| The rounds; a caller inferred again when a set grows | 2,125 | goes as rounds (the first review's 5; step 3 here) | a work list; the split laid after inference | 943 to 947, 955, 948, 953: a count that inference feeds back into itself |
| The present check, stand-ins | 6,127 in the library (stand-ins 1,689 **[V]**) | goes (the first review's 3) | the bounds engine | two engines that disagree |
| The record of calls, or the verifier | 1,885 or 921 | one goes (the first review's 3) | the other | – |
| The program's check in the session, and its kept form | part of 921; stage `keep` | goes for fully typed programs (step 3) | each piece's own verdict | a session that says yes and a build that says no; 954, 959 (a verdict that follows the order of questions) |
| What an image records of a negative; reading it at a load | part of 1,401 (absences, dropped methods, final cells) | goes for deep-class code in images (step 1): final for a concrete pair, not folded for an abstract one | rule 3 | 941, 942, 965 to 967: an image that loses code at its own load |
| Final cells, "closed after load" as an option | `jl_membership_final*` **[V `datatype.c`:643 to 760]** | goes | a pair is final by ownership | a finality that depends on time |
| The walk and the replay at a membership | 406 lines and part of 3,960 | **confined** to a late pair made in development | rule 3 | – |
| Strict mode, the report of pirates, the winning-pirate test at a load | `strict.jl` 804 lines **[V]**, and its part in Julia | goes (step 1) | refusal by the signature, at the definition | a verdict that depends on which package was loaded first (GT-2's cost at a load) |
| The policy per method as *two* policies, the G2 bit, the deep class, the second system image, the second image directory (B only) | part of 1,579; `sysfacts.so` 320 MB beside 232 MB **[M dossier]** | goes at the far end | one policy | code that is safe only "where the code under it is by facts" (lessons §1, GT-8) |

**What is new, and how large.**
- A test "is this definition new with its unit, and its definer's to make": a walk over one signature's names.
  The prototype has both halves: the ownership test of trait modules (`ownership.jl`, the module option
  `no_pirates` **[V `module.c`:800 to 860]**) and a freshness cut inside membership activation
  **[V `datatype.c`, `jl_activate_memberships`]**. New is that it is the rule for every module and that it
  *replaces* the scan. I estimate 200 to 400 lines in Julia. **[R]**
- A set of the functions that development has touched, read before an image's validation: tens of lines. **[R]**
- The key and the look-up by it: Pkg and `loading.jl`; I did not size it.
- The split laid after inference in a build: the first review calls it the largest step, and I agree.
- Checked entries compiled at their declared signatures into the image (909): the first review's and `whole`'s.

---

## 5. The path

Each step stands alone and can be stopped after. The first three in detail.

### Step 1. Ownership by the signature, and a load that only adds for code that rests on facts

**What.**
1. Every definition is classed where it is made, in every module: its definer's own; an extension's with each
   trigger named; a pirate; a late pair. First as a count that changes nothing, then as the rule: a pirate and a
   late pair outside development are refused.
2. A definition that passes and is new with its unit skips the activation scan and the membership walk.
3. An image's code in the deep class is not validated at a load. Plain code is validated as now.
4. An image records no negative about a concrete type: such a pair is final when the owners of the type and of
   the set are loaded. A negative about an abstract type or a family ("no `AbstractString` is a `Callable`") is
   no fact: a new subtype may join. Code in the deep class does not fold it; it keeps the trait's method as a
   candidate and tests at run time. Plain code records it as now.
5. Strict mode, the report tier and `@closed_after_load` go.

**Why it is sound [R].** A fact's stakeholders are dependencies of the code that holds it. Their builds are in
the image's key. A package that is no stakeholder can change the fact only as a pirate (refused), or through a
membership of an old type in an old set, or through a method at its trait that old values fall under (rule 3
refuses both). An extension can change a fact about its triggers; every unit that can name all of them was
compiled with the extension loaded. That last sentence I did not verify in `loading.jl` for every order of
loads.

**What exists already.** The ownership test, the freshness cut, the G2 bit, lemmas O and D. So this step is
mostly switching defaults and deleting.

**What it saves.** *Faster:* at most 37 % of a load of trait packages (1.92 of 5.25 s **[M]**); I cannot say how
much of that is deep-class code. *Simpler to use:* one tier; no load order. *Simpler to implement:* the image
half of the negatives, strict mode, final cells.

**What it costs.** Section 8: pirates by the letter in existing packages; nothing in the four ports.

### Step 2. Find out what rule 1 costs plain code, apart from two faults that are not the rule's

**What.** Under `all` today four of thirteen small programs of plain, loosely typed code run 6 to 28 times
slower **[V `logs/tails.log`]**. The profiles put two of the four on faults of the implementation
**[V `logs/tailsprof.log`]**:
- **985:** `Compiler.return_type` is run again at each call (`escape_string` → `Iterators.Stateful` →
  `approx_iter_type`): a new interpreter, a method look-up, an inference, about 4 µs a call. The principled
  repair: a run-time answer of `return_type` is remembered until the function's methods change.
- **986:** a run-time site at a closure's call (`g.f(x)` in `Base.Generator`) costs about 700 ns where plain
  Julia's dynamic call costs about 30.

Repair both. Then measure again: the thirteen, the target session, and one upstream session, under `all` and
with the scripts' own functions owner-only by default (rule 4).

**Why first.** It decides between A and B, and it costs days. It also helps today's users of `all`.

### Step 3. The verdict is local; the closed world only optimizes

**What.** Three parts, in this order:
1. The first review's count (its proposal 6): in checked code, which calls at a value known only by its trait
   are read from a declaration, and which descend. Then the rule: such a call is read from a declaration, or the
   entry is refused with "declare it".
2. With that rule a caller's type never depends on who the members are. So in a build the split is laid after
   inference (the first review's 5.3), from what the work list has collected by then. No caller is inferred
   again; a member found late adds its methods and one branch.
3. Then "will it build" is the conjunction of verdicts that already exist: each typed package's (in its image),
   and the program's own code checked against declarations. The session does not infer the whole program to
   predict the build, and keeps no such check. The build cannot refuse checked code.
4. Beside it, 909: a typed package's image holds each checked entry at its concrete declared signatures and its
   members' tables (the tables are there: E-557 **[M compiler §7.3]**). This is where typing starts to save a
   user compilation.

**What survives of the prototype.** The facts rule and its code; declared operations and results; memberships
as entries and sets in subtyping; the bounds engine; the verifier; the table of a call's targets; the quick
build and the session store's vehicle; the absence edge and the walk, for development; `mem`'s count.
**What is thrown away:** the left column of the ledger's second table.

### Later steps, in short

4. **Found by key.** A registered package's image is looked up by a key computed from the manifest; images, the
   session store and (while they exist) kept checks are entries of one store.
5. **B.** One policy, one system image; Base's surface declared. Only after step 2 says yes.

---

## 6. What would show it wrong

Written before the run. "Refuted" is the result that would make me withdraw the step.

| # | Idea | The experiment | Refuted if | Status |
|---|---|---|---|---|
| 1a | Ownership by the signature is affordable | The census: every method that packages define, classed (`census.jl`) | pirates above 3 % of methods upstream, or spread over most packages | **Run. Not refuted.** 901 of 69,930 (1.29 %), 344 (0.49 %) when packages of one family count as one owner; 9 definers hold 94 % **[V `logs/census-plain.log`, `-families.log`]** |
| 1b | Rule 3 costs the ports nothing | The same on `next` with the library and four ports | more than a handful of methods at a bare trait on a foreign function | **Run. Not refuted.** 42 such methods: 24 at a box, 12 the lowering's own, 6 `convert(::Type{OwnTrait}, …)`. At a bare trait where old values fall under it: 0 of 13,097 **[V `logs/census-next.log`]** |
| 1c | An extension names its triggers | The same | above 10 % of extension methods name no trigger | **Run. Not refuted.** 73 of 1,744 (4.2 %), most of them one family split in two packages (`StaticArraysCore`). My test asks for *a* trigger, not *each*: a lower bound **[V]** |
| 1d | Late pairs do not occur in loads | `drops`' `joins.sh` | late pairs outside the library | **Run by `drops`. Not refuted.** 2 of 238, both the library's **[M]** |
| 1e | Code is ended at a load only through an abstract call | Class the causes in `drops`' `lost` logs | one cause at a concrete signature without a pirate | **Read by me. Not refuted** for the named causes: 0 of 64 distinct causes (490 rows) in `lost-stage-main.log`, 0 of 11 (32 rows) in `lost-stage-ode.log`. 176 of 793 have no cause named: open **[M]** |
| 1f | Deep-class code needs no validation | Skip it for instances with the G2 bit (a test build, tens of lines); run `drops`' `lost.sh`, `randimg.sh` and the gates | one stale answer or lost instance in a run without pirates; or less than 0.2 s saved of 5.25 | **Not run** (needs a build). Hours |
| 2 | Rule 1's own cost on plain code is small | After 985 and 986: `tails.sh`; the target session; one upstream session under `all` | more than 2 of 13 above twice plain's time after the scripts' functions are owner-only; or a step of the target session more than 20 % slower | **Half run.** Today 4 of 13 are above 2×. Owner-only brings `shapes` back (7.0 → 0.28 ms, plain 0.26 to 0.84). `print` and `map_any` are 985 and 986. `tree` (15 against 0.9 to 2.4 ms) is not explained: Base's fold calls the script's function at `Any`, and owner-only did not bring it back **[V]** |
| 3 | A caller's type need not depend on the members | The first review's count, engine on, five packages | calls that descend are above a tenth, or mostly Base's undeclared functions | **Not run**: needs `whole` and `ode` merged. Today 165 of 215 noted instances are such joins **[M 976]**, so it is refuted *for unported code*, as expected |
| 3b | The late split costs no speed | E-983's program with the split laid after inference | the small binary more than 1.5 times slower | **Not run** |
| 4 | The search for a cache matters | E-185's share | below 3 % of a load | 7 % on stock, one session **[M]**. On the target session not measured |

**What the tails do and do not show.** Thirteen programs of my own, one node at load 88 of 128, three processes
per arm, the least of nine calls. They show where the rule bites and that sealing gives one case back whole.
They are no measure of real packages.

---

## 7. How others do it

**Rust.** The orphan rule: "a trait implementation is only allowed if either the trait or at least one of the
types in the implementation is defined in the current crate", and no uncovered type parameter may come first;
the stated reason is that otherwise "adding or updating a dependency could break compilation"
([reference](https://doc.rust-lang.org/reference/items/implementations.html)). `Box<Local>` counts as local:
that is the box clause of rule 3. Optional parts only add: "features should be *additive*. That is, enabling a
feature should not disable functionality" ([Cargo](https://doc.rust-lang.org/cargo/reference/features.html)):
that is the extension clause. A value known by its trait is called through a table made per type and trait
([reference](https://doc.rust-lang.org/reference/types/trait-object.html)). Rust pays for the orphan rule with
wrapper types, and has kept it.

**Swift.** A conformance of someone else's type to someone else's protocol is called out since Swift 6: "it is
indeterminate which definition of this conformance will 'win'", and if the owner adds it later "this client
will fail to build"; it is a warning, silenced by `@retroactive`
([SE-0364](https://github.com/swiftlang/swift-evolution/blob/main/proposals/0364-retroactive-conformance-warning.md)).
So Swift tolerates the late pair and marks it; rule 3 refuses it outside development. Across a module's border
the compiler may "only make static assumptions" that later versions keep, and `@inlinable` is "a promise from
the library developer" ([library evolution](https://www.swift.org/blog/library-evolution/)): a declaration is
the boundary, and seeing through it is opt-in.

**Mojo.** "Conformance is declared where a type is defined." "You can't add traits to existing types."
([manual](https://mojolang.org/docs/manual/traits)). Stricter than rule 3: only the type's owner.

**Dylan.** Sealing "enable[s] a range of compiler optimizations, and also clarif[ies] the programmer's intent";
a sealed domain lets a library "make specific portions of a generic function and of the class hierarchy
invariant without disallowing all future changes"; another library may add a method only if a specializer is
disjoint from the sealed one ([DRM](https://opendylan.org/books/drm/Sealing_Overview),
[sealed domains](https://opendylan.org/books/drm/Define_Sealed_Domain)). This is rule 4 with a finer grain, in a
language with multiple dispatch, from 1996.

**.NET.** Code compiled ahead may inline only inside a "version bubble", "a set of DLLs that we are willing to
update as a set"; across it calls go through a slot that is fixed lazily
([ReadyToRun](https://github.com/dotnet/runtime/blob/main/docs/design/coreclr/botr/readytorun-overview.md)). The
bubble is our key: an image and the dependencies its key names.

**Julia's own developers.**
- "most invalidations come from poorly-inferred code"
  ([2020](https://julialang.org/blog/2020/08/invalidations/)): the open-world problem, stated by them.
- Merged in July 2026: a flag on a function that tells inference "to always do a dynamic dispatch for abstractly
  typed calls" to it, because with one applicable method "the compiled code will get invalidated when a package
  adds another" ([PR 61504](https://github.com/JuliaLang/julia/pull/61504)). **This is the facts rule, for one
  function, by opt-in.**
- A draft: `Base.Experimental.@extension_point f`, "Calls to such functions never participate in world
  splitting"; its author counted 10,603 methods across packages on 853 functions in one plotting stack
  ([PR 62292](https://github.com/JuliaLang/julia/pull/62292)). An earlier form switched the speculation off
  everywhere; the monthly report says it "greatly reduces invalidations, but also greatly reduces runtime speed"
  ([report](https://julialang.org/blog/2026/08/this-month-in-julia-world/)). **This is rule 4 from the other
  side, and a warning about B's price.**
- The manual on extensions: "it is ok to assume that the extension owns the functions in its parent package"
  ([Pkg](https://pkgdocs.julialang.org/v1/creating-packages/)): no rule on what an extension may define.
- Type piracy is discouraged in the style guide and checked nowhere.

I read each page once, through a tool, today. What upstream decides is not predicted here.

---

## 8. What it costs

### Plain code

**Under A: nothing in speed.** A pirate is refused: section "Packages".

**Under B:** *who loses:* code that calls an **open** function (public, extended by others) at an abstractly
typed argument and today gets a split over the two or three methods that match. *How much:* today's `all` is an
upper bound with two faults inside: 6 to 28 times in four of thirteen loosely typed programs, at most about 1.5
times in the other nine **[V]**. Upstream's own trial says "greatly" **[M]**. *What plain code computes does not
change*: values are the same; `return_type` keeps plain inference's answer (facts §7). *The way back, in order:*
1. nothing to do for a package's or a script's own internal functions (rule 4): measured, back to plain speed;
2. a declared result on the open function: the type comes back, the call stays a dispatch;
3. concrete types at the call, as everywhere in Julia;
4. a trait in place of the abstract type: a split or a table.
Base's own loosely typed code (printing, `show`) pays too: `show` of a nested value is 1.4 times slower under
`all` **[V]**, and the system image is 320 MB against 232 **[M]**.

### Packages

**What a port must do:** define nothing as a pirate (a trait module does this already); name the functions that
others may extend in a `public` or `export` line; in an extension, name each trigger in each definition. Nothing
else is new for a port. The cases:

- **A ported package, TraitMakie.** Pirates: 0. Methods at a bare trait on someone else's function: 0; its six
  `convert(::Type{ColorSpec}, …)` name a new type's own value and are allowed **[V census]**. Its memberships
  are of old types in its own new traits, or of its own types: allowed. It has no extension. So: no change.
  The library itself has 138 methods of Base's functions at Core's boxes (`/(::Float64, ::Dynamic{<:FloatLike})`),
  pirates by the letter: they belong in Base, where the sets are.
- **A plain package, ColorVectorSpace** (157 pirates, the most after one family split): it defines arithmetic
  of Base (`+`, `dot`, `rad2deg`) on ColorTypes' types. Under rule 2 these move into ColorTypes, or ColorTypes
  names ColorVectorSpace a joint owner (the design has this: joint owners, alternatives §5), or they become an
  extension of ColorTypes. One declaration in the owning package settles all 157.
- **StaticArrays** (540 by the letter): the types live in StaticArraysCore. One family, one joint-owner line.
- **SciML's solve front end** (DiffEqBase 32, NonlinearSolveBase 12): the recorded case; joint owners.
- **Rule 4 for every module:** 1,176 methods (1.7 %) extend a function that is neither exported nor `public`
  where it lives: 255 functions of 23 owners (`Base.Broadcast.broadcasted` 123,
  `ChainRulesCore.derivatives_given_output` 79, `Tables.getcolumn` 22, …) **[V census]**. Each owner adds its
  names to a `public` line. This is the cost GT-23 named (86 methods on Tables' interface); it is the owner's
  one line, not the extenders' change.
- **Rule 3 for extensions:** 73 of 1,744 methods name no trigger; most are the StaticArraysCore split.

### The guarantees and the goals

- G1 (the same answer or an error): unchanged. Development follows definitions as now.
- G2 (stable caches): becomes a rule with one exception (development), from two tiers with a list.
- Errors early, at the user's line: better. A pirate is reported at its definition, not when it wins.
- The path for the ecosystem: steeper at one point (pirates must go before a package loads), named in advance,
  and each case has a one-line answer in the owning package.
- Teachable: "only owners define; a load only adds" is one sentence. It replaces the default and strict tiers,
  the three tiers of pirate, closed after load, and the deep class as a thing a user must know.
- Speed where types are known: unchanged. Speed where they are not: the claim was never made (goals §1).

---

## 9. The owner's decisions I put in question

1. **"Finality should be opt in"** (2026-11-09), and its successor, a negative folded "wherever it holds"
   with a record. *Recorded reason against finality by ownership (PE-19, "sealed membership"):* closed after load
   "restricts no declarer and settles the answer by time". *My answer:* settling by time is what makes the
   answer depend on the order of loads and what images must then record and read again (941, 942, the whole of
   `drops`). Restricting the declarer costs 2 of 238 memberships, both the library's **[M]**. It settles the
   concrete pairs; an abstract pair can never be final in an open session, by any rule. I do not bring back
   "a membership invalidates nothing": in development a membership ends what relied on its absence, as now.
2. **Pirates are followed by default; strict mode is a switch** (design §2.5). *Recorded reasons:* strict mode
   by default "refuses at a definition, so a session's order of loads decides which package fails", and a report
   of every pirate by the letter names 821 methods of which "most end nothing". *My answer:* both are about the
   *winning* pirate, whose test needs the session's code. A refusal by the signature needs none, is the same in
   every order, and is what trait modules do already "independent of load order (Rust's orphan rule)"
   (alternatives §5). The 1.29 % are the price, once, in about a dozen packages.
3. **Owner-only is the default only in trait modules** (GT-23, an agent's choice) and **plain code keeps all of
   Julia's behaviour in the product setting; `all` is the user's choice.** These rest on "plain Julia may lose
   nothing". Under the looser brief: rule 4 everywhere costs the owners 255 names. B costs plain code speed at
   abstract calls of open functions, with the ways back of section 8. B is conditional on step 2.

I question none of: the check at the bound stays; fully typed is a property of the package; assumptions by
`@assume`; no claim of better steady-state speed; the session store; the quick build.

---

## 10. What I would not touch

- **Worlds, edges and backedges.** They are the right tool for a person changing code under a running session.
  Images of Lisp and Smalltalk show the alternative: no worlds, and a redefinition seen by running code. G1 is
  worth more.
- **The absence edge and the membership walk, as forms.** For development they are right; `drops` has shown the
  two are not one record **[M]**.
- **Sets in subtyping, method specificity, ambiguity.** 43 % of the difference to Julia. I have no evidence
  that a shape can go; the first review's census of shapes decides, not me.
- **The split and the table in a session.** The ladder of 5.56, 9.14 and 18.4 ns **[M E-443]** is sound, and the
  world-age reason against bare tables stands.
- **The full build as a separate, slower build.** It is where the closed world pays (3.5 times). It should stop
  being able to say no; it should not go.
- **A store with its own loader and relocation.** The recorded reason stands. "Found by key" changes the
  look-up, not the image format.
- **Remembered validation.** Rejected for its complexity; I agree. Step 1 does not remember a validation, it
  removes the need.
- **Precompile workloads for plain packages.** They hold what nothing else can name. They go only for typed
  packages.
- **LLVM, the JIT's plumbing, a first tier.** Upstream's, as the first review says.
- **Extensions as a mechanism.** Keep; add the naming clause.
- **`eval`, `invokelatest`, the prompt's freedom.** A session may do anything to itself. Only what is *kept*
  has rules.

---

## 11. What I am unsure of, and what I could not verify

- **Whether B's price is small.** The central open point. Two of four bad cases are faults, one is cured by
  rule 4, one (`tree`) I cannot explain. Upstream's trial is a warning.
- **The extension argument of step 1:** that every unit able to name all triggers was compiled with the
  extension loaded. Not checked in `loading.jl`.
- **Binding edges** (globals) of deep-class code: I assume they are their module's own and pinned by the key. Not
  checked.
- **Supertraits.** Rule 3 needs "a membership gives the trait, not its supertraits". I did not read how
  `@implement` treats a supertrait today. Decision 926 makes supertraits more common, so this matters.
- **How much of a load's validation is deep-class code** (step 1's time). The dossier does not split it.
- **Who holds the 83 absences about an abstract type or a family** (of 103): deep-class code or plain code. If
  deep-class code holds many, step 1 turns folds into run-time tests there, and that cost is not measured.
- **The 176 of 793 ended codes with no cause named.** If one rests on a concrete call, experiment 1e is refuted.
- **The census reads names.** An owner is a root module; a family is a shared prefix. A method that names its
  definer only inside a `Union` or a bound is counted as naming it. Constructors count as the type's functions.
- **Sizes** are the dossier's, by names, and "part of" where a mechanism is shared between a load and
  development. I did not measure what a deletion leaves.
- **The absence edges counted (103 in 109,512 code instances)** are of images after a load, not of a working
  session **[V]**.
- **Pkg, tests, threads, the GC, codegen:** not read.
- **The binary of `wt/keep-julia` reports commit bda90cfc52\*, its tree's head is 580bb7066a** (989).
- Upstream's pages were each read once through a tool.

---

## 12. Findings that must not be lost

Not written to `writeup/`; for the main session.

- **985.** Under `all`, `Compiler.return_type` runs again at each call where plain code folds it
  (`Iterators.Stateful`'s `approx_iter_type` under `escape_string`): `print` of a tuple with a string is 10
  times slower (8.6 to 9.1 against 89 to 92 ms for 20,000). Proposal: remember a run-time `return_type` until
  the function's methods change. `logs/tails.log`, `logs/tailsprof.log`.
- **986.** Under `all`, a run-time site at a closure's call costs about 700 ns (`g.f(x)` in `Base.Generator`,
  half of the samples are its own): `map` over a `Vector{Any}` is 25 to 28 times slower. Plain Julia's dynamic
  call is about 30 ns. Not located further. The same logs.
- **987.** After the library and four ports are loaded, the session's 109,512 code instances hold 103 absence
  edges: 83 about an abstract type or a family against a set, 12 about one concrete type, 8 "every membership";
  59 of them at `Callable`. `logs/census-next.log`.
- **988.** Ownership in upstream's packages (CSV, DataFrames, CairoMakie, OrdinaryDiffEqTsit5; 371 modules,
  69,930 methods): 80.7 % on the definer's own function, 18.0 % on another's function at an own type, 1.29 %
  pirates by the letter (0.49 % by family); 1,176 methods on 255 functions that are neither exported nor
  `public`; 73 of 1,744 extension methods name no trigger. In `drops`' logs every named cause of code ended by a
  later load is a call at an abstract signature. `logs/census-plain.log`, `logs/census-plain-families.log`.
- **989.** `wt/keep-julia`'s binary reports `bda90cfc52*` as its commit; the tree is at 580bb7066a. A log that
  takes the version from the binary names the wrong build.

## 13. What was run

All through `tools-local/onnode.sh`, QoS standby, each a job of minutes, on 2026-12-25; one job was preempted
and run again. Scripts and logs: this directory; `README.md` says how to run each. Nothing outside
`wt/big-exp`, `wt/big-tmp` and `wt/big-depot` was written.

## Addendum, 2026-12-25: what the main session does with each step

Copied from `experiments/implementation/big/REVIEW.md` (1278f6c4). I read the whole review and compared its numbers for ownership and for the tails with `logs/census-plain.log` and `logs/tails.log`: they agree. I did not check its classification of `drops`' lost code, nor its sizes. Paths `logs/` and `picture.md` are in that directory.

The picture is taken as the direction to test: *kept code may rest only on what nobody but its own dependencies can change.* Nothing that changes what plain code or a package may do is built before the user has decided it.

| | Decision | Why, and what comes next |
|---|---|---|
| The stages at work | **All go on** | `drops` is merged as it is and adds no further form of record for images until step 1 is decided |
| Step 2: 985 and 986 | **Repaired next,** a stage of its own, then the thirteen programs, the target session and one upstream session again | They falsify what we know about the price of the facts rule for plain code, and that price decides between A and B |
| Step 1, the test (1f) | **Run beside or after step 2,** when `drops` is merged: no validation of deep-class code at a load, in a test build | The gain is known only as an upper bound (1.92 of 5.25 s). The test also has to answer the review's three open points: extensions loaded late, edges of globals, how a membership treats a supertrait |
| Step 1, the rule: a pirate is refused by its signature, in every module | **A question for the user** | It changes which plain packages load. By the letter 901 of 69,930 methods (1.29 %), nine packages hold 94 % |
| Step 1, the rest: a late pair refused, a negative about a concrete pair final by ownership, strict mode and `@closed_after_load` deleted | **After 1f, with the same question** | Only worth it if 1f holds |
| Step 3: the verdict is local | **Joined with proposal 6 of the first review:** the count after `whole` and `ode` are merged | Its rule (a call in checked code is read from a declaration, or refused) is that proposal's question for the user |
| 909: checked entries compiled into the image | **Moves up:** the first stage after `whole` and `ode` | `whole` shows that typing alone saves a user no compilation. This is the missing half |
| Images found by key | Later | 7 % of a stock load; no design of ours blocks it |
| B: one rule, one system image | **A question for the user after step 2** | It costs plain code speed at abstract calls of open functions. Upstream's own trial says "greatly" |
| 987, 988 | Recorded as counts | |
| 989 | **Checked: only the label is old** | The images were built from the merge's working tree minutes before its commit (13:22 to 13:29, commit at 13:31), after the last source edit, and the running compiler has the commit's new fields and functions. The evidence of `keep` stands |

**What the review does not promise.** In Julia proper few lines go: the guards stay for development. The gain there is loads that do less and depend on no order. The large deletions are in the prototype, and most of them are the first review's.

**Added the same day, after the user read it** ("Facts for everything was already part of the plan. Ownership for everything is just strict mode for everything which was measured to not do much. I am also interested in options that go deeper when looking at how Julia loads packages."):
- The user is right on both, by the record: a load under strict mode costs and saves nothing worth naming (E-558); of 793 codes that later loads end, all but one with a known cause rest on an abstract call and none on a pirate at a concrete one (992). So step 1's rule on pirates is **not put to the user again** as a gain in time. Experiment 1f is dropped from stage `price`.
- What the review leaves out is the loader itself. A load of CSV, DataFrames, CairoMakie and OrdinaryDiffEqTsit5 in v1.13.2 takes 5.5 s of CPU: checking code 1.2, restoring data 1.1, inserting methods 1.0, the garbage collector 0.7 (`experiments/implementation/arch/dossier/logs/load-plain.log`, five processes summed). Two candidates, neither tried before as far as the record shows:
  1. **An image's code is checked when it is first asked for,** not all of it at the load. No rule of the language changes. Bound first by a count: what share of the loaded code does a session ask for. Refuted above one half.
  2. **The environment is linked once.** The packages of a manifest are loaded once in one fixed order, and the state after that is kept as one image that points to the packages' own machine code. The quick build's prepared image shows what a start then costs: 0.27 s with 63 packages (`experiments/implementation/quick2/README.md`). It takes 170 to 225 s to write, since it compiles everything again; an image of the state alone would compile nothing. Whether Julia's image format allows it is the first question. Facts are what makes adding a package a new link and no new compilation.

**Set aside the same day** (the user: "I don't think any of the deeper options are all that appealing right now."): neither candidate for the loader is tested or built now, nor images found by key. The text above keeps them. Of this review go on: 985 and 986 with the price of the facts rule (stage `price`), 909 after stage `join`, and step 3's count with proposal 6 of the first review.

**Steps 1 and 2, tested** (stage `price`, E-993, 2026-12-25; `experiments/implementation/price/README.md`):
- *A load that only adds, without validating code that rests on facts:* refuted. An extension's image can miss another extension that the session has, and gives a wrong value (finding 998). What it would save is small, 0.08 s of wall time for the five ports. Not built.
- *The price of the facts rule for plain code:* upstream's session takes 20.8 s under `all` and 38.1 in the product setting (v1.13.2: 39.0). Ten of 13 loosely typed programs stay below 1.4 times plain; three take 24 to 28 times (995). A setting between the two keeps the gain and loses the cost in the session's own code (E-998, `experiments/implementation/mixed/README.md`): packages by facts, the session's own code plain. Upstream's session 22.1 s against 41.5, and none of the 13 programs above 1.3 times plain. A package's own loop over a container of `Any` still pays. It goes to the user.
