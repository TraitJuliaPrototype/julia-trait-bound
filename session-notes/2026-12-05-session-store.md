# 2026-12-05: the store across sessions (W-178)

The user, after E-554 (under `all` 5.8 of 6.6 s of a REPL session's compiling is deep-G2 code compiled again in every session) and a reminder of what the design says about the cache across sessions: "Build it. Make a detailed plan and have a Fable agent review the plan. Then implement it yourself without further agents."

## What happened
- The plan (revision 1, 015d4d4) and a Fable review (one blocking, nine major findings; probes showed the vehicle works: a first `sort!` 0.03 ms against 150 ms with an entry). Revision 2 took every finding; the reviewer's principled step became the shape: the list is the store, keyed by packages without build ids, the image its cache per set of builds.
- Built in julia `next`: 3eb54c7e98 (runtime recording, `base/sessionstore.jl`, hooks, off in the build), e5cc147d17 (no root naming `Main`). Two faults on the way: the store's state decided in Julia's own build was kept in the image (reset in `init`); `SimpleVector` unqualified in the loader (the image restored, its code never inserted).
- Gates `n61`–`n64`; the gates (101 and 9) and the library's suite pass.
- E-555: the REPL session's second run 2.89–3.07 s against 8.39–8.57 s with the store off, 13.84 s plain Julia, 0.59 s pandas; still compiled 1.54 s (0.63 s outside the deep class, 0.23 s PE-32's class, 0.18 s the session's own code).

## Not done
- The store's lifetime across package updates is not exercised.
- The product setting with the store on; the content key (F-27, C-52).
- The ODE port's suite, the forks' check and NetworkDynamics on the new head.
