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
