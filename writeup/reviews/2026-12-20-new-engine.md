# Review: the new engine (stages ne2 and ne3) and its Julia change

**Status:** review, 2026-12-20. A fresh Opus reviewer, in the main session's direction, alone (no agent of its own).
Reviewed: TraitWorld `ne3` a141563 (`unified..ne3`: `src/bounds.jl`, `src/bounds_workload.jl`, the line in
`src/package.jl`); julia `ne3` f5889f50ce on `next` d5d6167518 and `up/28-conditional-change-interp` d51f2a991d;
experiments `ne2` 0a3cadc0, `gt39b` b1c625bb, `ne3` ab63da68; the design repository `ne3-writeup` 356c787 against
`main` ab1378d. The probes: experiments branch `ne-review`, `implementation/ne-review/` (README, logs), E-658 and E-659.
Every probe ran on a compute node on the stage's built trees, read only.

Each finding is marked **verified** (a probe, a log or the code read at the place named) or **reasoned**.

## Verdict

- **The Julia change: merge.** Its default is exactly the lattice's rule, its shape is upstream's (§C).
- **The engine: not as it is.** It merges behind its switch after the changes listed under "What blocks the merge".
  - In two hours of probes, the engine accepted 11 rows of the shapes of the Fable review's §5.1 whose programs fail at a
    type under the bound, plus a 12th whose program raises a `FieldError`. The present check refuses 11 of the 12 (E-658).
  - The design's claim "soundness is the pass's construction" does not hold for what is built. The holes come from
    three rules of the engine, each small to fix: Julia's own transfer functions decide wherever the engine's table does
    not, the split's arms are read at abstract types, and the module's own calls left to dispatch have no rule.
  - It also has no edit path with the switch on, and its tables are not kept per world.
  - The switch is not free while it is off. Every user of the library pays the workload: 14 s more at the library's
    precompile and an image 29 % larger. Every process that loads the library pays the interpreter's methods: open issue
    322, 0.87 s at its first native inference from the latest world (E-659).
- **Accepted that must be refused** (each fails at run time at a type under the bound):
  - `T === Int`; `typeof(x) === Int`;
  - `v isa Vector{Int}` at `v::Vector{T}`; `(x, 1) isa Tuple{Int,Int}`; `x isa B` at `x::A`;
  - `x::Integer`, `W7{T}` and `fieldtype(T, 1)` at the stand-in, after which the rest of the method is dead;
  - the own function's arm at an abstract type (a call `hn(::Integer)` at `Real`, a field read);
  - `Any` above `max_methods` feeding the module's own call;
  - the same module accepted in a later world after being refused;
  - an edit after the module's end;
  - Z1's caller, once a passing module is checked between.

## A. False statements about what is built or measured

**A1. "Soundness is the pass's construction … No branch folds at the stand-in alone; nothing is evaluated there; no
layout is read"** (the design §3; §2's second transfer function: "`isa`, `===` and `<:` at a stand-in are decided only
where the answer holds, or fails, at every type under the bound"). **False. Verified** (E-658, `logs/probes-r1.log`,
`logs/rows-r1.log`).

| row | shape | bounds engine | present check | run time |
|---|---|---|---|---|
| RS1 | `T === Int ? "an int" : 1`, result `::Int` | accepts | refuses | `rs1(1)` raises (`convert(Int, ::String)`) |
| RS2 | `typeof(x) === Int` | accepts | refuses | raises |
| RS3 | `v isa Vector{Int}` at `v::Vector{T}` | accepts | refuses | raises |
| RS4 | `(x, 1) isa Tuple{Int,Int}` | accepts | refuses | raises |
| RS5 | `x isa B` at `x::A` | accepts | **accepts** | raises |
| RS6 | `y = x::Integer`, then a test | accepts (result `Union{}`) | refuses | raises at `Int`; `TypeError` at `String` |
| RS7 | `W7{T}` with `struct W7{X <: Real}` | accepts (result `Union{}`) | refuses | raises at `Int`; `TypeError` at `String` |
| RS9 | `fieldtype(T, 1)` | accepts (result `Union{}`) | refuses | raises at `Complex{Int}` |

- **The pattern:** where the engine has not overridden a transfer function, Julia's own answers at the stand-in's
  identity, and the stand-in is a concrete type. Five ways:
  - `===` between two constants: `builtin_table` returns `nothing` when both arguments are `Const` (`bounds.jl`, the
    `===` branch), so `T === Int` folds to `false`;
  - `typeof(x)` folds to `Const(Opaque{1})`;
  - a type test whose value's type *holds* a stand-in but is not one: the table types it `Bool`, but the override of
    `abstract_call_builtin` acts only where the value *is* a stand-in. Julia's `isa_condition` then forms the branch's
    type as the intersection at the stand-in, `Union{}`, so the branch is dead and never read (RS3, RS4);
  - a test against another variable's stand-in falls to the same default (RS5);
  - `typeassert`, `apply_type` and `fieldtype` are typed `Union{}` at the stand-in, so the rest of the method is dead
    and an entry whose result is `Union{}` skips rule 10.
- **The rule that produces it:** the table of builtins is a deny-list (`FIELD_BUILTINS`, `BY_METHODS`, `isa`, `===`,
  `<:`, intrinsics), and everything else defaults to Julia at the concrete stand-in. The present check's FT-S1 was
  "default deny at open values".
- **The fix at the rule:** default deny.
  - Every builtin whose arguments hold a stand-in is answered at the generalized type (`gen_of`: the stand-ins as type
    variables under their bounds), or is "not yet".
  - A builtin that is `Union{}` at the stand-in and not at the generalization is a fault ("raises at the stand-in, may
    return under the bound", the present check's message).
  - A `Conditional` at a value whose type holds a stand-in is formed at the generalized type, or not formed at all.
- **The tool:** `audit_mt.sh`'s pattern, over `tfuncs.jl` and `abstract_call_known`'s special cases. It lists every
  transfer function that can decide at a concrete type against the engine's table.
- RS5 is a hole of the present check too: an open issue for both engines.
- Direct `Core.sizeof(T)` (S8) and `isdefined(T, :instance)` (S10) are refused: those hold.

**A2. "The module's own function: … every method that may take the call …, each at the stand-in narrowed to what its
signature asks (the type itself where concrete, a fresh stand-in under an abstract type …)"** (the design §2, the
header of `bounds.jl`). **False where the variable occurs once. Verified.**
- `narrowed_spec` reads the shape of `typeintersect(gen, m.sig)`. Julia simplifies a variable in one covariant place
  away: `typeintersect(Tuple{F, T} where T, Tuple{F, Real})` is `Tuple{F, Real}`, checked on julia `ne3`. The arm is
  then read at `Real` itself, as plain Julia reads it. No rule of the engine applies there:
  - RN1: `gn(x::Real) = hn(x)` with `hn(::Integer)` only, called at an unbounded `x`, is accepted, and `n1(1.5)` raises;
  - RN2: a field read in the arm is accepted, and `n2(1.5)` raises `FieldError`.
- The present check refuses both, at `Opaque_…_under_Real`.
- This is the class of T-181 and T-183, which the Fable review's §5.1 listed: a callee read at the abstract type, not a
  stand-in. The engine brings it back.
- The workload's own `wl_lookup` is this case.
- Fix: build each arm by substitution. At each place of a stand-in `S`, the arm's type is `typeintersect(bound(S), the
  method's type at the place)`: a concrete type as itself, an abstract type as a fresh stand-in under it, anything else
  "not yet". Never read the intersection's shape.

**A3. "Every must-refuse row refused but Y6"** (E-650, E-657, the design's status, Q-2). **True for the runner,
overstated for the engine. Verified.**
- **Four rows are refused at their edit only because the runner calls `check_bounds` again:** L1, X16, U7 and Z9
  (`ne2/corpus.jl`; ne1's README says so).
  - The engine has no edit path. With the switch on, `_package_check_at_end` returns before `_PACKAGE_CHECKED` is set,
    and the engine records no reach, so a later method is never checked.
  - E1, L1's shape: the edit is accepted with the switch on, and `pickl(1)` raises; the present engine refuses it.
  - This is a "not yet" that accepts.
- **Z1's refusal rests on the row before it.** `PASSED` and `RESIDUALS` are keyed by `Base.moduleroot`, which is `Main`
  for every module the corpus, the gates and a session define. RO1 is Z1 with a passing module checked between: the
  caller is accepted.
- **Ten rows are refused only as "not yet"** (by each row's listed faults in `ne3/logs/corpus-r1.log`): N3, X14, X17,
  X2, X3, X5, Y1, Z1, Z10 and Z2; G1 of fta2's rows too. The corpus does not show that the engine decides them.
- The corpus therefore shows the engine refusing about 61 of the 75 rows for their own reason. The claim should say so.

**A4. "At a module's end while an image is written, the bounds check leaves nothing in the world as the present check
does"** (the decision log §19, stage ne3; the design §5). **False. Verified.**
- After the drop, 223 method instances at stand-ins stay: `ne3/logs/left-odecore-r1.txt`, "after drop: method instances
  968, at a stand-in 223".
- The package's image is 18.6 % larger than plain's (E-655).
- The present check's same trace is deviation T-194. The text should cite it, or a row of the engine's own, not "nothing".
- In a session `drop_code!` does not run (`check_at_end`: only where `jl_generating_output`). The check's code instances
  stay there, and so do the lookups' validity instances as backedges on method tables: one per distinct signature, never
  taken out but by invalidation. By design (the verdict cache), but traits §14.1's invariant then holds for the image
  only. **Reasoned** from the code.

**A5. "`check_bounds(M)`: the verdict of each entry, and of each method of the module reached through a function
barrier"** (the docstring; E-651's "methods (entries and barriers' callees)"). **False. Verified** by reading.
- `st.barrier` is never pushed to.
- `collect_notes` and `link_callees!` are never called.
- `reach_notes` never fills `callees`, so `BARRIERS` is always empty and the barrier loop is dead code.
- Not unsound by itself (a method behind a barrier is read at the box in the caller's pass). Remove it, or build it.

**A6. Gate n36's count.** Open issue 323 and E-657 say "91 of the library's instances … outside the class and behind
no run-time site". The gate's failing set is 84: `n36-r2.txt` line 29, "OUTSIDE 84 … named exceptions 7"; 91 is
`BY PATH … other`. Minor. **Verified.**

## B. The other probes asked for

- **The verdict cache** (keyed by world, `cache_of(world)`): a verdict is never served across worlds. **Verified** by
  reading. The engine's other tables are global and not per world: `NARROWED`, `GENERALIZED`, `FRESH`, `PLACES`.
  - W1: one module is refused, then **accepted in a later world with nothing of it changed**, and accepted again after
    `reset!`. A narrowed arm's fresh stand-in, cached in `NARROWED`, is not in the later world's `bound`, so the arm is
    read at a concrete type the engine does not know as a stand-in. **Verified.**
  - Fix: keep those tables in `cache_of(world)`, or register every stand-in a cached arm holds.
  - A later method or membership ends a lookup through the validity instance's backedges, as built. **Reasoned.**
  - Nothing calls the check again after an edit (A3).
- **`max_methods`:** above the limit, `Any` hides a fault; it does not only refuse more. **Verified.**
  - RM1: `first` at a field of `Union{Char,Float64,Int,String}` (4 methods, above 3) feeds `gsym(::Symbol)`, and the
    row is accepted. Its control M1c, a two-member union, is refused: "no method takes the call".
  - The mechanism: the module's own function at a non-concrete argument has no rule for a call left to dispatch. G1 is
    accepted by `check_bounds`; the module's end refuses it by rule 6 for `Vector{Any}`, not by the engine.
  - The design §2 says "calls left to dispatch in the module's own code are read from the lookup itself". It is built
    for other owners' functions only (`settled`).
  - Fix: `settled` (one covering method per split) at the module's own function too, at every argument that is neither
    open nor concrete.
- **The stop at other owners' functions.**
  - A declared call is typed by the compiler's package mode (`dflt()`), the callee never read. **Reasoned.**
  - An obligation at concrete types is typed by Julia's own result. **Verified** (M1c, the workload).
  - Rule 14's residual at an open value is typed at the bound, and "not yet" where the result is not concrete.
    **Verified** (the corpus).
  - Another package's undeclared function at an open value is a fault (X16, ODECore's two). **Verified.**
  - Two holes:
    - an obligation on Julia's code is trusted at any argument types that are settled, abstract ones included
      (`getproperty` at `Real` in RN2's arm);
    - "another package's check passed" is `PASSED[moduleroot]` (RO1).
- **The no-method rule at a box in a method at kept forms:** U1 refused. **Verified** (the corpus).
- **`applicable`:** H1 refused. **Verified.** `hasmethod(sin, (T,))` with the types as a tuple value is not an open
  value: it is typed `Bool`, both branches are read, and no fault is noted (A1 of the probes). Not unsound; a deviation
  from §2's "a test by methods is a fault".
- **"Not yet" refuses:** `verdict_of` and `passes` refuse every entry with a "not yet" fault. **Verified** by reading.
  - `fault!` drops every fault noted in a frame that is not the module's own (the library's machinery read at a
    stand-in). Those frames' calls are typed at the bound, so this is no hole by itself. **Reasoned.**
  - The "not yet" that accepts is the edit (A3).
- **The claimed results reproduce in the logs.** **Verified** by grep:
  - the corpus: 44 + 28 + 1 must refuse, 20 + 4 + 3 + 2 must pass, `rows: 93 of 103`;
  - `TableCore` 11/3/7 and `ODECore` 45/4/79 (`ne3/logs/cores-r1.log`);
  - E-655's twelve runs (`gt39-*-r1.txt`);
  - E-656's 27.7 s and 41.8 s, 19.67 MB and 25.44 MB, 9.76 s and 1.53 s (`image-r1.txt`);
  - 323's 97 (`grep -c 'ended:.*BoundsInterp'`);
  - 322's 1,318, 216, 171, 122 and the 46 native instances in the library's load section;
  - the Compiler tests as vanilla (`oracle-runs/ne3-base/summary.md`).

## C. The Julia change

- **The default is today's behaviour. Verified.**
  - The new method forwards to `conditional_change(𝕃ᵢ, currstate, condt, then_or_else)` unchanged.
  - The two sites in `typeinf_local` are the only callers.
  - Base's `Compiler/inline` (358 4 362) and `Compiler/inference` (1846 10 1856) are as vanilla; only `ambiguous` and
    `detect_ambiguities(Base)` differ, as `next` does (304).
- **The shape is upstream's.** The interpreter comes first and the lattice is still passed, as `abstract_call_builtin`,
  `builtin_tfunction` and `concrete_eval_eligible` take it.
- **For the upstream patch:** add a test to `Compiler/test/AbstractInterpreter.jl` (an external interpreter that keeps
  a refinement the default drops).
- **An aside, upstream's own:** `then_or_else === :then` in the lattice's rule compares a `Bool` with a `Symbol`, in
  vanilla too, so the `@isdefined` refinement branch is dead.
- Merge it alone, now.

## D. The workload, n36, open issues 322 and 323

- **Tables restored:** every constant `Dict`, `IdDict`, `Set`, `IdSet`, `Vector` and `Ref` of the library's modules.
  **Verified** by reading. The check's code instances are dropped. The stand-in types the workload makes
  (`opaque_under`) persist where the workload module's method instances at them are written. Minor. **Reasoned.**
- **323 confirmed:** 97 of the workload's instances are ended at `ODECore`'s load by ForwardDiff's `promote_rule`
  (`invload-odecore-p2.txt`). **Verified.**
  - Its root is in `next`'s compiler, not in the engine. The same `promote_rule` ends `closed_inputs_differ(::Any,
    ::Any)`, `closed_candidates(::Any)` and `abstract_call_gf_by_type(::DefinitionCheckInterpreter, …)`, and the engine's
    instances are ended because they reach them.
  - The issue's proposal is right: type those compiler functions at their own types.
- **n36: the named exception is not principled as worded.**
  - The gate protects one property: no unrelated load ends the library's code (G2 for the library). 323 shows that this
    code is ended by an unrelated load. An exception that makes the gate pass would hide the very cost 323 measures.
  - Facts §6.4 says the compiler is compiled plainly and runs in its own world. It does not say that plain compiler
    code is in the deep class. The engine's overrides run in the latest world, not the compiler's.
  - What an exception would have to say:
    - the excepted set exactly: methods of `Base.Compiler`'s functions at the library's own interpreter type, and the
      library's functions reached only from them;
    - that this code is outside G2 by design;
    - its measured cost, 323's figure, as a tension (a GT row), with a gate that pins the set's size.
  - The better end: the set made fully typed (the engine's state has `Any` fields, `IdDict{Any,…}` tables and an
    abstract `inner::MethodTableView`), or the interpreter moved into the compiler, after which n36 needs nothing.
- **322 confirmed, and a smaller principled fix exists. Verified** (E-659, `logs/worlds-r1.log`).
  - After the library's load, a first native inference from the latest world compiles **0.87 to 0.88 s**.
  - Through `Base.invoke_in_typeinf_world`, it compiles 0.019 s, as without the library and as `next` with `unified`.
  - The library's own rule already calls inference in the compiler's world: `checkinstance.jl:74` (native inference),
    `implement.jl:626` and `standin.jl:745`. `Bounds._julia_rt` calls `CC.typeinf_ext` and `CC.typeinf_type` directly.
  - Following that rule removes the native share of `ODECore`'s precompile trace: `typeinf_local(::NativeInterpreter)`
    1.55 s, `handle1` 0.50 s, the finish 0.1 s.
  - Moving the interpreter into the compiler remains the fix for the interpreter's own instances.
  - 322's (b), the native code reading the frame's interpreter at its own type, covers only the 46 native instances.
  - `fullytyped.jl:449` also calls `typeinf_type` from the latest world. With the engine's methods loaded, `fully_typed`
    pays the same compile with the switch off. **Reasoned.**
- **The workload's cost: not acceptable while the switch is off.**
  - Every user pays +14 s at the library's precompile, +5.8 MB of image, and 322 at load (with or without the workload).
  - A principled condition: the engine and its workload loaded only where the switch is on. Either a compile-time
    preference, so that the image is keyed by it (an environment variable is not), or the engine as a package of its
    own that the switch loads.

## E. The cost claims and K3

- **The numbers are what the logs say. Verified** (§B).
- **The comparison is not like for like.**
  - E-655 and the GT-39 row set the engine's ×1.6 and ×2.4 beside the present check's ×3.5 and ×9.1.
  - The engine decides 49 of `ODECore`'s 128 entries (79 "not yet") and 14 of `TableCore`'s 21, and it is unsound on
    the shapes of A1 and A2.
  - A sound default-deny table and arms at stand-ins will read more than the engine reads now.
  - The figure should carry the verdict split beside it, and say it is the cost of an incomplete engine.
- **`ODECore`'s +8.6 s**, located:
  - the check's line, 6.9 s, of which 5.3 s compiling;
  - in the trace: native inference 2.15 s (322, removable by the compiler's world, E-659), the interpreter's own code
    0.86 s (323), Base's dictionary functions per type value 1.2 s;
  - about 1.7 s lie outside the check's line and are not located.
- **K3 and precompile time: inconsistent.**
  - Q-2 asks a go or no-go on K3 per entry (38× on `ODECore`). It was written before E-655 and not updated.
  - The GT-39 entry and its evidence row use precompile time.
  - The user's statement that precompile time is the cost that counts is in no decision row.
  - Record the user's words. Restate the question, under a new ID, on precompile time: `ODECore` ×2.4 against plain,
    ×9.1 for the present check, with the verdict split. Keep the per-entry factor as a diagnostic.

## F. The write-up

- **Q-2 reuses a closed ID** (rule 4 of `CLAUDE.md`). Q-2 was used twice before: the ledger, `issues-closed.md`, lines
  843 and 991. Q-1 to Q-4 are taken; the question is Q-5. Fix its uses: the design's status and §5, the ne2 decision
  row, the ne2 session note's line is history and stays. **Verified.**
- **Compiler §11's line** "the library's package check keeps a stand-in's refinement": it is the bounds check behind
  its switch, not the package check. Its status "Implemented" holds only once julia `ne3` merges with it.
- **Chronology in current documents:**
  - Q-2's "The stop rule was stated for the first stage's pass";
  - 323's "The stage did not repair it (its stop rule)";
  - the queue's "built on julia and TraitWorld `ne3`" (the lint's one new history hit).
- **The lint** (`doclint.py` on `ne3-writeup` against `main`):
  - 5 new `to-arch` hits in the open issues, links to `plans/2026-12-19-fta2-bounds-check.md`, which is not in the
    lint's `LIVE` list. Add it.
  - 1 new history hit in the queue; the registry's dates as expected.
  - 1 broken link fixed.
  - This review adds the registry's rows E-658 and E-659 and one `to-arch` link to itself.
- **Numbers tied to logs:** the sample in §B matches. A6 is the one imprecision found.

## What blocks the merge

1. **Soundness, each at its rule, with the review's rows added to the corpus** (`experiments/implementation/ne-review/rows/`):
   - (a) default deny at a stand-in: builtins and type tests answered at the generalized type, a `Conditional` at a
     type that holds a stand-in formed there or not at all, `Union{}` at the stand-in alone a fault (RS1 to RS4, RS6,
     RS7, RS9);
   - (b) the split's arms at stand-ins, by substitution (RN1, RN2);
   - (c) a call left to dispatch at the module's own function (RM1, G1);
   - (d) the engine's tables per world (W1);
   - (e) "a package whose check passed" keyed by the checked package, not `moduleroot` (RO1).
   - RS5 also fails the present check: an open issue for both.
2. **The edit path:** with the switch on, a method defined after a checked module's end is checked; or the engine
   refuses to be switched on until it is. A "not yet" may not accept.
3. **The cost while the switch is off:** the workload and the interpreter's methods loaded only where the switch is on
   (322 at load, +14 s, +29 %). n36 then holds for the library as users get it.
4. **The write-up:**
   - A1 to A5 corrected;
   - Q-2 renumbered;
   - the user's word on precompile time recorded and the question restated;
   - E-655's figure given with its verdict split;
   - `_julia_rt` in the compiler's world added to open issue 322's proposals.

Not blocking: the Julia change, which merges on its own.
