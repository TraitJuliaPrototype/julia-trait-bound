# 2026-12-06, morning: closing deviations

The user: "Let's not tackle all of this right now. I want you to close as many remaining deviations as you can."

Every build, gate run and suite ran on a compute node (`tools-local/onnode.sh`); the logs of the node jobs went to a
workspace directory, since a node does not see the login node's `/tmp`.

## Retired

- **C-31, its `invoke` part** (julia `next` 646f420027): an `invoke` of a method at a set asks the member hook at its
  miss, at the method it names; inference notes the member for the compile queue and leaves an `invoke` whose check
  failed to run time. Gate n24 case (6). The row keeps the threads part: another thread can run compiled code before
  the queue's check of it ends.
- **T-101** (TraitWorld a18e6e1): `@enforce_concrete_only @trait_module` makes every trait the module declares after
  it ask for all its parameters and `Self`; methods ask one by one.
- **T-105** (TraitWorld a18e6e1): `@trait` refuses an operation whose result names a parameter no equation of `Self`
  defines while an input is neither stated in the receiver's type nor named by another argument. The check first went
  into the method made for a default only; an operation without a default makes no such method, so it moved to every
  operation (`_check_inputs_fixed`).
- **C-88** (d): the bit `closed_after_load`, `jl_set_closed_after_load`, `jl_any_closed_after_load` and the modules'
  loaded marks removed; Base's end-of-build invalidation runs unconditionally; the walk switch stays, stated in
  compiler §5.5 as a control for measurements. Gates n18 and n20 no longer call the removed functions.
- **C-38**: a set's candidates are ordered by their declarers' packages, by name, then by declaration. The first key
  built was the reference's, the declaration's file and line (the membership's method took the template's before, so
  every entry tied; it now records the top-level statement's `jl_filename`/`jl_lineno`). Gate n22 failed on it: a
  declaration made by `@eval` of a bare call carries `none:1` and sorted before the located ones. The pattern: any
  generated declaration has no location, so a location is no key for an order that must not depend on how code is
  written. The declarer's package is always known and independent of load order; the reference changed to it
  (alternatives §2). The method keeps its file and line for reflection. Gate n68.
- **C-49**: a change of a module's option clears the policies cached on its methods' instances (a per-module mark,
  reusing the byte the loaded mark freed, says whether any was cached); the code compiled before keeps its own. Gate
  n69. Refusing the change was set aside (alternatives §4): Revise re-evaluates modules.
- **Gate n36** names `_check_inputs_fixed` among its exceptions, with `_equation_value_method`'s reason: a part of
  `@trait`'s expansion.
- **T-108**: `Base.Experimental.entrypoint(mi::MethodInstance)`; the library no longer pushes into the compiler's
  internal list. A change to Base, flagged in its decision row: an added method of an experimental function.

## Looked at, left

- T-156: the refusal at a box would need a value of `A` to raise the `MethodError` of the call at `A`.
- C-47, C-51, C-77, C-79: folding at further sites of inference; each a compiler change with its own risk, for the next
  round.

## Fully typed mode and strict mode (the user: "Let's tackle the work on this that you listed in the answer in any order you like.")

The gaps named in the answer on how the two modes relate: T-100, T-109, T-112, T-122, T-129, and a report of the
pirates fully typed code rests on.

- **T-100, narrowed.** A probe (`experiments/implementation/w190/t100_probe.jl`) found the one case left: a value
  typed `Any` passed to a method with one method, which specializes. Inference sees a covering match and sets no
  `nodyncall`; Julia's optimizer leaves the call to dispatch (vanilla v1.13.2 too, `t100_typed.jl`), and the build's
  check refuses it. The fix at the rule: `nodyncall` is read from the optimized code as well (julia `next` a57b8ea42c).
  Left: within a recursion cycle the members share their effects before they are optimized.
- **A wrong statement in three references:** "a value typed `Any` passed to a function with one method" was the
  example of a call settled only when closed. Neither the build nor its check resolves it. The example is now an
  operation called at a value typed `Any` (a decision marked mine; alternative: compile a specializing method at
  `Any` in a closed build, a change to Julia's compile policy for every call).
- **T-122, retired; the pirates' report.** `fully_typed` keeps the session's run-time sites the build resolves
  (`session_sites`; `isfullytyped(r; session = true)`), and lists the calls at a pirate's method; `verify_main` lists
  them too, as facts §11.3's lint says (its report had no such field). Found on the way: a call inference folds to a
  constant leaves `nothing` in the IR with the call's info; the pirate's note reads the info.
- **T-112, retired.** The check before a pirate's membership skipped every replay without one signature and did not
  see a redeclaration's ended entry. Both now read as the runtime does (`_membership_violation`, `_redeclared_fact`);
  a test refuses a pirate's redeclaration before it exists.
- **C-103, retired; T-109 narrowed.** `Base.invokelatest` is Core's builtin, so no method can be laid over it: the
  build script's rebinding is the closed rule for a call in the latest world, now in the compiler (inference and the
  inliner). T-109 keeps `max_args`, the three functions defined in the session's Base, the lists not compared, a
  package loaded from source, and a family's member.
- **T-129, narrowed.** At an image's load strict mode reads each checked call's kept instance (`_kept_check_result`)
  and infers again only where validation ended it. E-558: TraitTables with TraitCSV under strict mode +17 % (E-516:
  +40 %); all 25 checked calls answered by kept instances. GT-2 stays at 17 %, its rest not located (to profile).
  Left: a definition below an operation's body is not seen; judging it before it exists needs an interpreter whose
  method table holds the method under definition.
- **Tests and gates:** `test/fullytyped.jl` declares its pirate's packages at Main's top level: the suite runs each file
  in a module of its own, which makes two modules in it one owner.
