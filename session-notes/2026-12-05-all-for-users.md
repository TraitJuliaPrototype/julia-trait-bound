# 2026-12-05: the setting `all` for users, Q-3 (a), `e547` merged

The user asked what "all the world by facts" would look like for people who download the patched binary and try it on their own packages. The answer, from the evidence: faster first calls and almost no invalidation; slower run-time code where it is not fully typed; `@inferred` tests see `Any`; the merged binary could not give the experience (25 s start without a system image of its own). Then the user: "On Q-3 I agree with option (a). Implement it, merge e547, and make all available to the user."

## What was done (julia `next` 0561dbcddb → 6555e72160)

- The merge of `e547` (321f1c5d39); the call site's memo off by default (63d090b06d).
- `--compile-by-facts={no|all}`, the system image `sysfacts` written by the build, the image swap for the default image (given or not), caches in `compiled/v1.13-facts`, `julia_cmd` passing the flag, the traced sessions of the image under the setting (902ce667a6, 0bc0795d72, 2887db21bf).
- Base owner-only, the census's 118 names public (a268ec0f54).
- Two failures, each fixed at its rule:
  - `n36_library_deep` failed: Base's internals owner-only in the product setting gave the library's code edges into Base's plain code at abstract signatures (42 of 350 instances out of the deep class). Rule: ownership makes a call a fact only where the owner's code is compiled by facts (4a39b676e4).
  - The start under `all` compiled four signatures again: the compiler's plain calls into Base, kept without machine code by the writer under `all`. Rule: an image keeps machine code for each policy of code it holds (6555e72160). The four hardcoded statements tried first compiled code by facts and were removed. `sysfacts` grew 257.6 → 289.8 MB; start 0.25 → 0.22–0.23 s.
- E-553: the gates 97 and 9, the library's suite; the start; the first precompile under `all`; upstream's digests equal; the session 8.2–8.3 s against plain Julia's 13.8 s and pandas' 0.59 s.

## Not done

- The ODE port's suite, the forks' session check and NetworkDynamics on the new head.
- Run-time speed of type-unstable code under `all` on this implementation (BaseBenchmarks: the October library only).
- The W-19 patch series does not carry rows 211–226.
- `try.sh` with the `up-all` setting is not run from fresh clones.
