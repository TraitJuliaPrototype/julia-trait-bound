# Move 2: the bounds check (FT-A2's design)

**Status:** proposal (2026-12-19); its first, second and third stages built behind a switch (§5); K3 on `ODECore` waits for the user (open issues Q-2). Not normative. For [the architecture moves](2026-12-13-architecture-moves.md), move 2; work item W-192. Its probe: E-645, `experiments/implementation/fta2/` (README).

## 1. What move 2 is

The check of one method of a fully typed package is one typing pass of its body in an environment ([the review of the architecture](../reviews/2026-12-13-architecture-fable.md) §5.3). The rules it enforces stay: traits §14.1, §14.3, compiler §2.7, and rules 5, 7, 10, 13, 22, 23, 26 with lemma H of [the fully typed packages](2026-12-09-fully-typed-packages.md). What changes is the engine: the pass computes with "some type under the bound" where the present check infers at one sample type and repairs the difference afterwards.

**The decision the probe settles:** the stand-in of a bounded variable is a concrete type, made opaque by the transfer functions (form A), not a fresh trait under the bound (form B). §8 gives the evidence.

## 2. The interface

**One interpreter of the compiler's,** `BoundsCheck <: AbstractInterpreter`: the third, in place of `DefinitionCheckInterpreter` and the package mode of `ClosedCheck`.
- **Its state:** the checked module; each stand-in with its bound; the memberships it assumes; its notes (faults in the module's own code, residuals elsewhere); a cache owner of its own.
- **What it takes from the package mode unchanged:** an operation's call typed by its contract, a declared function's call typed by its declaration, the stop at a declaration (`declared_call_result`, `closed_modular_result`), the box's API. The probe reads them through the wrapped package interpreter, with no change.
- **No optimizer and no verifier.** The verdict is what the pass notes. Calls left to dispatch in the module's own code are read from the lookup itself: more than one match, or one that does not cover.

**The stand-in (form A):** one concrete type per `where` variable, as `check_signature` makes it today: `Opaque{k}` under `Any`; a fresh `mutable struct <: S` under an abstract type `S`; a stand-in declared under a trait, which the compiler reads as a member. A trait-typed argument stays at its box.

**The assumed memberships.** Every variable bounded by a trait is checked at a stand-in declared under the trait (today's case for a trait with a same-type operation, T-199), not at the box. So `a + b` at `T <: Arithmetic` types at the contract's `Self`. The members assumed at places stay the check's input (`ClosedCheck.assumed`).

**Four overridden transfer functions.** The review named three; the probe found the fourth.
1. **The lookup under the bound** (`find_method_matches`). At a call whose types hold a stand-in, the methods that may take it for some type under the bound: Julia's own `_methods_by_ftype` at the call's type with each stand-in replaced by one type variable under its bound, the same variable at each of its places (in the could-join mode where a bound is a set). Then:
   - one method that covers the bound, and the lookup at the stand-in finds it: uniform, the call is typed as Julia types it;
   - the module's own function: a split, one arm per method, each at the stand-in narrowed to what its signature asks (the type itself where concrete, a fresh stand-in under an abstract type, a fault elsewhere); the results joined; a bound the methods do not cover is a fault ("no method for some type under the bound");
   - another owner's function: no method at the stand-in where one may take the call under the bound is a fault in the module's own code ("raises at the stand-in, may return under the bound"); a test by dispatch is rule 14's residual where the function is Julia's, a fault where it is another package's;
   - a generated method at an open value is a fault; its generator is not run at the stand-in.
2. **The table of builtins** (`builtin_tfunction`). A field, the layout or the size of the stand-in itself (`getfield`, `setfield!`, `isdefined`, `nfields`, `sizeof`, `fieldtype`, an intrinsic) is a fault. The stand-in's type object read (`T.flags`, `T.types`) is typed at its declared type and never folded. `isa`, `===` and `<:` at a stand-in are decided only where the answer holds, or fails, at every type under the bound. A test by methods (`applicable`, `hasmethod`) is a fault.
3. **No evaluation at a stand-in** (`concrete_eval_eligible`): no call whose arguments hold a stand-in is evaluated at compile time.
4. **A test narrows in the pass** (the refinement of `conditional_change`). In the branch where `x isa S` holds, `x` is the type `S` meets the bound at. Julia keeps a branch's refinement only where it is below the slot's type, and a concrete stand-in has nothing below it. The change: at a stand-in of the check in progress, a refinement to a type under its bound is kept. Any depth, one pass.

## 3. The invariants

- **The gate's one direction.** Every must-refuse row is refused, and every package that passes builds in FT-8's programs. A refusal of code that would build is porting cost: counted, each explained by its bound in the message.
- **Soundness is the pass's construction.** A call at an open value is typed at every type under the bound or refused. No branch folds at the stand-in alone; nothing is evaluated there; no layout is read.
- **The check leaves nothing in the world** (traits §14.1). The stand-ins are made with no binding. The check's frames are instances of its own, in no method table (migration step 5).
- **One verdict per entry:** the faults the pass noted in the module's own code, and the entry's result within its declared result (rule 10, read at the check signature).

## 4. What it reads from the record

Move 3's design §11 holds:
- the four ways a call at an open value is typed (an operation, a declared function, the module's own function, a builtin) and "anything else" are the record's kinds, with a flag for the split the lookup under the bound makes;
- an obligation on another owner's code is a row of kind *a fact* whose target is that owner's undeclared function at concrete types: the verdict's edge.

The record's writer runs for a `NativeInterpreter` only (`callrecord.jl`, the checks of `interp isa NativeInterpreter`). The bounds check writes its rows through the same writer: the writer takes the interpreter's notes as the kinds of the calls at an open value. The probe wrote no record.

## 5. The build: a new engine behind a switch

The user (2026-12-19): "Could we instead give up shadow mode (especially since the thing it it shadowing is wrong anyway) and build the new engine, and postpone completeness?" No migration of the present check: the bounds check is built clean-room beside it, and the present check stays as it is.

- **The switch:** `check_bounds(M)`; at a module's end in a fully typed mode, `bounds_engine!(true)` or `JULIA_TW_ENGINE=bounds` (a refusal raises `BoundsCheckError`).
- **Completeness postponed:** what the engine does not handle yet is refused, named "not yet: …", and counted; an entry with such a fault is undecided. Never accepted.
- **Evidence against the ground truth:** the must-refuse corpus refused, the rows that must pass passing, `TableCore`'s and `ODECore`'s entries each explained by its bound, the cost against plain inference (E-646 to E-648).

**The first stage, as built** (TraitWorld `fta2`, `src/bounds.jl`, in the library's Julia code):
- the four transfer functions of §2;
- **the stop at every other owner's function:** a declared function's call typed by its declaration, never read (met with Julia's own result only at a dispatch tuple); an undeclared function of another owner at concrete types an obligation (signature and caller), typed by Julia's own inference, never read by the check; at an open value, rule 14's residual typed at the bound where the function is Julia's, a fault where it is another package's; nothing of Base's bodies inferred at a stand-in;
- the module's own function read at every method that may take a call; the library's machinery (a box's forwarder, the box's API) read as the compiler's rules are;
- a branch needs a `Bool`; a lookup with an ambiguity is never settled; a narrowed arm whose types dispatch to another method, or ambiguously, is a fault;
- verdicts per method, signature and world, in memory; the output per method: the verdict, the faults with owners and places, the obligations, the residuals, the record of each call.

**The second stage, as built** (TraitWorld `ne2` 97924bc; E-649 to E-653, `experiments/implementation/ne2/`, README):
- **Julia's result at the bound is typed as Julia types the call:** where more methods may take it than Julia's limit for the call (`max_methods`), the answer is `Any` and no method is inferred; else each method at the call's types, read from Julia's code cache. Inferring every method at its declared signature did not end at `ODECore` (`isempty` at `Any`: 40 methods). More entries are "not yet" by it.
- **A test by methods is a fault where Julia types it:** `applicable` in `abstract_applicable`, `hasmethod` in `_hasmethod_tfunc`; each transfer function that reaches the method table sets the frame its lookup is for.
- **A call no method takes is a fault:** at the module's own function at concrete types; at a box in a method defined at a trait's kept forms, where an argument is a box at run time (T-198's `ConvertsTo{T}`).
- **A declared function's call at an open value outside every declared signature** takes the undeclared function's rule; an operation's contract is asked before a box's method; a box's forwarder and the kept forms' method of an operation are the library's machinery at an open value too.
- **What is kept, keyed as Julia keys its own:** lookups by the signature's identity, across worlds, until the method table invalidates them (a code instance of the check's own, in no cache, with the lookup's edges); Julia's results of obligations while the code instances they were read from are valid; the module's frames across entries (one owner per world; an entry's verdict read from the frames its code's edges reach); Julia's lookups per world; the places per argument type.
- **Not as §2 states:** a variable bounded by a trait is checked at its box (the present check's `check_signature`), not at a stand-in declared under the trait ([open issue 321](../open-issues.md#5-implementation-and-measurements)).
- **K3** (§6): the pass alone within 10 times plain inference on probe 3's harness and on `TableCore`; 38 times on `ODECore` ([open issue 320](../open-issues.md#5-implementation-and-measurements), the user's question Q-2).

**The third stage, as built** (julia `ne3` f5889f50ce, TraitWorld `ne3`; E-655 to E-657, `experiments/implementation/ne3/`, README):
- **The fourth change is Julia's transfer function for the interpreter:** `conditional_change(interp, 𝕃ᵢ, …)`, its default the lattice's rule ([compiler §11](../reference/compiler.md#11-changes-useful-without-traits)); the engine overloads it for its own interpreter and evaluates nothing into `Compiler`, so it runs at a module's end while a package precompiles.
- **There it leaves nothing in the world,** as the present check: its code is not recorded for the package's image, and its code instances are taken out at its end.
- **The engine's code is compiled into the library's image** by a workload (a module of the library's own, its entries given); every table the workload fills is restored. Gate n36 fails: the interpreter's overrides that Julia's compiler calls are library code outside the class and behind no run-time site of the library's (open issue 323).
- **What a precompile still compiles** (E-655): Julia's inference code that the library's load ends, by the engine's interpreter type's methods ([open issue 322](../open-issues.md#5-implementation-and-measurements)), and that a dependency's load ends, with the engine's own (ForwardDiff's `promote_rule`, [open issue 323](../open-issues.md#5-implementation-and-measurements)).

**What moves into the compiler later:**
- the interpreter, as compiler §2.7's interpreter for a package's check, with the package mode's accessors (`closed_root`, `closed_modular`, …) read from its own mode;
- the lookups under the bound and Julia's results of obligations as check instances with edges, kept across worlds (open issue 320);
- the record's writer for this interpreter (`callrecord.jl` writes for a `NativeInterpreter` only).

## 6. The stop rule

Stated before the probe ran, committed with E-645's row.

A form of the stand-in does not go ahead where any of these holds on the probe's sample:

- **K1.** A sampled must-refuse row is not refused by the typing pass alone (no walk, no second reading), once the form's three transfer functions are built for the way the row tells types apart.
- **K2.** A `TableCore` entry that passes the present check is refused, and no type under the entry's bounds makes the refused call fail. A refusal that is true for some type under the bound is porting cost: counted and explained, not a stop.
- **K3.** The pass costs more than 10 times plain inference of the same methods per entry, on probe 3's harness, warm (one run; an order of magnitude decides).

If both forms pass, move 2 takes the one with less code. If neither passes, the plan's fallback: the present engine stays, with move 3's record under it. A builder who meets K1 to K3 during the build stops and reports; it does not repair at the case.

The same rule binds the build: a step whose gate fails in the gate's direction stops the move.

## 7. What it replaces

Line counts at TraitWorld `w198` 47e4f2b and julia `w197` d5d6167518.

| Replaced | Lines | Kept |
|---|---|---|
| The stand-in walk, narrowing by levels, the readings (`standin.jl` from `_WalkResult`) | about 950 of 1,580 | the stand-ins and `check_signature` (about 630) |
| The boundary pass and the per-method check with its narrowings (`package.jl`, `_boundary*`, `_check_methods`, `_walk_and_narrow!`) | about 680 of 1,228 | the entries, the reports, the edits' checks |
| Rule 10's separate judge (`declared.jl`, `_judge_results`, `_result_requests`) | about 260 of 1,106 | the declarations, the cheap rules |
| The package branch of `ClosedCheck` in the compiler (the hook, the kept typed code, the settled calls, the package flags) | 64 lines that name it, about 300 with their bodies | the program's check, unchanged |

About 1,900 lines of the library and 300 of the compiler go. The bounds check is estimated at 600 to 900 lines in the compiler (§8, (4)).

## 8. What the probe measured (E-645)

julia `w197` d5d6167518, TraitWorld 47e4f2b; one run on a compute node. Logs and the tables: `experiments/implementation/fta2/` (README), experiments `fta2` f794ca56.

**(1) The rows.** 12 must-refuse rows, one per way a type is told apart, two of them written for the probe (a test by methods, a generated function), and three rows that must pass.
- **A** refuses 12 of 12 by the pass alone and passes the three. Without the fourth change D1 is refused for another reason: its narrowed branch is read at the stand-in. With it, D1 is refused for its own reason ("returns `U`, outside the declared `T`").
- **B** refuses 10 of 12 and refuses N1, a row that must pass. A3 is not refused: the could-join lookup does not reach into `Type{SB}` or `Vector{SB}`, where an invariant position meets only an equal type. B2 is not refused: under an abstract bound the stand-in `All{U, SB}` meets no type under `U` that is not a member, so the helper's second method is dropped and `isa` folds to `false`. N1: two values of `SB` may be two members, so `a + b` has no same-type entry, and the static parameter `T` is `Type{<:SB}`.
- **The present check** refuses all 12 through its walk and rule 10 at the module's end; its entries without the walk refuse none.

**(2) `TableCore`.** The present check passes 18 of 21 entries. A keeps 14 of them, B 15.
- **Three of A's four new refusals are the probe's own:** `rows` and `sortby` at the function barrier, which the probe's reading of "left to dispatch" from the lookup lacks; `nrow` at a split over a union, which the probe does not narrow. Each is true for no type.
- **The fourth is true for some type:** `floats(c, skip)` calls `Float64(x)` at an unbounded cell type, which raises at `String`. The present check reports the same call one entry up. Porting cost.
- B's three are the same, without `nrow`.

**(3) The cost per entry against plain inference** (probe 3's harness, warm): A 69 to 153 times, B 77 to 217 times, the present check 114 to 483 times on the same node. The pass is 90 % of A's time. It still infers Base's code at the stand-in and keeps no code between checks: migration steps 4 and 5 change both, and were not measured.

**(4) The code.** The probe is 632 lines with both forms; A's own part about 70, B's about 40. B needs more than its 40 lines to hold: could-join at invariant and `Type{}` positions and under `All{…}` (the runtime's subtyping), and a trait that is one member for same-type operations and static parameters. A needs the fourth change. The build: 600 to 900 lines in the compiler for A, with the record's writer and verdicts as check instances.

**The stop rule.**
- K1: B meets it (A3, B2). A meets it only without the fourth change.
- K2: neither form, apart from the probe's own reading.
- K3: both forms meet it as measured.

**What the plan acts on: something between.**
- **The form is A,** with the fourth change. B is out by K1 and by a false refusal of N1.
- **K3 holds against both forms at migration step 1.** By the rule's letter neither form goes ahead on cost. The measured pass is step 1's: Base's bodies read at the stand-in, nothing kept between checks. It is two to four times cheaper than the present check, not within ten times plain inference.
- **The precise proposal:** steps 1 to 3 go ahead with form A for soundness, since they replace the walk and narrowing by levels and the pass alone refuses every sampled row. K3 is asked again at step 4's gate, on the same harness, before the engine's switch. If the pass with the stop at every other owner's function still costs more than ten times plain inference, the move's gain on GT-39 is not there: the switch is decided on soundness and code alone, and GT-39 stays open. The main session decides; the reviewer is asked.

**False in the review's §5.3.**
- "A type test narrows in the same pass. … Inference's `Conditional` does this for types today." Not at a stand-in, in either form: Julia keeps a branch's refinement only where the tested type is below the slot's type (`conditional_change`), and a concrete stand-in has nothing below it, a fresh trait only its members. A fourth change is needed.
- "Lookups that keep what could join … are built for sets" (form B). The could-join lookup keeps a type that could join at the argument's own position, not inside an invariant parameter or `Type{}`, nor at an intersection `All{S, X}`.
- "Lemma H becomes a property of three transfer functions." Four: the refinement is the fourth.

## 9. Choices marked mine, and questions for the reviewer

- **Form A** (§8). Mine, by the stop rule.
- **The fourth change** is a change to the lattice's refinement at a stand-in, not to its order: the probe changed `conditional_change` only. The build may instead give the stand-in its bound in the lattice's order. The reviewer is asked which is smaller.
- **Calls left to dispatch read from the lookup,** not from optimized code: the record's rules 4 and 5 (move 3's design §2.2) state when a lookup is settled; the bounds check reads them at the lookup. Question: whether the inliner's cases at an abstract type (rule 4) need the optimizer after all.
- **Base's code is still read at the stand-in** until step 4. The probe's verdicts list Base's tests by dispatch (rule 14's residual) and do not fail an entry on them.
