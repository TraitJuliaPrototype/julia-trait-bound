# Lessons learned

What the work taught, stated as it holds now. Each lesson is one sentence in bold, what it rests on, and where its numbers are.

- The design itself is in the [references](../reference/README.md); the reasons for its shape in [the rationale](../design.md).
- What was tried and not taken is in [the alternatives](alternatives.md).
- Numbers are in [the evidence](evidence.md), by experiment (E-n). Tensions between the goals (GT-n) are in [the open issues](../open-issues.md) §1.
- The long form of each lesson, with the documents it came from, is in the agents' tier: [the harvest notebook](../record/harvest-2026-11.md) (L-n below), [the playbook](../record/playbook.md) and [the project's context](../record/context.md).

## 1. The design

- **The guarantee is the facts rule's. Traits make living under it cheap and checked.**
  - Code compiled by facts as it is written, one line per module and no trait, keeps its code through unrelated loads and does its first work faster (E-392).
  - So every claim is attributed to one of the two: the facts rule, or traits. (L24, L83)
- **In plain Julia, lost code is an open-world problem, not a piracy problem.** An abstract call depends on every method that matches, and any owner may add one. Under the facts rule only a stakeholder's change or a winning pirate ends code; piracy is what is left. (L17, L101)
- **Only concrete facts survive unrelated loads.** A fact "the methods matching this abstract signature are exactly these" is broken by any package that defines a subtype with a method. The proof is in [the proofs](proofs.md). (L101)
- **The guarantee is as strong as the code under it.** A port's code that rests on Base's plain code is lost when that code is lost (GT-8, E-392, E-478). Base's surface is part of the design's object. One standard library method (SparseArrays' `vcat` at Base's types) is the largest single cause in every round. (L30)
- **A trait is an abstract type that members may join later, with a contract checked at each membership.** Stating the design as that one premise, and deriving what follows, removed more rules than any review found. Where a port puts a trait beside an abstract type of the same meaning, the two are one thing. (L81, L82)
- **A membership behaves as a method does:** its worlds, what it invalidates, who may declare it, how an image holds it. It then needs no rules of its own. The parsimony is owed to the user; what implements it is whatever is simplest. (L28, L97)
- **One decider for what is compiled for a value: the value's own type.** It is Rust's and Swift's rule. A rule with several deciders (a default, a cast, the position, the first sight) produced most of the ports' questions. (L40, L46)
- **Whether code is compiled for a caller's value is the caller's to say, in the language.** A switch inside a library is `@nospecialize` turned around. (L46)
- **Erase at the boundary where large code serves many value types, not at the kernels.** A trait laid over a type the whole ecosystem specializes on moves every caller (`IO`: GT-10, E-330, E-333). (L93)
- **A stored value offers every capability its type has, to whoever asks.** Seeing it through the one trait it was stored under blocked legends, inspectors and pooled columns alike. (L77)
- **A guarantee has a payer.** "A membership invalidates nothing" was paid by plain code's inference at every call a later membership could change (GT-1). Ask who pays before adopting a guarantee. (L91)
- **A guarantee that rarely costs is cheap to offer:** if pirates never win, strict mode never raises. (L106)
- **What a design fixes at a declaration, it defends by refusals that depend on load order.** A fact that a later definition invalidates composes. (L2)
- **Running library code inside inference to fix a fact is a deep hole** (locks, worlds, edge records, load order). Make the fact a relation the type system knows. (L73)
- **A closed build compiles plainly.** What traits add to compiling ahead is a list of what an erased value can be (GT-15). (L107)
- **A guard against a later membership is a session's rule; a closed build must not inherit it.** `hasmethod`'s negative stopped folding at types that name a set, in builds too, where nothing joins later; a callback program's build then kept `hasmethod` at arguments typed `Any`, at the branch of a member that fails the signature (E-565).
- **A declared result is a promise about the call, not a bound on an inlined body.** Julia's inliner typed the value that joins an inlined body's returns by the call's type, which plain Julia infers from the callee; at a split typed by a declared result, checked after the call, a binary and a session then returned a value outside the declared type, or a wrong value of it, with no check (compiler C-192, C-193; E-614). The invariant it broke, a φ's type holds every value it joins, is checked in any code by a tool (`experiments/implementation/c192/scan/`, E-615).
- **Associated types in first-order form only.** Symbolic reasoning about them is where other languages paid ([other languages](other-languages.md)). (L108)
- **Ownership makes a call stable only where the callee's code is compiled by facts.** Closing Base's internals in the product setting gave the library's code edges into Base's plain code at abstract signatures, and took 42 of its 350 instances out of the deep class (gate `n36_library_deep`, E-553); so an owner-only callee compiled plainly makes no call a fact ([facts §3](../reference/facts.md#3-fact-signatures)).

## 2. Simplifying a design

- **State the goals and the lessons, withhold the mechanisms, and let independent designers start from the brief.** Three designs arrived at one core, the facts rule. (L100)
- **Try the named precedent as the design first.** Its known failure comes with the name. (L37, L40)
- **A mechanism that exists because of where the prototype had to live is not the design.** Classify each: needed, imitating the platform, working around the vehicle, left over. (L14, L23)
- **A concept no port uses is found by `grep` and is a candidate to remove.** (L13)
- **A spelling with five readings is a finding about the design.** (L51)
- **An idea dropped for want of a rule returns when the rule exists;** a mechanism rejected for stated reasons returns when each reason is answered by name. (L6, L47)
- **Before a large change, review what it trades against what was achieved,** goal by goal, with the experiment that measures each loss. (L84)

## 3. Speed

- **A slowdown chased at one case does not hold.** Speed gates with numbers drew the work into patches. The claim that lasts is no regression where types are known ([the goals](../goals.md), G-2). (L92)
- **Where a rule of the design lets the compiler do less, it does:** a membership test decided with an edge, a box that needs no heap, a check read from an instance that exists.
- **Under the facts rule the cost sits in a few shapes of code:** containers of `Any`, abstract elements with one result type, calls at abstract types whose result is then `Any`. Each has a rewrite or a rule ([the porting guideline](../intro/porting.md)). (L4, L43, L102)
- **Profile before judging a design by a first number.** A tenfold loss was one conservative path taken for the normal case (E-290). (L90)
- **A closure that captures a type value is compiled again for every value.** In the package check's code that runs at each call it meets, such closures were the check's added cost after the numeric tier: a side-by-side profile and a tree profile found compiling below one line, and a tool counted 1,977 instances in one check (E-591; `experiments/tools/closure_types/`).

- **A rule that lets the top level leave a walk out rests on the walks below it; it cannot leave those out too.** A pattern bounded by an image's set is left out at the top level because the members' walks and their derived patterns cover its instances; leaving the derived walks out as well lost older code at `Compiled{M}` (W-192 FT-A1, probe P8, E-593).
- **"Held already" asked at a pattern quantifies over the old values of its variables, which a membership grows.** The pattern `B{Z} where Z<:S` was under `S` before `Int` joined `S`; `B{Int}` was not (W-192 FT-A1, the corpus's row W2).

## 4. Images and workloads

- **A membership's declaration puts code into an image that a workload would have to name** (E-375).
- **A cache recurs only where its keys recur.** Compilation is keyed on the library, on the user's model or data, or on the call's shape. Keep the user's types out of a library's keys; normalize at the entry. (L65)
- **Measure what a mechanism would hold before building it.** On the sessions measured, a cache across sessions had no library code left to hold; the images held it (E-372). (L98)
- **Once compiled code is kept, the load is what remains,** and it follows the dependency tree and Julia's validation of edges. (L67)
- **Say what is trait-specific and what is packaging.** Lean trees, loading stubs, normalization and erasure of the user's function are open to plain code. (L68)
- **A process's state decided while an image is written is kept in the image.** The store's switch, decided in Julia's own build where it is off, came back off in every session until `init` reset it (E-555, W-178); state that depends on the session is set at the session's start, never at first use in code an image holds.
- **Code the runtime calls at each load is compiled at each load unless the library's image holds it.** A new load callback needs its precompile statement, and a closure that captures a type is compiled once per type: rule 17's and rule 19's callbacks failed the gate that bounds what a load compiles (`n75_load_compiles`, W-192 FT-5) until both were fixed.
- **A store of learned lists pays where images cannot hold the session's types.** A REPL session over upstream packages under `all` took 2.9–3.1 s once its lists were compiled, against 8.4 s (E-555).

## 5. The ports

- **The first step carries most of the gain:** the package compiled by facts as it is (E-392). The control set up to falsify a port carried the strongest result. (L5)
- **The change that pays is where a user's types enter a library's types.** Erase there, and everything above keeps its type (the NetworkDynamics port). (L53)
- **The parameters in the outermost layer only;** inside, the right-hand side partially evaluated. (L66)
- **The key holds what the hot code must know and no more:** the cell type, not the column's container; the numerical key, not the user's model. (L78)
- **Closed sets are types; open sets are traits.** A port that says what it leaves plain is shorter and more honest. (L59, L79)
- **The first trait of a port is an interface the ecosystem already has informally.** (L49, L58)
- **A port's silent hazards are found by a tool, not by a failure:** a type computation that Base folds for plain code, constant propagation into a `getproperty` switch. Run the dispatch profiler after the first step. (L54, L55, L103)
- **An annotation that fixes a time hides a cause.** Run the fully typed report first; declare the callee's result before asserting at the call. (L76)
- **A port never bends the design at the case; it records where the design pushed back.** And a port's change that follows a rule of the references is the port following the design, not a workaround. (L56, L94)
- **Upstream's own suites, run unchanged, are the bar of a port.** (L8)
- **A session's suites cannot see what a build compiles differently.** A plain call at a value known only by its trait is per type in a session and once at the trait in a trimmed build; the wrapper carries the member's own code into both. A change of how code erases is checked by a trimmed build (E-506, E-507, E-508).
- **The casts gave a session nothing the box, the wrapper and the forwarder do not give.** Their machinery left Julia with every suite and session as before (E-504, E-505, E-506).
- **Each ecosystem was ported once, by the design's author.** A porting rule needs a second port. (L49)
- **A library compiled by facts keeps its own hooks safe from unrelated loads only where it calls Base's generic code at values typed `Any` from its own code, or through a run-time site by intent.** The same call inside Base's plain code commits, and puts every caller outside the deep class: a dependency's `promote_rule` ended 15 of the library's instances at each port's load. (E-531)

## 6. Claims and measuring

- **The registry row comes before the run,** with the result that would change the design. When the outcome takes the other branch, the plan changes. (L10, L72)
- **Measure the case the claim is about, with the control that isolates the cause.** No fitted workload; like with like; the build on every number. (L9, L29)
- **A baseline is plain Julia or Python.** A comparison with an earlier iteration is a regression control.
- **Say which tier a guarantee is,** theorem or measurement, and name the exceptions of "never". (L18)
- **A claim of "the same as plain Julia" is checked by a redefinition, in both modes.** (L27)
- **A number says whether it measures interop or idiomatic trait code.** (L44)
- **A first-call time is compilation plus run time.** Time the step again in the same session. (L105)
- **A harness proves its images valid.** One depot per setting; no cache measured on the session that recorded it. (L71)
- **A deviation without an expected-failure check is a claim nobody re-verifies.** (L45)
- **A build that stops is first a question about the procedure.** Three trimmed builds stopped after a rebuild of Julia because no package image was valid, not because of a change of the design; the control at the tag stopped the same way (E-509).
- **A cost measured beside a rule is not the rule's until a profile says where the time goes.** A plain package's load a tenth slower was recorded as the price of dispatch edges at the call's own signature, with two guessed causes; the profile showed a third, a duplicate check over boxed pairs, and the fix left the rule and removed the cost. (E-534)
- **A check's cost at a load can be the checker's own code, not the checks.** Strict mode added 17 % to a load whose every checked call its kept instance answered; the profile showed strict mode's own load path compiled again at each load, and compiling it into the library's image left 0.5 %. (E-558)
- **A tuple that holds a function is typed by that function.** A library's load path that deduped operations in a `Set` of such tuples compiled the `Set`'s methods again for each operation at each load, 0.45 s of the trait forks' imports, though its own code was in its image; a trace of what a load compiles finds the pattern, and gate n75 keeps a load at a handful of compiles (E-564).
- **A check that the gates do not make is made by hand after every merge, or it is lost.** The library's hooks were made run-time sites and the gates, the suites and the examples passed; the trimmed programs, which only the round built, had one unresolved call for two merges. (E-538) Gate `n74_programs_fully_typed` makes it now: each demonstrator's program's session check (E-565).
- **Gates pin the cases their author thought of; a generator finds the rest.** Three holes found by chance led to a tool that crosses every question about a set with every position a set takes in a type and every change of the world: 8,975 mismatches from eight patterns on a head whose 77 gates passed. (E-542)

## 7. The record

- **Every kind of fact has one home.** A status copied into four documents disagreed within days. (L20, L34)
- **A reference drifts back into a build log unless the status line's shape forbids it.** (L33)
- **Cite code by name, never by line.** (L64)
- **A finding gets an ID and a home the day it is made.** (L11)

## 8. The method

- **A race is found by a trace of the window, not by a fix from a reading.** Three fixes of gate n70's race, each from a plausible reading, changed nothing; a trace of one failing run showed the code that ran was an instance no cache held (W-192, C-179, `experiments/implementation/ft6b/README.md`).
- **What a check ends is the code that rests on it, not an instance's cached code.** Inference on two threads makes two CodeInstances of one instance, and only one is cached; a closure inlined through the other (C-179).
- **A hook that runs Julia code runs only where the runtime may wait.** Draining the compile queue at the end of a generator's inference ran a member's check where reflection is refused, and kept its failure (gate n84, compiler §10.4).
- **A check that fails because of where it ran is no answer; run it as inference runs.** Skipping the hook inside a generator's expansion left the generator's own dispatch to keep such a failure and its compiled code to run unchecked; lifting the callback's restriction for the hook's call closes both (gate n92; the Opus review of GT-40, C-179, 275 and 278).
- **Another package's method unsettles a call by the count of methods, not by its result.** A method that only adds a branch leaves the call the rest of a split, no fault (rule 15); past inference's limit the call at an abstract type stays dynamic and a build refuses it (gate n95).

- **A guarantee that rests on a library's `__init__` holds only where Julia runs it.** A process that writes an output that is not incremental runs no module's `__init__`; the library's call in its own body ran only where it loaded from its source, and every build loaded it from its image, so builds checked no member (E-633, E-634; open issue 312).
- **A set whose contract has a form of its own must be read on every path to a check.** The library read `Equatable`'s contract, its declared signatures, only at `@implement`; the first use of Base's own `Rational` and `Complex` refused them, and a trait under `Equatable` was not checked against it. A tool over every declared membership found every instance (E-640; open issue 314).

- **A worklist whose items each start an inference escapes inference's limit on a recursion; bound it as inference does.** The build's queue counted a measure it assumed grows (depth), and a recursion that grows a tuple's length kept it; the member queue and Julia's queue of function values have no bound but each item once (W-194, open issues 302, 305, 306; E-619, E-622). A member the bound leaves needs no new check: it is checked where traits §5.10 checks a member anyway, at its first use when the program runs (W-196, E-626).

- **Evidence before the build.** Unification passed its first gate on quick runs of minutes. (L85)
- **A timing that varies by build is measured over several builds.** Method matching's time follows the method cache's hash collisions, and a type's hash mixes its module's build id: three builds of one source gave 198, 208 and 235 ns (E-546).
- **A merge runs every check its change concerns.** The audit's merges into `next` skipped the static check of GC roots and brought four findings (inventory row 209).
- **A plan, a hostile review, the review's changes, then the build.** (L96)
- **A rule about when code may run names every point where code becomes callable.** "Code resting on a pending check waits" failed at three points in turn: the end of inference, the JIT's lazy entry and the entry of an instance that returns a constant, which is callable as soon as it is inferred. Each was found by a trace, not by reading. (compiler §10.4; gate n70)
- **A runtime change that keeps a Julia object in a C global roots it, and the merge runs the static check.** An unrooted array of tasks made a single-threaded gate fail half its runs with `OutOfMemoryError`; gdb at `ijl_throw` found it in one run.
- **Bookkeeping made during inference belongs to the code that holds its result.** Keeping a closed check's code between its rounds lost the members of a split met in a constant's inference, whose result only its caller's code holds; the fix notes that caller too (E-562, inventory row 246).
- **A cache is keyed by what stays the same across the edit it should survive.** The kept check keyed by the entry's method instance was made anew at each edit of the entry; keyed by its signature, an edit infers 218 of 6,812 instances again (E-562).
- **A design's claim about Julia's internals is checked against the code by a second reader.** (L86)
- **Sort every open question into bins by what it blocks.** "Conceptually complete" then has a definition. (L99)
- **Record a tension between the goals; do not resolve it at the case.** The synthesis reads them together.
- **What the facts build finds wrong in plain Julia goes upstream as an improvement to plain Julia.** (L31)
- **A check's state belongs to the task that checks, in every table that keeps it.** The runtime kept it per task; the library's table kept one mark for all tasks, and two threads checking one member read each other as a recursion (W-192 FT-6d, gate n98).
- **Where the code departs from a rule the reference already states, the departure is fixed, not read as the rule.** The member hook ran under the typeinf lock though compiler §10.4 said no lock is held; gate n95's refusal was C-180's, not the design's (W-192, [the review of FT-6c's choices](../reviews/2026-12-11-ft6c-choices.md)).
- **An entry a cache keeps for one shape of key is dropped by the same shape.** Inference's own method matching cached an entry for a call at a dispatch tuple, and a failed member check dropped entries only at a concrete type, so a constructor's call kept its entry and dispatch never raised the failure (stage w316, open issue 316, E-671).
- **A claim that inference folds something needs a probe.** The amendment that made `_declared_fields` foldable code rested on a review's "verified" without one; at a set given as a constant the compiler evaluates nothing, by a guard that is right (W-192, [the review of FT-2's findings](../reviews/2026-12-09-ft2-findings.md)).
