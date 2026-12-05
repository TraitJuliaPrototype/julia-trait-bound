# 2026-12-05 (night): the deviations of correctness, speed and caching, and what users notice

## The user's words

- After E-556 (precompile workloads off): "Let's not pursue this now. What else is open right now? Are there any notable deviations remaining?"
- "Turn all points you raised right now under correctness, speed and caching, and what users will notice into work items. Work through the night (no subagents, shared machine, watch the load) to try to close as many deviations as possible and address the points above as best as you can."
- Mid-turn: "Can you look up how to work with the HPC system you are on? Specifically how to send jobs to the preemptable "standby" qos on the priority partition?"
- Mid-turn: "Can you move compute intensive stuff to the compute nodes and off the login node that you work on right now please? This could include compiles."

## What was done

- **The work items** W-179 to W-189 (`writeup/record/todo.md`), one per point raised.
- **The compute nodes.** `tools-local/onnode.sh` runs a command on a node of the partition `priority` (QoS `priority`; `QOS=standby` for long, preemptable work); `build.sh` takes a job's cores. The rule is in `CLAUDE.md` and `writeup/record/INDEX.md`. Every build, gate, suite and measurement after 22:15 ran on a node. The nodes (EPYC 9554) and the login node (EPYC 9354) are both Zen 4: `-C native` images serve both.
- **Retired:** C-130 (a later `public` ends the code: julia `next` c6b6bf33e3, gate n65); C-45 and T-104 (fully typed mode's check: b2fd1e3988; the effect `nodyncall`; constants under the callee's policy; warned sites per session); C-88 (c) (a `Vararg` replayed at the method's signature: 1ffa33d903); C-39 (split targets compiled ahead by the library: E-557, 455 ms to 0.6–0.8 ms for 64 member types; 17 KB of image per member); L-64 (Revise: a declaration's mark, a method Revise deletes, takes the membership back); T-99 (an earlier plan's gate; open issue 267 for a hint at a `Callable`'s boundary); C-30 (the reference follows the runtime: a failure asked again at dispatch).
- **Narrowed:** T-100 (a call plain inference resolves and the build refuses still asks nothing; GT-16's further proposal); T-112 (an image's family membership checked as a declaration's, gate n67; the refusal before the declaration exists remains); C-111 and T-125 (a deletion takes the forwarders; reflection remains).
- **Found on the way:** an internal error of inference at Revise's `watch_manifest`, a `Vararg` tail in a builtin's argument types read by three of the design's functions (cb2b43514a, gate n66). The pattern's tool: `experiments/implementation/audit/vararg_argtypes.py` (26 reads, 23 guarded, 3 safe by construction).
- **Measured:** a call through a split's table in a steady loop, 21–22 ns and no allocation, against plain dispatch's 71–84 ns and a box per result (E-557; PE-38 closed: a single run's figure was noise). The forks' session 2.32 s and the `all` session with the store 2.54–2.73 s on a node: no sign of a regression from the compiler's changes.
- **The suites on the head** (`next` cb2b43514a, TraitWorld ac5a949): gates 104 and 9, the library's 123 testsets, the ODE port, TraitMakie, NetworkDynamics' subset (its two known failures), the forks' check.

## After midnight

- **Retired as well:** T-96 (a binding's definition belongs to the module it is evaluated in, as a method does: strict mode does not refuse `Core.eval(M, …)`; flagged, it narrows strict mode's table); L-58 (a hint names a `Callable`'s `S`, TraitWorld e806f13); T-164 (a later method at a member's wrapper is refused where the wrapper's forwarding serves the call, TraitWorld 0cedac1; `trusted.jl` and gate n35 define theirs before the membership).
- **Tried and set aside:** hiding the method at the kept forms from `methods(f)` where its forwarder is listed (W-188): the library and its tests read the method at the kept forms through `methods`.
- **Looked at, left:** C-88 (d) (the bit `closed_after_load` is read, gates n18 and n20 test it); F-24 (tied to open issue 157); C-49 (a module flag for an edge case).
- **W-177:** the build from a fresh clone passes on a compute node with no network (dependencies fetched on the login node), and every gate and the library's suite pass on it.
- **The checks on the last heads** (julia `next` cb2b43514a, TraitWorld 0cedac1): gates 104 and 9, the library's 124 testsets, the ODE port's suite, the forks' check.

## Left open, and why

- W-181 (T-112's first part): the pre-check would have to judge a call at the member's type as if the membership existed.
- W-183 (F-27): a content key needs relocatable machine code (C-52).
- W-188 (C-111, T-125's reflection): which signature reflection shows (the method at the kept forms, or the forwarder's as written) is a choice to make first.
