# Review of stage `keep` (E-984): what a program's check keeps

Julia 711aa2ec6f, library 56ea5ba; the base: Julia fcec20aeef, library f665c26. Probes and logs are in this directory; `ARM=stage|base` selects the build.

## Verdict

**Merge after three repairs: 950, 951, 952.**
- 950: the check does not end on small recursive programs. The stage's own.
- 951: a kept "yes" where the check from nothing says "no". The stage's own.
- 952: an accepted trimmed binary that dies with a `MethodError`. The base has it; it is the same gap as 951, and one repair closes both.

Not stopping: 954 and 955 (both on the base; 955 is a stage of its own), 953, 956, 957.

Does a kept answer always equal the answer from nothing? No: 951. With the notes attached to the answer I found no other case that the stage brings.

## 1. The choice

- **The rule is right:** code that read nothing of the program is every program's, the rest is one check's. Its weak point is that it holds only if every read is noted for *every* holder of the answer. 951 is one that is not. Taking the notes out altogether gives 31 wrong verdicts in 111 generated seeds (`logs/sides-control-*.log`), so the notes carry the whole weight.
- **An image of its own for the checks is right.** Edges end it, and what is damaged, foreign or from other sources is not loaded or does no harm (section 5).
- **The machinery for the hidden recursion: keep it, without the inference in `_reached_codes` (950).** The simpler rule, never keep code in a method cycle nor what rests on it, is sound but dear: of 5115 instances kept for a program over `Keeps`, 1285 (25%) are in a cycle and 2586 (51%) in or above one; for a program with a `Dict`, a sort and printing 1359 and 3003 of 5655 (`logs/cycles.log`). I did not measure how often the machinery acts on real packages. If that is rare, the question comes back.

## 2. Findings

### 950: `_reached_codes` infers without end. Stops the merge
- Case: `hang.jl` (`hang.sh`): `f(t, n::Int) = n == 0 ? 0 : f((t,), n - 1)`, called as `f(1, length(args))`. Four programs: no answer in 200 s on the stage, 1.6 to 1.7 s on the base (`logs/hang-*.log`).
- Wrong: an instance named in an edge that has no code is inferred, with no frame above it, so nothing limits the growing type; its edges name the next.
- Rule: infer again only an instance whose code *ended*, or bound the walk as inference bounds a recursion.

### 951: a kept "yes" that should be "no". Stops the merge
- Case: `local.jl`. `one` and `two` both call `look(v, 1)`; the program is edited to call only `two` and to make a `Pet("a")`, whose `loud` is refused.
- Each answer below is from a process of its own or is asked before anything is dropped (`logs/local-fresh.log`):

| | stage | base |
|---|---|---|
| edited, after the first question | **yes** | no |
| edited, the first question of a fresh process | no | no |

- Wrong: `two` takes the answer at the constant from the inference cache (`return_localcache_result`), which hands on `reads` but not `members_read`, `no_member_read` or `operation_instances`.
- Rule: the notes belong to the answer (the `InferenceResult`). Whoever takes it takes all four kinds, by one function. `fix951.jl` lays this into the running compiler: the case is right, without touching `closed_end_callers!` (`logs/local-stage-repaired.log`).

### 952: a trimmed binary lacks a member's method. Stops the merge; on the base too
- Case: `trim/b1.jl`, `trim/b3.jl` by `trim.jl`: accepted, then `MethodError` in the binary, on both builds. This is finding 871's question for real builds: **yes, it can happen.** `b2.jl` (the second caller not inlined) is right.
- Wrong: the same gap. With the notes attached b1, b2, b3 are right, without touching `closed_invalidate_callers!` (`logs/trim-b-stage-repaired.log`).

### 953: `closed_invalidate_callers!` misses callers by itself. Does not stop
- Also with the notes attached. The caller calls the callee's general code, its edges name only the answer at a constant, and it is inlined itself: `trim/c1.jl`, `trim/c2.jl`, and 15 of 960 generated programs on the base (`logs/rounds-base-notes.log`).
- All 17 binaries are right. From the code: the ended callee is inferred again by its instance, and the call goes through the instance. The cost is a boxed call.
- Rule: follow the calls in the trees, as `closed_end_callers!` does.

### 954: after an edit, the answer in a cycle depends on what was asked before. Does not stop; on the base too
- Case: `edit230.jl`, e.g. the order `1 h2 1 h3 2 7` (`h2`, `h3`: a helper is defined again, to the same code). The answers turn from "no" to "yes"; a fresh process says "no".
- Counts: 471 orders with edits, stage and base the same in each, 279 with a "yes" (`logs/edit230-*.log`); fresh processes "no" 97 of 97 on both (`logs/fresh230-*.log`); 216 orders of three questions without an edit, all "no" on the stage (`logs/orders230.log`).
- Why: `x7` rests on `x2` at constants only, so it rightly survives the edit. `x2` is then inferred outside the cycle, more exactly. The "yes" is sound for the program, but it is not what a build from nothing answers.
- Not the gap of 951: `fix951.jl` changes nothing here (`logs/order230-notes.log`, itself taken with the switch below).
- **I first reported this as the stage's own and as stopping. That was wrong,** an artefact of the switch:

> **Never use `_KEEP_CHECKS[] = false` as a reference inside a session.** A question asked that way infers code of its own beside the kept code. When that is dropped, the callers of its instances end too: part of a cycle's kept code ends and the rest stays, a state no session has. The answer asked with the switch is itself right; every question after it in the process is disturbed. Compare two processes (`sides.sh`).

### 955: members counted from optimised code. A stage of its own; on the base too
- Case: `trim/d1.jl`, `d4.jl`, `d6.jl`: accepted, `MethodError` in the binary, on both builds. In `d4` the optimiser takes the object apart that was the only evidence that its member is made.
- `fixplace.jl` (reads the places before objects are taken apart) makes all three right. Section 4.

### 956: a killed writer blocks the images for up to an hour. Does not stop
- `store.sh`: `writer.pid` stays, and its lock is stale only after 3600 s. Answers stay right; nothing is kept meanwhile.

### 957: the base's check raises a `TypeError` in `closed_caught_type`. Nothing to do for this stage
- 8 of the 300 generated seeds, on the base only (`typeassert, expected Type, got a value of type Core.Const`). The stage does not have it.

## 3. Other ways an answer is taken without its notes

From reading the code, except where a probe is named.

| Way | Gap |
|---|---|
| the inference cache at constants (`return_localcache_result`) | **yes**: 951, 952 |
| the optimiser inlines a constant result | only where it came from the inference cache: the same gap |
| code from the global cache (`return_cached_result`) | no: the edge names the code whose instance holds the notes |
| concrete evaluation; a `:foldable` call at compile time | no: noted (`:final_eval`), with an edge |
| semi-concrete interpretation | no for the notes (the edge is to the general code); part of 955 |
| a cycle's shared result | no (`cycle.jl`) |

I went through every read of members, splits, errors and finality in inference one by one and found no other that is not noted. `jl_member_note_use` has two callers; both test for 1 and 2 by name, so the answers 3 and 4 are safe (C-259).

## 4. For the stage on 955

- **480 generated programs (seeds 1000 to 1479), 12 binaries, all accepted; how many print something else than the session:** stage 26, base 26 (the same ones), notes attached 26, `fixplace` 0, both 0. **So 955 explains all 26, 952 none, and none is left without a cause.** Another 960 (seeds 2000 to 2959) with `fixplace`: 0. The generator favours these shapes; this is no rate for real code.
- **The repair's test,** which must print 0 programs that differ: `tools-local/onnode.sh -c 14 -- env ARM=stage bash <here>/differs.sh 1000 12 40`. `JULIA_TREE` and `LIBRARY` select another build.
- **Where to read the evidence** (judgement from the code; only the reading before objects are taken apart is tried):
  - (a) the inferred code before optimisation, over all it calls: has every place, but frames at constants, interpreted or evaluated ones have no such code of their own, and it counts code later found dead.
  - (b) noted by inference at each statement, attached to the answer: covers frames at constants and travels as 951's notes do. Misses values made by evaluation or semi-concrete interpretation unless their results are noted too.
  - (c) at the split, where a value of a known type meets no branch: cheap, and catches what inlining and interpretation reveal. Misses a value whose type is not known there.
  - **Recommended: (b) as the rule, with results of evaluation and interpretation noted; (c) as the verifier's assertion, which refuses or begins another round.**

## 5. What I could not break

**Generated programs, two processes a seed** (`sides.sh`, seeds 1 to 300; `logs/sides-*.log`). Run without the inference of 950 (`ENDS=1`), which else does not end:

| | seeds compared | questions | accepted | instances compared | verdicts that differ | instances that differ |
|---|---|---|---|---|---|---|
| stage, no edits | 238 | 1190 | 1121 | 13985 | **0** | 3 |
| base, no edits | 240 | 1168 | 1100 | 17884 | **0** | 4 |
| stage, edits | 237 | 2673 | 2261 | 32403 | **0** | 8 |
| base, edits | 239 | 2608 | 2207 | 41401 | **0** | 25 |

- About 60 of 300 seeds in each row did not end in 150 s and are not compared.
- The stage's 11 differing instances are in seeds 171, 272 and 283, differ in bits of the effects only, and the base differs in the same seeds.
- With edits, a "no" turned into a "yes" 156 times on the stage and a "yes" into a "no" 84 times, each time as from nothing.
- The control, the stage without its notes (`BREAK=notes`): 31 verdicts differ in 111 seeds. The sweep did not find 951; its generator does not make that shape.
- The command: `tools-local/onnode.sh -c 24 -- env ARM=stage bash <here>/sides.sh 1 300 2 24 edits`.

**Packages A, B and a user** (`cross.sh`, `logs/cross-stage.log`), the kept question first in its process or before anything is dropped:
- 29 edits within a session: all as from nothing.
- 29 edits before a session's first question, an image loaded in each: all as from nothing; 26 turn the "yes" into a "no".
- 26 images written under an edit and loaded without it: all accepted again.
- Two edits of methods of Base's break the session itself and compare nothing.

**The store** (`store.sh`, `logs/store-stage.log`): four sessions that write at once, a killed writer, an image and a list cut short, another build's image under this one's name: all as from nothing. After a change of a source or a preference no image was loaded, so those cases test the key, not the edges.

## 6. What I did not look at

- `method_cache_shadow` and `jl_ci_set_owner` only by reading; the validation in `reinfer.jl` by reading and the runs above.
- Whether 951, 952 or 955 occur in real packages.
- Questions from several threads of one process; an image over more than two lists.
- The sweep with `fix951.jl` laid in, and the sweep across sessions.
- The builder's own lists: `from_nothing` in `cases.jl` and `keeping!` in `random.jl` use the switch of 954. I did not run them again.
