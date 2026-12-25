# The architecture review (E-991, the judge)

An independent review of the prototype: julia `next` f62ad2edb9, TraitWorld 1a8859d, plain Julia v1.13.2 beside them. I built none of it. My own list of suspects was written and committed first (`experiments/implementation/arch-judge/suspects.md`, 5f63df30), before I opened the plan of 2026-12-24, the session notes or the findings list. The dossier is `experiments/implementation/arch/DOSSIER.md`.

**How to read the marks.** **[V]** I verified it, in code (the place is given) or by a run (the log is in `experiments/implementation/arch-judge/probes/logs/`). **[M]** Another stage measured it; I cite its log and did not run it again. **[R]** Reasoned, not verified.

**Work in progress.** No branch at work builds on a choice I think wrong. Nothing needs to stop. Three notes:
- `mem` and `keep`: on the right path (proposal 5). Do not expect time from a more exact note alone: a probe of mine ends 27 % fewer instances per round and saves no time **[V]**.
- `drops`: before another form of record is added, run its random test once with the membership walk's invalidation switched off (proposal 7). It takes minutes and says whether two records hold one fact.
- `whole` and `ode` move packages under the check at the bound. That is the direction I recommend. Watch one number: the rules a new package costs the engine (`ode`: 17). If the next numeric package costs as many, proposal 6 is due.

---

## 1. The judgement

**Is the architecture right as a whole? The core is right. The middle carries two architectures where the owner has already chosen one.**

What is right, and cheap for what it buys:
- **The facts rule and the policy per method.** 1,579 lines **[M dossier §1.0]**. It is the reason a load ends almost nothing. I found no smaller form.
- **Declared results at operations.** At such a call the type and the effects of the caller do not depend on who the members are **[V `abstractinterpretation.jl`:1958–2005]**. Everything good downstream follows from this: a box's code is the same for every member, a caller is not inferred again when a member joins, a check at the bound is possible.
- **Memberships are declared**, as in Rust and Swift.

What is not settled is one question, answered twice: *is this code right for every member?*
- **Generation I: instantiate and see.** Infer the code at a made-up type (a stand-in), at each member as it shows up (the member check at first use), or at all members found so far and again when one more is found (the rounds).
- **Generation II: declare and check at the bound.** Every call at a value known by its trait is read from a declaration. The code is checked once.

The owner decided for II (2026-12-23: "The check at the bound stays"; "Fully typed is a property of the package"). I agree, and Rust is the precedent: "When type checking and borrow checking a generic item, the bounds can be used to determine that a trait is implemented for a type" ([the Rust reference](https://doc.rust-lang.org/reference/trait-bounds.html)); nothing is checked again at an instance. But generation I is still built, on by default, and it is where the weight and the findings are.

**The three mechanisms that carry the most weight for the least gain:**

1. **The member check at first use**, with its queue, waits and reach: 2,322 lines in Julia, 47 findings **[M dossier §1.0]**, an extra lookup at a dispatch miss **[V `gf.c`:11050]** and a test per match in every frame of inference **[V `abstractinterpretation.jl`:2104]**. It buys an earlier error for families and abstract members. It does not carry soundness: an operation's result is asserted where it returns, and a member not yet checked is already trusted **[V the comment at :1962; R for the whole claim]**.
2. **The rounds of a check and a build**: 2,125 lines, 24 findings. 38 % of the first check **[M `mem` README §6]**; in the target's build two rounds that find no member are 5.8 of 14.1 s **[M the same]**; a plain program of 16 modules is inferred and optimized in 7.1 s against 1.2 s in plain Julia **[M `ftb`, dossier §4.4]**. My probes show what keeps them alive: not the operations, but **calls outside a contract at a value known by its trait**, whose type is the join over the members: 109 of the 159 instances that read members in the target's check **[V `logs/rounds-kinds.log`, `logs/rounds-narrow.log`]**.
3. **The second check engine and the second record of a verdict**: the present check with its stand-ins (6,127 lines in the library, on by default) beside the bounds engine (6,689 lines, off by default); the record of calls (1,885 lines in Julia, read by no verdict) beside the verifier (921).

A fourth I could not judge to the end: **the negatives** (absences, dropped methods, the walk at a membership). Sets in the type system, memberships, method order and absences are 12,035 lines, 43 % of the difference to Julia, with 102 findings. Most of that weight follows from one choice that I think is right for the goals: a set is a type, and "S is not an X" can change. Section 5 says what would decide whether its record can be smaller.

**If I began again:**
- One check, at the bound, from the start. In fully typed code a call at a value known by its trait is read from a declaration, never from the callee's body. No stand-ins. No check at first use: a family is checked once, as Rust checks `impl<T: B> Tr for S<T>` once.
- A closed build that collects, as Rust's does: "Starting from the roots, find uses … until no more new nodes are found" ([rustc's collector](https://doc.rust-lang.org/nightly/nightly-rustc/rustc_monomorphize/collector/index.html)). A member found later adds its methods to the work list. It changes no caller's type, so no caller is inferred again.
- A census of the shapes a set takes in signatures and fields before sets were built into subtyping in every shape.

**How much can still be had by small steps: nearly all of it.** Nothing here needs a new start. The steps are deletions that become possible in a fixed order (section 2, proposals 2, 3, 5), and the stages at work already move that way. The risk is the opposite one: that generation I keeps being repaired. 47 + 24 findings were spent on mechanisms 1 and 2.

**The largest gain for the target session is not in the design at all.** 0.60 s of its 3.37 s after the start is the prompt compiling its own hand-over for each new type of result; upstream repaired it in October **[V `logs/session-boxed.log`]**. Proposal 1.

---

## 2. Proposals, ranked

Ranked by what is gained for what is risked. 1 and 4 are measured; 2, 3, 5 are the design's own direction made explicit; 6 and 7 are questions with a cheap test.

### 1. Julia proper: the prompt hands a result over in one type (upstream's PR 64004)

- **What.** `REPL.print_response` hands the display call to the backend as a closure that captures the value. The closure's type has the value's type in it, so each new type of result compiles `put!(::Channel{Any}, ::Tuple{closure{T},Int})`, two `indexed_iterate` and the closure's call **[V `logs/repl-inputs.log`; `stdlib/REPL/src/REPL.jl`:621–665, 1183]**. Finding 940 named it. Upstream merged the repair on 2026-10-21: the value goes into a `Ref{Any}` ([PR 64004](https://github.com/JuliaLang/julia/pull/64004), in 1.14). v1.13.2 does not have it.
- **What it saves, measured.**
  - Plain v1.13.2: 44 ms for each new type of result (a function defined: 48 → 4 ms) **[V `logs/repl-control.log`, `logs/repl-boxed.log`]**.
  - The target session on `next`, three runs each, by turns: the inputs after the start take 3.37 s against 2.77 s, 0.60 s or 18 % less; 180 against 143 instances compiled; each input that defines a function 48 → 7 ms; same output, no error **[V `logs/session-boxed.log`]**. The proxy was a six-line patch laid in at the start (`experiments/implementation/arch-judge/probes/repl-boxed-patch.jl`); a built fix also saves the 0.16 s the patch itself costs at the start.
- **What changes for users.** Nothing but time. Plain code keeps its meaning.
- **Julia proper.** It stands without traits. Upstream has it; carrying it costs nothing after 1.14. Take upstream's commit, not my patch.
- **What would show it wrong.** Already run. It would have been wrong had the session fallen by less than 0.4 s.
- **Cost.** An hour. It makes nothing harder. It changes the session's baseline: measure plain Julia with the same commit, or the comparison flatters us.

### 2. A family is checked once, at its bound; the member check at first use goes

- **What.** `@implement X AbstractVector{T} where {T}` declares a membership for types that do not exist yet. Today each concrete type under it is checked when it is first used: a hook in inference, a queue outside inference, waits, leases, a state `MEMBER_ENDED`, a lookup before a dispatch miss (compiler §10.4, traits §5.10). That is a C++ template's way. The proposal: the methods that serve the trait for the family are checked once, at the declaration, with `T` at its bound, by the engine and the declared signatures. Where they cannot be checked (plain code), the membership is an assumption in the owner's sense: listed, and checked when it runs, by the assertion of the operation's result that exists today.
- **What goes.** `member_check_answer` and its call in every frame (`abstractinterpretation.jl`:81, 2104), `jl_member_note_use`, the queue and `jl_member_queue_drain`, `member_hook_at_dispatch` (`gf.c`:10497, 11050), the waits and leases, the reach bits: up to 2,322 lines in Julia and the hook's half of the library's 1,825. The whole class of 47 findings (order of first use, a wait inside inference, an interrupt during a check, a check ended while code rests on it) cannot occur: there is no first use.
- **What it saves in time.** Not measured. The hook's test runs per match in every native frame; I did not profile it.
- **What changes for users: a question for the owner.** Today a wrong member of a family is reported at its first use, with the member's name, before the call runs. After: a fully typed family cannot be wrong for any member (better, and earlier); a plain family's wrong member is reported when the operation returns the wrong type (later, at run time, and only on the path that runs). Who is affected: authors of families over plain code.
- **What would show it wrong.**
  - *Soundness rests on the hook after all.* Proxy: make the hook answer "passed" for every member of a pattern (one line), run the gates and the library's tests. About 20 minutes on a node. A test that then returns a wrong value or crashes refutes the proposal. A test that only misses the first-use error is the user-visible change, and its count sizes the question for the owner.
  - *The engine cannot check families.* Proxy: with the engine on, the share of the family memberships of BaseTraits and the five ports that pass at the bound. Above 90 %: go. Below half: not yet.
- **Cost.** Depends on the engine being on (proposal 3). Then mostly deletion. It makes one thing harder: a family over plain code gets a weaker promise.
- **Recorded reasons respected.** Alternatives §2 rejects the check *inside* inference and ending the instance's code at a failure. This is neither: it removes the check per instance.

### 3. One check engine, one record of a verdict: an order of deletion

- **What.** The owner decided that the check at the bound stays. The present check answers the same question at stand-ins and is what users have. Two engines disagree by construction (T-203 to T-248, 584). The proposal is an order, not a new mechanism:
  1. the list "Before the bounds engine is switched on" (findings §4) is the only work on checks until it is empty;
  2. the engine becomes the default;
  3. `standin.jl` (1,689 lines), the narrowing and the package half of `fullytyped`/`package`/`composing` are deleted in the same stage, not kept as a fallback;
  4. the record of calls either carries the verdict at the next freeze or is removed. It has been "Planned" beside the verifier, and its own code is compiled in each first check (`record_pending_meta!`, 34 + 31 ms **[V `logs/check-trace.log`]**).
- **What it saves.** Several thousand lines of the library; 1,885 or 921 lines in Julia; every finding of the kind "the two engines differ"; the stage time spent keeping two engines in step.
- **What changes for users.** Verdicts at the known differences flip to the engine's. Precompilation with the engine costs +19 to +111 % and images up to 3.4 times **[M dossier §4.5]**: that is the price of the decision already taken, and it is the engine's open work, not a reason to keep two.
- **What would show it wrong.** The engine's cost cannot be brought down. Proxy: profile one port's precompilation with the engine on (minutes; the dossier names the missing profile, §7). If more than half is the engine's own code compiled or re-run per entry, it can be cut; if it is inference proper, it is the price.
- **Cost.** The switch list's. Nothing harder afterwards.

### 4. A build does not check again what was checked, and a program's module does not end the check's own code

- **What.** A trimmed build of a fully typed program of 16 modules takes 63.4 s, 37.7 s of it the modules' checks **[M `ftb/README.md`, `logs/prog16.trace`]**. Finding 615: each module is checked again, and each module's definitions end the check's own compiled code, so `_package_check_at_end` is compiled 16 times (11.4 s). Two rules:
  - a verdict travels with what it is about (a package's in its image, a session's in the kept check); the build reads it;
  - the library's check is code that the design's own claim should protect: a definition in a user's module must not end it. Find the rule that ends it (615 did not look), and compile the check under the policy that keeps it.
- **What it saves.** Up to 37.7 of 63.4 s for such programs. The target (one `Main`, packages in images) gains little.
- **What changes for users.** Nothing.
- **What would show it wrong.** The check's code is ended for a reason the facts rule must allow (the module defines a method the check's code depends on by design). Proxy: `--trace-compile` and `SnoopCompile`-style invalidation logging of the 16-module build, minutes: which definition ends `_package_check_at_end`, through which edge. If it is a fact signature, the proposal stands. I did not check whether 615 still holds on `keep`.
- **Cost.** Small once the cause is known.

### 5. The rounds become a work list; a caller is inferred again only where its type can change

- **What.** Today each round ends every noted instance and every caller above it, whatever set grew (`closed_build_reinfer!`, `closed_invalidate_callers!` **[V `abstractinterpretation.jl`:1830–1846, `typeinfer.jl`:2261]**), then a last round makes "no member" a fact. The proposal has three parts, each a small step:
  1. *Per set:* an instance is inferred again only if a set it read has grown (`keep` has the note; `mem` §6 names it and did not measure it).
  2. *The last round* only where a split with no member was met, with the smallest count per set (`mem`'s `+nm` with the repair of 948).
  3. *Declared sites need no caller again.* At an operation with a declared result, a new member adds a target to infer and a branch to lay; the caller's type and effects stay. In a check, which uses no code, such a caller need not be touched at all.
- **What my probes found.** In the target's first check, 215 instances are noted; three later rounds end 182, 213 and 215 of them **[V `logs/rounds-kinds.log`]**.
  - Only 50 are noted solely at declared sites. 165 are noted at calls outside a contract with an argument typed by a set.
  - That note is wider than needed: noting only where the call goes on to read the members ends 131, 157 and 159, with the same verdict, the same four rounds and the same 213 types counted. **It saves no time: 5.6 to 5.7 s either way** **[V `logs/rounds-narrow.log`]**. So the time is in the instances that really read members and in what is above them.
  - So part 3 alone covers a third of the reading instances today. The rest are joins: `getindex` at a `Column`, a constructor that binds a parameter from a value known by its trait, a wrapper `Compiled{<:X}`.
- **What it saves.** Bounds, measured by others: at most 2.4 of 6.36 s of the first check on `next`, 0.64 of 2.0 s on `keep`; in the target's build at most 5.8 of 14.1 s. The `kept` README says a caller cut-off "was measured at about 0.12 s", and does not say of what. Parts 1 and 2 are not measured.
- **What changes for users.** Nothing, if right. A build's code may lay a split in another order.
- **What would show it wrong.**
  - Part 1: `keep`'s notes, used to end only what read a grown set, in `mem`'s harness (`rounds.sh`), three runs by turns, 10 minutes. Refuted if the later rounds fall by less than a third, or if `late1` or a probe of `kept-probes` gives a wrong binary.
  - Part 3: with the engine on and the three packages of `whole` checked, run `experiments/implementation/arch-judge/probes/rounds-kinds.jl` again. If instances noted at a join are still more than a quarter, the joins are a property of programs, not of unported packages, and the rounds stay as they are.
- **Cost.** Parts 1 and 2 are `mem`'s part 2 plus a test per set. Part 3 needs split laying apart from inference in a build; it is the largest step here and waits for the count.
- **Recorded reasons respected.** `live` (−9 %) is not this: it counts a member earlier, and still infers everything noted again.

### 6. In fully typed code, a call at a variable's type is read from declarations only: a question, with a count

- **What.** The engine is Julia's inference, overloaded. Inference answers "what does this code do at these types". The check asks "does this code hold for every type under the bound". Each of the engine's rules converts one question into the other at one construct; `ode` added 17, all about reading a value again that is known by its trait: at its box, at a stand-in, as "some member" (`ode` README, "What this library shows"). The engine has 171 findings, the most of any part **[M dossier §1.0]**. Rust and Swift ask the second question directly and never read a callee's body for it. The proposal: where the types do not settle a call in checked code, the answer comes from a declaration (an operation, a declared function, a struct's stated bound), or the entry is refused with "declare it". The engine never descends into a body at a box or a stand-in. One reading is left: a variable is a type of its own under its bound.
- **What it saves.** Unknown until counted. If right: stand-ins inside the engine, the member reading, and the rules that exist to make a descended body's answer safe.
- **What changes for users: a question for the owner.** More declarations in fully typed packages: each helper called at a trait-typed value needs a signature. It is also what "another fully typed package does not change it" asks for: a callee's body in another package can change; its declaration is the contract.
- **What would show it wrong.** The count. Over the checked entries of the five packages with the engine on, class each call in checked code: settled by types; read from a declaration; descended at a box or stand-in. An hour to instrument, minutes to run. If the third class is above about a tenth of the calls, or mostly Base's undeclared functions, the rule costs authors too much and the proposal falls.
- **Cost.** Not judged. I did not read `bounds.jl`.

### 7. One record of a negative: two cheap tests before any design

- **What.** A lookup at a call that names a set records what it dropped; a fold records an absence edge; a membership also walks the methods at the member and ends what it meets (`membership_dispatch_walk_core`, 406 lines). Compiler §4.8 lists the forms. Finding 561 judged it "right as a rule, wrong as an architecture with each caller responsible". `drops` measures on random programs 69,593 codes ended whose lookup finds the same methods against 2,459 whose lookup changed, and 35 stale answers **[M `drops` README]**.
- **The proposal** is the test, not yet a design:
  1. `drops`' random test with the walk's invalidation off. If the stale answers stay at the base's number, the edges alone carry the guarantee and the walk only needs to lower dispatch caches. If they rise, list which form the edges lack: that list is the record's real specification.
  2. A count over real loads (`drops`' `lost.sh`): how many memberships declared at a load join a type and a set that both existed before the declaring package (an extension, the prompt, a pirate). By the ownership rule every other membership has a new type or a new set, and no earlier code asked about it. If such late pairs are near zero outside extensions, one coarse record per set ("no membership of an older type since") can replace the pair-wise ones, at no cost in practice.
- **What would show it wrong.** Test 1 rising much; test 2 finding late pairs in ordinary loads.
- **Cost.** Minutes each; `drops` has the harness.

### 8. A rule for the compiler's and the library's own code: no closure captures a type

- **What.** The first check compiles 121 instances in 1.18 s of its 6.3 s. The five largest, 445 ms, are one closure of the compiler compiled once per set type because it captures a type (`handle1` with `closed_bound`) **[V `logs/check-trace.log`]**. `keep` repaired that one (a `RefValue{Any}`). Others of the same kind remain in the list (`closed_callable_split`'s, `closed_choose`'s). The pattern is Julia's (proposal 1 is the same pattern in the REPL).
- **The proposal.** A gate: `--trace-compile` during the first check of a fixed program after a warm image; any line that names `Compiler.` or `TraitWorld` fails it. It turns 797 and 798 from two repairs into a rule.
- **What would show it wrong.** Nothing; it is a guard. It costs one gate of seconds.

---

## 3. The plan's first questions

**(a) Can a call's answer be made independent of the way inference came to it?** For fully typed code, yes **[R]**: where recursion is limited by definitions alone (the 164 lines the design has), an answer is a function of the instance, the world and the members read. Then a kept answer needs no test for a hidden recursion. For plain code, no: v1.13.2's limiter reads the frames above, upstream's issue 45388 has been open since 2022, and plain code must keep its answers. So the rule should be about what is kept: an answer whose inference met Julia's limiter anywhere below is not kept. Whether the limiter leaves a mark that is cheap to read I did not verify. Finding 954 says the dependence exists on `next` without `keep`; it is Julia's.

**(b) One place for what an answer rests on?** Yes **[R]**: the code instance's edges. Julia already validates them in one function at a load. Each of the four notes should be an edge of a kind of its own (a set read with its count, an absence, a kept check's read, a limit met), with one validator. A note held beside the answer in a table is what 952 lost.

**(c) Members without rounds; and only what read a grown set?** Not without iteration: which members exist depends on which code is reached, and the reverse. Rust iterates too. Without *rounds*, yes: proposal 5. Inferring again only what read a grown set is sound in principle and `keep` has the note. My probe warns about the gain: a narrower note alone saved nothing.

**(d) What does each of the check, the session and the build infer that another has?** The check infers under an owner of its own, so nothing of the session's is reused: 719 instances of the program on `keep` **[M]**. On `next` 215 instances are noted as reading a set **[V]**; for the rest, about two thirds, the closed rules may give the session's answer, and those could be taken from the session's cache. Proxy: compare type and effects of the two caches' entries for instances without a note; worth building only if above 95 % are equal. The build is another process and infers all again; that is by design (other settings, alternatives §7), and the quick build is the answer to it. What should not be repeated is the *checks*: proposal 4.

**(e) What goes when one engine is left?** Proposal 3: the stand-ins, the narrowing, the package half of the present check. With proposal 2 also the member check at first use.

**(f) One reading with fewer rules?** I think the question is right and the answer is in what is read, not how: proposal 6. I could not judge it without the count.

**(g) Two traits that state one operation (926).** In Rust and Swift an operation belongs to one trait; a second trait names the first as a supertrait and states only its own. The same here **[R]**: `StateNumber` requires `FloatLike`'s arithmetic; it does not state `+` again, so no tie exists to write. `ode` proposed it. It changes what authors write: a question for the owner. I did not read how a contract's entry becomes a method, so I cannot say what it costs.

**(h) What does code record of what it did not find; can it be of one kind?** Proposal 7. I could not show one kind. The question may be slightly wrong: the forms differ because the *consumers* differ (a fold, a lookup, a store, the optimizer). One *producer* is the better aim: the lookup and the meet record, and no caller can forget. 561's audit says the same.

**Julia proper.**
- *Recursion judged by the frames above:* the root change is the design's own (by definitions). Upstreamable only as an option: it changes plain code's inferred types. Upstream: 48059 unmerged, 64116 merged for 1.14.
- *Caches per owner:* see (d).
- *Images hold what a workload ran:* the prompt's hand-over was one such gap and is closed by proposal 1. 143 of the session's 183 instances are functions of Base, Core and REPL; 60 of those are the prompt's hand-over, and 89 are at Julia's own types, which an image could hold **[M `whole/logs/session/stage-on-compiled.tsv`, counted by me]**.
- *Invalidation by edges, the caller ends though the answer is equal:* leave (section 4).
- *The compiler's own code compiled in a session:* proposal 8.
- *Where a session's time goes:* LLVM, 46.5 % **[M]**. A trivial function costs 2.06 ms to compile, on plain Julia and on `next` alike; the session's mean is near 10 ms an instance **[V `logs/jit.log`]**. So most of it grows with the code, and the lever is fewer instances or a cheaper first tier (upstream's draft 61888), not the JIT's fixed cost.

---

## 4. Looked at, and would leave

- **The facts rule, the policy per method, the G2 bit.** Right and small. One instance per policy doubles some code; the alternative (the policy as package code) was tried and is worse.
- **Declared results, asserted at the return.** This is what makes everything else cheap.
- **The absence edge as a lookup of `implements`.** It reuses Julia's own invalidation and its validation at a load. Whatever proposal 7 finds, this form stays.
- **The split of four, then a table** in a session. 5.56, 9.14 and 18.4 ns **[M E-443]** are a sound ladder. I suspected two shapes of split (session and build) as needless; the build's full split is what a closed world is for.
- **The session store.** Decided, built, and the measured alternative (workloads off) was worse.
- **The JIT's plumbing.** Each compile builds a new pass manager and context **[V `src/jitlayers.cpp`:1604–1634]**; in a profile of trivial compiles its set-up is about 12 % of the cycles **[V `logs/jitprof.log`]**. That is about 0.25 ms of 2 ms an instance, perhaps 2 % of a session's LLVM time. Upstream moves here (61255). Not ours to carry.
- **Validation of every edge at each load** (0.21 s of the session). The rejected alternative (remember it for an unchanged environment) stands rejected for its reason.
- **Early cut-off at invalidation** (the code slot). Rejected with a measurement; I have none better.
- **"Storing functions compiled per type of the stored value"** (`put!` at a `Channel{Any}`, `setindex!` at a `Dict` with a union): I suspected a pattern worth a rule in Julia. After proposal 1 the target session has two such instances left. Not worth a rule.

## 5. What I could not judge, and what it would take

- **Whether the negatives' record can be one kind.** The two tests of proposal 7.
- **Whether sets must be types in every shape** (inside invariant parameters, unions, intersections of two instances of one set). A census of the shapes sets take in the signatures, fields and type parameters of the five ports and the library, by reflection over the loaded modules; an hour. If three shapes cover all uses, the others can be refused and their code in `subtype.c` (which grew by 1,773 lines) reviewed for removal. I wrote this suspect down first and did not get to it.
- **The engine from inside.** I read its findings and `ode`'s rules, not `bounds.jl`. Proposal 6 rests on reasoning.
- **Why hello builds in 11.3 s on `next` against 5.7 s plain** **[M dossier §4.4]**. A program with no trait pays it. A profile of that one build would show the closed build's fixed price; I expect rounds over `Exception`, `IO` and `Callable` by use.
- **Whether finding 615 holds on `keep`.** Proposal 4's size depends on it.
- **The share of LLVM's time that is optimization** on the target session; the dossier lacks it too.
- **Time saved by proposal 2.** It needs a profile of inference with the hook's test in view.
- **Threads.** Nothing here was looked at with more than one.

## 6. On the owner's decisions

I think none of the decisions of the dossier's §6.2 wrong. One follows further than the code has gone: "the check at the bound stays" implies that the checks at an instance go (proposals 2, 3, 6).

## 7. Findings that must not be lost

Not written to `writeup/`; for the main session to record.

- **975.** v1.13.2's prompt costs about 45 ms for each new type of result; upstream's PR 64004 (merged 2026-10-21, in 1.14) repairs it. On the target session, measured: 3.37 → 2.77 s after the start, 180 → 143 instances. It settles 940's estimate. `experiments/implementation/arch-judge/probes/logs/session-boxed.log`.
- **976.** A check's later rounds: 165 of 215 noted instances are noted at calls outside a contract with an argument typed by a set, 50 only at declared operations. A note only where members are read ends a quarter fewer instances and saves no time. `experiments/implementation/arch-judge/probes/logs/rounds-kinds.log`, `rounds-narrow.log`.
- **977.** The first check compiles 121 instances in 1.18 s; 23 name the compiler's types (0.60 s), of them five are one closure over a type (0.45 s; repaired on `keep`). Others of the kind remain. `experiments/implementation/arch-judge/probes/logs/check-trace.log`.
- **978.** One compile through the JIT costs 2.06 ms at least, on v1.13.2 and on `next`; a fresh pass manager per module is about 12 % of that. `experiments/implementation/arch-judge/probes/logs/jit.log`, `jitprof.log`.
- 979 is not used.

## 8. What was run

All through `tools-local/onnode.sh`, QoS standby, each a job of minutes, on 2026-12-25. Scripts and logs: `experiments/implementation/arch-judge/probes/` (its `README.md` says how to run each). Nothing outside `wt/judge-exp`, `wt/judge-tmp` and `wt/judge-depot` was written.

---

## Addendum, 2026-12-25: what the main session does with each proposal

Copied from `experiments/implementation/arch-judge/REVIEW.md` (c73168a7). I read the review, the logs of the prompt and of the rounds, and the code behind proposal 2. The judgement is adopted: one way to answer "is this code right for every member", the check at the bound, and the other way is deleted in steps.

| | Decision | Why, and what comes next |
|---|---|---|
| 1 | **Built first** | Measured, small, upstream's own repair. Upstream's commit is taken, and plain Julia is measured with it too |
| 2 | **Tested first, then a question for the user** | The code confirms that a result of an unchecked member is trusted and asserted (`abstractinterpretation.jl`:1960). The review does not speak of the `trusted` mark on the call's effects, which no assertion checks: the test looks at it too |
| 3 | **Adopted as the order of work on the checks** | After the stages at work are merged: the list before the switch, the engine as the default, the deletion in the same stage. No repair of the present check beyond what a merge needs |
| 4 | **Not taken up** | Its number (37.7 of 63.4 s) is older than stage `pkb`, which is in `unified` and repaired its second half (615, 651: the script of 16 modules 54.9 to 46.1 s, 0.96 s a module, 0.34 s with the engine). What is left is 654, on the list |
| 5 | Part 2 is in `mem` already (948). **Part 1: a proxy,** by `mem` once its rule stands. Part 3 waits for the engine | The probe of a narrower note saved nothing, so I expect little |
| 6 | **Counted first, then a question for the user** | It needs the engine over the five packages, so after `whole` and `ode` are merged |
| 7 | **Both tests given to `drops`,** whose harness it is | |
| 8 | **Adopted:** a gate, after `keep` is merged | |
| Shapes of sets (section 5) | **The census is made** beside the tests of 1 and 2 | 43 % of the difference to Julia rests on it |
| 926 | **Adopted by the user, 2026-12-25 ("Accept it"):** the second trait requires the first and does not state its operations again | A stage of its own after `ode` is merged; findings §3 |

**Proposal 2, its first test** (E-995, 2026-12-25; `experiments/implementation/firstuse/README.md`). The claim of section 1 that "an operation's result is asserted where it returns" holds only at a value known by its trait. At a known type the wrong result passes in silence. No crash, and no right program changes. The proposal stands with a rule before it (finding 1010); the second test, the share of families checked at the bound, is still to be made.
