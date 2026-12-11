# The state of the implementation

What is built, on which heads, which suites pass, and what is next. For core developers and for agents.

- The design is the four [references](reference/README.md). Each section there ends with a status line, and each reference ends with a Deviations table: where the implementation falls short.
- Where each goal stands: [the goals](goals.md). The numbers: [the evidence](design/evidence.md). The work: [the work queue](record/todo.md).
- This page is the one home of the heads. Other documents link here.

<a id="today"></a>
## 1. The heads

| Tree | Repository, branch | Head | What it is |
|---|---|---|---|
| `julia-next` | julia, `next` | 8bc956f80f | Julia v1.13.2 with the design's changes: the tree the work is done in ([the inventory](design/julia-changes.md)); the branch `e547` merged into it |
| `TraitWorld` | TraitWorld, `unified` | 3d2513c | the library: `@trait`, `@implement`, the checks, BaseTraits |
| `TraitDifferentialEquations` | `unified` | 21a5aa5 | the ODE library |
| `TraitMakie` | `unified` | 1888698 | the plotting library |
| `TraitTables`, `TraitCSV`, `TraitReport` | `unified` | e1ec1f4, 094dcb2, ec34d12 | the table library, the CSV reader, the report against pandas |
| `forks` | forks, `unified` | c85c758 | Tables, DataFrames and CSV ported, with upstream's suites |
| `ndport` | `main` | e8e1e00 | NetworkDynamics (its branch `unified` 4992049), Graphs and GraphMakie ported, with the workload |
| `wt/w19-julia` | julia, `w19-traits-v4-head` | ad99d1d2ae | the changes to Julia as patches for upstream: 68 commits on v1.13.2 ([the inventory §5](design/julia-changes.md#patches)) |
| `julia-vanilla` | julia, v1.13.2 | 45b6d15e34 | plain Julia: the baseline |

The gates ran on these heads. The suites below ran on earlier heads of `next`, but for the library: the round's rows (E-519 to E-523) and NetworkDynamics' subset ran at the freeze `round-2026-11-c`, whose library is TraitWorld 42d60e1. The gates, the library's suite, the examples and the suites of the ODE port, TraitTables and TraitMakie ran on 57879c3 too. The gates (75 and 9), the library's suite (120 testsets), the examples (33, 129, 10), the ODE port's suite, NetworkDynamics' subset and the four trimmed programs (0 errors, each output equal to a session's) ran on `next` 7fdfa7e0f8 with TraitWorld 0f54043 (the gates now 97 and 9), TraitDifferentialEquations 21a5aa5 and NetworkDynamics 4992049. On the heads (`next` 0561dbcddb, TraitWorld cc205e3: owner-only constructors) the gates (97 and 9), the library's suite (121 testsets), the ODE port's suite and the forks' session check (digests equal at 26 steps, 20 of 20 marks) ran again and pass (`experiments/implementation/w175/`); the other suites wait for the next round. On `next` 6555e72160 (the merge of `e547`, the setting `all`, Base's internals closed) the gates (97 and 9) and the library's suite (121 testsets) pass, and upstream's session gives the product setting's digests under `all` (E-553, `experiments/implementation/e553/`). On `next` e5cc147d17 (the store across sessions) the gates (101 and 9) and the library's suite pass (E-555). On `next` cb2b43514a with TraitWorld ac5a949 (W-179 to W-189: owner-only status ended by `public`, fully typed mode's check, the `Vararg` replay, split targets ahead, Revise's memberships) the gates (104 and 9) and the library's suite (123 testsets) pass, and so do the ODE port's suite, TraitMakie's, NetworkDynamics' subset (but for its two known failures) and the forks' session check (digests equal at 26 steps, 20 of 20 marks), on compute nodes (`experiments/implementation/w179/logs/`). With TraitWorld 0cedac1 (the hint naming a `Callable`'s `S`, a method at a member's wrapper refused) the gates (104 and 9), the library's suite (124 testsets), the ODE port's suite and the forks' check pass again. On `next` 89905625cc with TraitWorld fc7d91c (C-31's `invoke` part, T-101, T-105, C-88, C-38, C-49, T-108) the gates (106 and 9), the library's suite (126 testsets), the ODE port's suite and the forks' check (digests equal at 26 steps, 20 of 20 marks) pass, on compute nodes (`experiments/implementation/w179/logs/`: `gates-build8.log`, `lib-build8.log`, `ode-suite-3.log`, `check-session-3.log`). On `next` a57b8ea42c with TraitWorld 680a9bb (T-100 narrowed, T-112, T-122 and C-103 retired, T-109 and T-129 narrowed) the gates (106 and 9), the library's suite (128 testsets), the ODE port's suite and the forks' check pass (`experiments/implementation/w190/logs/`; `w179/logs/ode-suite-4.log`, `check-session-4.log`). On `next` 27ccc86ada with TraitWorld adaeaf3 (T-100 and T-109 retired, C-31 narrowed, GT-2 closed, a supertrait's declared result) the gates (107 and 9), the library's suite (131 testsets), the ODE port's suite and the forks' check (digests equal at 26 steps, 20 of 20 marks) pass, on compute nodes (`experiments/implementation/w190/logs/`: `gates-build25.log`, `lib-build25.log`, `ode-suite-build25.log`, `check-session-build25.log`). On `next` 4704f101b2 with TraitWorld a2be876 (W-190's R0 and R1: a member's check as instances of its calls; T-129 narrowed to the refusal before a definition, T-165 and GT-35 recorded) the gates (108 and 9), the library's suite (139 testsets), the ODE port's suite and the forks' check pass (`gates-build26c.log`, `lib-build26c.log`, `ode-suite-build26c.log`, `check-session-build26c.log`). On `next` 7abef35434 with TraitWorld 313c7bd (open issues 258 and 259 closed: the closed check kept per entry between calls, a walk cut at its bound reported) the gates (108 and 9), the library's suite (141 testsets), the ODE port's suite and the forks' check (digests equal at 26 steps, 20 of 20 marks) pass (`gates-build30.log`, `lib-build30.log`, `ode-suite-build30.log`, `check-session-build30.log`). On `next` 7334021510 with TraitWorld 209da1e (open issue 268 closed: in a closed build an answer about a set that rests on memberships is final; the library's load path compiles once) the gates (111 and 9; `n74_programs_fully_typed` runs each demonstrator's program's session check), the library's suite (141 testsets), the ODE port's suite and the forks' check (digests equal at 26 steps, 20 of 20 marks) pass (`gates-build31.log`, `lib-build31.log`, `ode-suite-build31.log`, `check-session-build31.log`), and the five demonstrators' programs build as in the row below (E-565).

**The regression control** is the tag `prototype-2026-11` in every repository: `julia-unified` (7b374f39ce) and `TraitWorld-base` (e11c7cc) are its trees. A change is measured against plain Julia and Python; the tag says whether the implementation got worse.

## 2. What is built

**Julia** is a stack of self-contained commits on v1.13.2, the changes that are useful without traits first ([the inventory](design/julia-changes.md)). Built, by chapter of [the compiler reference](reference/compiler.md):
- sets and memberships in the type system, with intersections; dispatch at a trait; a membership that behaves as a method does, with its edges and its invalidation;
- the facts policy per method, the record of what compiled code depends on, the deep class as a bit on each CodeInstance, images that keep code reached only dynamically;
- the split at a value known by its trait or by a closed abstract type with a contract; `Callable` as a contract at the box;
- one way to erase: a method at a trait that erases by default is made at the kept forms where it is defined; a positive membership decided with an edge;
- owner-only functions, Base's internals among them; a membership taken back; strict mode's hooks; fully typed mode as a closed build's own check; compiling ahead from a session;
- the store across sessions: images of the lists of roots sessions compiled, on by default under `all` ([facts §12](reference/facts.md#12-package-images), F-27; [compiler §9](reference/compiler.md#9-images-and-the-machine-code-cache));
- the setting `all` for users (`julia --compile-by-facts=all`): everything but the compiler compiled by facts, with the system image `sysfacts` that the build writes, and package images kept apart ([facts §13.2](reference/facts.md#132-the-setting-all)). The experiments' switches of E-547 to E-551 are kept, off.

**The library** provides `@trait` (operations as contract entries, defaults, fields, inputs, supertraits), `@implement` (the forms, families, forwarding), the checks at a declaration and at a member's first use, bounded methods, `@trait_module`, the box `Dynamic{X}` and the wrapper `compiled_for(x)`, `Callable`, ownership and strict mode, fully typed mode with `fully_typed`, `make_executable` and `make_library`, hints, and BaseTraits ([traits §10](reference/traits.md#10-collections)).

**What is not built, or built differently,** is in the Deviations tables: [traits](reference/traits.md#19-deviations) (T-), [facts](reference/facts.md#16-deviations) (F-), [compiler](reference/compiler.md#deviations) (C-), [lowering](reference/lowering.md#15-deviations) (L-). The largest:
- **Keys** are an optional extension, not built ([the extensions](reference/extensions.md)).
- **The store across sessions** is keyed by builds, not by content (facts F-27).

## 3. The suites on the head

| What | On | Result |
|---|---|---|
| the gates: 134 in force and the 9 stage gates, by one command (`experiments/implementation/gates/run_all.sh <tree>`) | `next` 8bc956f80f, TraitWorld 3d2513c | all pass (`experiments/implementation/ft6d/logs/gates-m3.log`); none carries an expected-failure check. Gate `n70_member_threads` passes 8 of 8, and its closures case at three threads 8 of 8 (`experiments/implementation/ft6d/logs/n70-m2.log`); gate `n92b_member_generator_yield` 3 more runs of 3 at both thread counts (`ft6d/logs/n92b-repeat-m1.log`, `-m2.log`) |
| the library's suite | `next` 8bc956f80f, TraitWorld 3d2513c | its 26 files pass, each run apart (`experiments/implementation/ft6d/logs/libeach-m3.log`) |
| TraitDifferentialEquations, TraitMakie | `next` (the ODE port's suite on `next` 8bc956f80f, `experiments/implementation/ft6d/logs/tde-m3.log`) | their suites pass (35 and 8 testsets; E-523); their REPL sessions' checks pass: the ODE port's 14, its results equal the plain session's; TraitMakie's 10 of 10 (E-523) |
| NetworkDynamics | `next` | its test subset of six files passes but for its known failures (`diffusion_test`, `inhomogeneous_test`) |
| the forks | `next` (E-523; the session's check on `next` 8bc956f80f, `experiments/implementation/ft6d/logs/forks-m3.log`, and `session_check.jl` six more times, `ft6d/logs/forks-sc-final.log`) | the session's digests equal upstream's at 26 steps, 20 of 20 marks; upstream CSV's suite passes, 330,549 of 330,549; upstream DataFrames' has the four `@inferred` errors of [open issue 157](open-issues.md#2-design) (a); upstream Tables' has one error, `ByRow(Dict)` ([open issue 240](open-issues.md#2-design)) |
| TraitTables, TraitCSV, TraitReport | `next` (E-523) | pass: 3 and 2 testsets; the report's check 3 of 3 and its REPL session 8 of 8 |
| the examples of `intro/` (`experiments/docs-examples/`) | `next` | pass (33, 129 and 10 checks); the tutorial's script ten times without a fault |
| Julia's static check of GC roots over the changed runtime files (`experiments/implementation/w163/sagc.sh`) | `next` (`gf.c`, `task.c`, `method.c` on 8bc956f80f: `experiments/implementation/ft6d/logs/sagc-m2.log`) | 0 findings, as on vanilla (E-502) |
| the set-folds report in five modes and the negative-sites report (`experiments/implementation/audit/`) | `next` | 0 mismatches in every mode; 3 sites open, none about a set a session can join (E-545) |
| Base's `subtype`, `core`, `ambiguous`, `worlds`, `Compiler/inline`, `Compiler/inference`; `detect_ambiguities(Base)` | `next` | pass, as on vanilla; 0 (E-508) |
| the four demonstrators' programs as trimmed binaries (`experiments/implementation/w159/rows/g6_builds.sh`; the four on `next` 8bc956f80f with `w158/m-builds.sh`, `experiments/implementation/w158/logs/m-builds-ft6d-m3.log`) | `next` | each builds with 0 errors, runs, and prints the session's output: the table 2.9 MB, the plot 5.1 MB, the report 5.5 MB, the ODE program 4.8 MB, an ODE program with callbacks it knows 4.6 MB (E-565); the plot's and the report's PNGs equal a session's byte for byte (E-519). Their plain twins on the same build count 6 to 86 errors. The thirteen small programs build or are refused as the session's check says (E-520) |

Base's own test files against the vanilla control, and the acceptance cases of the facts mode, are gates of a change to the type system, dispatch or inference ([the playbook](record/playbook.md) §3).

## 4. What is next

The work is W-192, fully typed packages ([the design](plans/2026-12-09-fully-typed-packages.md), [the implementation plan](plans/2026-12-09-fully-typed-packages-implementation.md)); the performance of inference and compilation, and W-191 (the DataFrames and CSV binary), come after it (the user, 2026-12-09). Built and merged: stages FT-0 to FT-6, FT-5, FT-6b (with C-179's fix and GT-40 decided), FT-6c (the decisions on the Opus review of GT-40, C-179, 275 and 278) and FT-6d (the decisions on the Opus review of FT-6c's choices: the member hook under no runtime lock, rule 10 at the check signature, rule 19's tested types). Next: C-180 and E-573, C-190, T-186 and T-187, FT-7 (the porting path), FT-8 (the claim's gate). The order and the branches: [the work queue](record/todo.md), W-192; the handover of 2026-12-09 and the latest note in `session-notes/`.

The round at the freeze `round-2026-11-c` and the work after it are in [the evidence](design/evidence.md) and [the synthesis](plans/2026-11-14-synthesis.md) §8.

## 5. The target

The design of the references, built on Julia as a stack of self-contained commits that are proposed upstream where they are useful without traits, with the library as a package.
