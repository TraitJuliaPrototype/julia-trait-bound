# 2026-12-06, afternoon: closing the work on fully typed mode and strict mode

The user, on the list of what was left (T-100's cycle, GT-2, T-129's definition part, T-109, C-31's threads part,
GT-16): "Do this and keep working on it until everything is closed. Have a Fable agent review plans for large work. Go."

Every build, gate run and probe ran on a compute node (`tools-local/onnode.sh`); logs in `.agent-logs/` and
`experiments/implementation/w190/`.

## GT-2 closed

A profile of strict mode's load (`w190/load_profile.sh`, `logs/profile-a/`) put strict mode's 46 ms in
`_strict_at_load!`, in `apply_generic_reach`: the load path ran through dispatch and was compiled at each load. With it
compiled into the library's image (precompile statements, `contract`'s result typed, a loop for a closure,
`_kept_check_result` without the compiler's `specialize_method`, which gate n36 flagged), E-558 gives +0.5 %. The lesson:
a check's cost at a load can be the checker's own code, not the checks.

## T-100 and T-109 retired

- T-100: a recursion cycle with a method in fully typed mode shares its members' faults: all members' optimization
  passes first, the faults merged, then the checks placed (`finish_cycle`). The library's `_build_sites` walked the
  parents' map of a cycle forever: a visited set.
- T-109: the build's `max_args` settings applied for the check's duration; added functions defined as written (the
  reference says so); `FullyTypedReport.refusals` against a real build's errors on 13 programs (E-561): all agree. The
  first comparison found 0 build errors: the apps had no `@main`, and the build log's format is "Error #n:" blocks,
  each error listed twice. `closed_check` runs the member queue, as the build's process does.

## C-31's threads part: narrowed, after a chain of findings

The gate (n70) first failed with thread 1's result wrong too. Each step was traced (`JL_MEMBER_TRACE`, removed after),
not guessed:
1. A failed check invalidated code from the latest world on: a task in an older world (each top-level `@spawn` defines
   a closure, so a method) kept the code compiled as if the member passed. The same pattern in the dispatch cache's
   entries (`member_hook_uncache`). Rule: a failed check is no change of the world; what rested on it ends in every
   world (ranges made empty).
2. The per-instance pending flag missed an inlined caller: the wait is for the queue, not for an instance.
3. A check in progress has taken its pairs out of the queue: the wait reads a count of running checks.
4. Code becomes callable at three points, not one: the end of inference, the JIT's lazy entry
   (`jl_fptr_wait_for_compiled`) and a constant return (`jl_fptr_const_return`, set when the instance is filled). The
   probe's `f70` inferred to the constant 2.
5. "Inside a check" was per thread; a check that sleeps yields its task, which may resume on another thread: it is the
   task's state.
6. Waiting at the new points drained the queue anywhere, running hooks inside the library's own work, and waited
   forever on members noted by inference no drain follows (`infer_return_type`): gates n26 and n49 failed or hung. Only
   the outermost inference drains; the other points wait only while a check runs or a task between its inference and
   its drain holds noted members.
7. Gate n26 then failed in half its runs with `OutOfMemoryError` at a call: caught in gdb at `ijl_throw`, the list of
   tasks inside a check had a huge length. It was a static global holding a Julia array, which nothing rooted for the
   GC (`JL_GLOBALLY_ROOTED` only informs the static analyzer). Rooted in both collectors' runtime roots. An audit of the
   design's globals in `gf.c` marked so: every other one is rooted by the collectors or by a binding.
The residue (code run from inside inference, a finalizer or with a runtime lock held does not wait) is C-31's row now.
One hang of the probe n70b with one thread, in the first run after a build, was not reproduced in 24 runs; the unrooted
array of step 7 is a likely cause, not shown.

## T-129's definition part: a plan, reviewed three times

The first plan (a forward index of each check's cone, a judge with a view) was reviewed by a Fable agent: rework. The
second (R0 a plain instance, R1 the runtime's ending list, R2 a reporter) was reviewed again: revise, with a shape. The
third follows it: S0 (a supertrait's operation had no declared result in the library: a bug today, fixed first), R0 an
instance of each checked call under the owner `:member_check` with the serving instance as its edge, R1 a runtime
callback, R2 a reporter until its gate is 0. The reviewer's addendum: nothing blocks R0 and R1; five corrections, taken.
The count that decides R0's serving instance: 41 of 41 within on TraitTables with TraitCSV; TraitMakie and the ODE port
next (E-559 (a)).

## GT-16

Stays a tension for the user's synthesis: fully typed mode raises exactly where a build refuses, at the build check's
cost; nothing an agent can close.
