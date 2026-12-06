# 2026-12-06, evening: measuring everything that needs measuring

The user, after the ports' session numbers were asked about: "Measure everything that needs measuring."

All runs on a compute node (`tools-local/onnode.sh`); logs in `experiments/implementation/e564/logs/` and `w159/logs/`.

## E-564, in three passes

1. On `next` 7abef35434 and TraitWorld 313c7bd. `env.sh` sets `JULIA_NUM_THREADS=4`, which E-550 did not (one thread): the
   first pass ran with four. Kept as `*-t4` logs. (GNU `nproc` prints 1 inside a job because env.sh sets
   `OMP_NUM_THREADS=1`; the job has its 8 cores.)
2. The same with one thread: the forks' imports 1.58–1.64 s against E-550's 0.90 s. Profiled, not guessed:
   `load_profile.sh` with the library's classes first put 0.9 s under the library's records at each load, all of it
   compiling; `check_profile.sh` with stacks found `_kept_form_sigs`; `--trace-compile` showed `in` and `push!` of a
   `Set{Tuple{Any,Int,Bool}}` compiled once per operation's function. A tuple that holds a function is typed by it.
   Fixed in TraitWorld 209da1e (`_first_op_key!`, a loop); imports 0.73–0.79 s; gate n75 against recurrence.
3. On the final heads (`next` 7334021510 with open issue 268's fix by an Opus agent, TraitWorld 209da1e): the table in
   the registry row and the evidence. The forks 2.27 s; upstream by facts 7.0 s, 2.7–2.9 s with the store; vanilla
   12.1 s; pandas 0.70–0.73 s. The store adds little for the forks (2.21–2.32 s under `all`, filled).

## Open issue 268 (an Opus agent)

The cause was `hasmethod`'s session guard (compiler §4.8) applying in closed builds, where §7.6 makes members final;
found by reading the code and confirmed by evaluating the changed tfunc into a session's compiler (the freeze's library
does not load on the head, so no split by trees). Gates n73, n74. All five programs build with 0 errors (E-565).
