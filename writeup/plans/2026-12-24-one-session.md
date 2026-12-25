# One session, from a CSV file to a binary

**Status:** adopted, 2026-12-24. It leads the work until it is met. The user: "Generally speaking a lot of my judgement on priorities might be out of date now. Feel free to use your own judgement. Overarching goal is to get to a convincing user experience on the prototype. For example: ila session that starts by Loading a CSV, plots a histogram, does a simulation based on the data plots that. Then in the same session creates a binary that runs this workflow on CSVs that fit the schema. Principled fixes first. Be guided by Rust, Swift, Mojo (also in the design of the fully typed trait surface of Base and Standard Lib)."

## The session

At the prompt, in this order, each step as a user would write it who has read `intro/` and nothing else:
1. Load a CSV file: a numeric column with missing cells, a string column, an integer column.
2. Look at it: the table at the prompt, a summary, a histogram to a PNG.
3. Estimate parameters from the columns with ordinary functions of one's own.
4. Simulate: an ODE whose right-hand side is written at the prompt and whose parameters come from step 3.
5. Plot the data and the solution together.
6. Change something (the right-hand side, a bin count) and run again.
7. Put the steps in one function of a path, and make a binary of it, in the same session.
8. Run the binary on a second file with the same schema, on a file with a wrong schema, and on a file that does not exist.
9. Make the small, fast binary of the same function by the full build. The user, 2026-12-24: "a good addition for the demonstration session would be to then use compile_for and the full build to get a fast and small binary." For it the simulation gets a heavier step, the uncertainty of the forecast over many draws of the parameters. There the small binary is 3.5 times as fast as the quick one. `compiled_for(decay!)` belongs to step 6: it makes the simulation twice as fast in the session, and changes nothing in the small binary (E-983, `experiments/implementation/fast/README.md`). It does not change the order of the work (the user, the same day: "Don't let the idea change your priorities though.").

## What decides (written before the first run)

| | The criterion |
|---|---|
| Written as a user writes it | No line that is there only for the check or the build; where one is needed it is counted and named. The schema is stated once |
| Time to each result | Each step after the first within 1 s, the first (load, table) within 2 s from the start of Julia; beside plain Julia with the same task, and Python (pandas, matplotlib, scipy) |
| Step 6 | Nothing but the changed function and its callers is compiled again |
| Step 7 | The binary builds the first time, from the code that ran in the session, with 0 errors, or the refusal names the user's line and what to write. Within 60 s |
| Step 8 | The same output as the session's; below 20 MB; starts in 0.1 s; a wrong schema and a missing file each end with one readable line that names the column or the file, and a non-zero exit |
| Messages | No warning or trace that a user could not act on, in the whole session |

These numbers are the main session's. A criterion that is missed is written down as missed.

## The order

1. **Run it as it is** (stage `ux1`), with every friction listed: what the user had to know, what failed, what was slow, by a profile where it is slow. Beside it the two baselines. Nothing is repaired in this stage.
2. **The checks' stage `chk3` and the reports' stage `rep`** go on beside it: both are on this path (packages that pass must work together; the first run's 17 s).
3. **The typed surface of Base and the standard libraries:** which operations of a package's everyday code have a contract, and which leave `Any`. A design guided by Rust's `std` traits (`Iterator`, `Display`, `Read`, `FromStr`, `Hash`), Swift's (`Sequence`, `Codable`, `CustomStringConvertible`) and Mojo's. It is written from what `ux1`, `comp` and `arch2` met, not from a wish list. Printing comes first if the counts say so: it is what stops the builds of `comp`'s program.
4. **The frictions of (1), by rule:** each group is traced to a rule of the design or a missing part of a library, and repaired there. No repair at the case.
5. **The session's packages in the fully typed mode** (stage `whole` for tables, CSV and plots; stage `ode`, E-987, for the ODE library), and what that gives a user: code compiled ahead that the session and the build take as it is. **First result (E-986, not merged):** the three packages pass whole, on 24 listed assumptions about Cairo; 33 more calls rest on code of Base that declares nothing. **It does not lower what the session compiles:** 24 instances at the base, 23 with the packages typed. The check gives a verdict and compiles nothing; what is compiled ahead is what a package's workload ran. No instance ends at a later load, but none did at the base either. So full typing's claim, as measured, is that a build at declared types is known to work, not that a session is faster. What would make it faster is compiling known signatures ahead (909) and Base's display code at a package's types.
6. **A review of the whole prototype for a simpler and faster architecture,** started without waiting for `keep`, `whole` and [the repair of the members' count](2026-12-25-members-counted.md) (finding 955), whose designs are decided and can be read on their branches; what it proposes is built after they are merged, and before 808 (2026-12-25, the user: "Would it be reasonable to run a thorough review of the whole prototype to identify opportunities for simplification or any type of speed up at the architecture level? including possible minor design changes that, for example, simplify implementation or caching?"). It hunts no defects. Each proposal names what it removes (lines, mechanisms), what it saves by an existing profile or a cheap proxy, and which guarantee or rule it changes. The best two or three are built; a change that users see goes to the user. Its first questions:
   - can a call's answer be made independent of the way inference came to it, so that a kept answer needs no test for a hidden recursion;
   - can what an answer rests on be recorded in one place, in place of the four notes that lost it in finding 952;
   - can a build and a check know a set's members without inferring in rounds (known: the first round is 3.9 of 6.4 s, so at most 38 %; `experiments/implementation/mem/README.md` §6), and in a build, can only what read a set that grew be inferred again;
   - what do the check, the session and the build each infer that another has inferred already;
   - what goes when one check engine is left of the two.
   - the check's engine has a rule for each way a value known by its trait is read again (at its box, at a stand-in, as a member; stage `ode` added 17 rules and 600 lines): is there one reading that needs fewer;
   - must an author write the ties of two traits that state one operation (926), or does one of the two own it (decided on 2026-12-25: one owns it, the other requires it; built after `ode`);
   - what does code record of what it did *not* find, and can that record be of one kind: 941, 942, 952 and stage `ends` each repaired or found a hole in it.
   **Julia itself is in its scope, not only our changes to it** (the user, the same day: "This type of architecture check should not be limited to our own code, it should include Julia proper."). There it asks:
   - which part of Julia's own design do we build around, where a change at the root would be smaller: a recursion judged by the frames above the call, caches of inferred code per owner, images that hold only what a workload ran, invalidation by edges, the compiler's own code compiled in a session;
   - where does a session's and a build's time go in Julia proper (inference, LLVM, linking, loading, the prompt), by the profiles that exist and one new one where they do not say;
   - what do Julia's developers plan or discuss for the same place, from their issues and pull requests.
   A proposal for Julia proper says besides: what plain code sees of it (types, order of methods, speed), whether it stands without traits and so could go upstream, and what it costs to carry it to the next version of Julia. Plain code keeps v1.13.2's meaning; a change that breaks this goes to the user.
   **Who does it** (the user, the same day, to the main session's proposal: "Sounds good."):
   1. Opus agents gather the facts into one short dossier: the profiles, the call paths, the size of each mechanism, what Julia's developers have tried or refused. Each number is tied to its log.
   2. A Fable agent judges. It gets the dossier, the goals and the code; it writes its own list of suspects before it sees the questions above. Each of its proposals says what would show it wrong.
   3. Opus agents test the best two or three by cheap proxies, before anything is built.
   **Handed in on 2026-12-25:** [the review](../reviews/2026-12-25-architecture.md), with what is done with each proposal at its end. In short: the core is right; two ways to check code against every member stand side by side, and the older one is to be deleted in steps.
   **A second review, of the bigger picture** (E-992; the user, 2026-12-25: "Could you send out another fable reviewer in its own slot that looks at the bigger picture? Again include Julia proper and ask whether there is any way to simplify everything. Not just the compiling aot work but really including loading and caching of package code and really everything that can show up in a session. Again bending the design to dramatically simplify the implementation (or porting of packages) is okay, plain Julia can suffer a bit if the pay off and a way to recover speed are there. The overarching aim is simpler and more principled Julia."). It has more room than the first: decisions of the design may be put in question, and plain Julia may lose some speed where it can be had back. What it proposes in that room is decided by the user before it is built; the rule that plain code keeps v1.13.2's meaning holds for the work until then.
   **Handed in the same day:** [the review](../reviews/2026-12-25-bigger-picture.md), with what is done with each step at its end. In one sentence: kept code may rest only on what nobody but its own dependencies can change, so a load only adds. **What follows for the order:** 985 and 986 are repaired and the price of the facts rule for plain code is measured again; then a test build that validates no deep-class code at a load; 909 is the first stage after `whole` and `ode`.
**The simplifications come before the gains** (the user, 2026-12-25, on the outline of the plan: "Could we move the simplifications forward? Eliminate as much as possible as soon as possible? As in do step 3 before step 2?"). What is built on two engines is built twice. The order after `join` (whole, drops, ode) and `mem` are merged:
   1. *The switch list:* the wrong acceptances of the bounds engine 929 a with 450, 484 and 544 (the number of arguments as an unknown), 418, 420, 427, 415, and the missing report 372. One rule or two carry most of them. Beside it, what the engine costs a package's precompilation, by a profile.
   2. *One thorough review of the engine,* with a Fable checkpoint. Then the engine is the default, and in the same stage the present check goes: stand-ins, narrowing, the package half of `fullytyped`, `package` and `composing`, and either the record of calls or the verifier.
      **A condition for the switch:** the library's load ends none of the compiler's native code. With the engine compiled in it ended 2,083 instances (open issue 322, E-656); as users get the library today it does not. Stage `switch` counts it again and names the repair.
   3. *The member check at first use goes* with its queue, waits and leases, if its two tests hold (E-995: the gates and the library's tests without it; the share of families the engine checks at the bound) and the user agrees. **The first test (E-995) is done:** without the check nothing crashes and no right program changes, but a wrong member's result is reported only at a value known by its trait; at a known type it passes in silence, and this is so for a direct call today (1010). So a rule comes first: trait-typed code whose call has a result outside the declared one raises there.
   4. *A call at a value known only by its trait is read from a declaration* (proposal 6), if the count and the user say so: then the engine's rules for descending go, and the rounds of a build.
   5. Only then: 909 (checked entries compiled into the image) and 926 (a trait builds on another's operations), on one engine.
**Beside this list: facts mode is profiled and made fast, for its own sake** (the user, 2026-12-25: "The question of what the defaalult mode is is less important than making the new pieces we have added as performant as possible. Debugging and profiling facts mode makes sense on its own."). First the typed solve (1038), then `map` with a boxed function and the loops over `Any` (1037, 995), then the first call of `solve`; with it the faults of the setting (1039, 996, 1002). The default below waits for it.
   **By the profile (E-1001) stage `fast` builds, in this order,** when a builder's slot is free: (0) 1041, in branch `fast`, built and measured by the main session; (1) `setproperty!` at a known object and name is a fact (the long solve 1.57 to 1.14 by the proxy); (2) taking a tuple apart is Julia's own (995; `enumerate` 22 to 1.2 by the proxy without the tuple), after finding why E-993's proxy did not reach `enumerate`; (3) 1039, 996 and 1002; (4) a profile of the start of a solve and of its first call. A tested guess at a dispatched call (two methods: 32 to 8.4) waits for the user, who postponed guards in October.

**Beside this list: stage `mix`, the middle setting built in as the default** (the user, 2026-12-25: "Sure, sounds good."; E-998). It starts when a builder's slot is free, `edge`'s by the present state, and does not wait for the engine.
   - *What it is:* packages by facts, the session's own code plain, Base and the standard library as the code that calls them, the compiler's own code plain.
   - *What it should delete:* the choice between the product setting and `all`, with their two sets of package images and, if the sizes allow, one of the two system images. One flag stays, to turn facts off.
   - *What comes first* (E-999, the user's question on boxed right-hand sides): packages that consume the session's code lose where the user does not see it (1037), and upstream's solver loses with typed code too (1038). So the stage starts with a profile of the typed solve and of `map` with a boxed function. Two candidates, each tried by a proxy before anything is built:
     1. Reading a tuple is Julia's own operation (995's proposal). It cannot help `enumerate` by the proxy of E-993, nor the open function with two methods.
     2. *Code at a signature that names something of the session is the session's code,* so it is compiled plainly: a package's `solve` or `map` at a function from `Main`. No image could keep it anyway. It costs what loads end in plain Julia (1.3 s after CairoMakie in E-999), and does not reach a `Vector{Any}` or a function the solver wraps.
     The setting becomes the default only if these cliffs are gone or the user accepts what is left.
   - *What decides:* E-998's two tables again on the build, with no prelude; the start of an empty session, and the size of the images; plain code in `Main` as fast as in v1.13.2 but for what the product setting loses today; test suites of upstream packages that use `@inferred`; a package with its own loops over `Any`, which E-998 did not measure (995's proposal for tuples is the answer in reserve); compiling, which has to stay as fast as with the plain compiler.
   A stage of this list is measured by what it deletes: it states the lines before and after, and keeps no old way as a fallback.
7. The session again, by the same script, until the table is met; then `intro/` and `TRY.md` show it.

## How the other languages guide it

- **A choice of the design names what Rust, Swift and Mojo do for the same need, and why ours follows or differs.** They compile ahead, check generic code once at its bound, and have had to make that pleasant.
- Claims about them cite a primary source (their references, standard library documents, proposals), as `writeup/design/other-languages.md` asks.
