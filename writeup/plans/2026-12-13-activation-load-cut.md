# The activation's cut of replays that can change nothing (the library's load, G-4)

**Status:** adopted with the review's change (C) ([the Opus review](../reviews/2026-12-13-activation-load-cut.md); the main session's decision, 2026-12-13): parts 1 and 3 as built; parts 2 and 4 with the fast path cleared for each method a left-out walk would replay. Built on julia `ftl-load`; the merge and its numbers: open issue 284, E-589. The recommendation: take parts 1 and 3 (exact in every respect the measurements check); parts 2 and 4 need the review's answer on dispatch's own state (§4). Asked by the main session for W-192 FT-L, item 3: "Profile it properly [...] Then a principled fix at the rule — a replay that can change nothing is not needed; say by which rule of compiler §5 it can change nothing — not a patch at a case." The rule it changes: [compiler §5.5](../reference/compiler.md#55-a-membership-invalidates-as-a-method-does), its bullet on an image's activation. The goal it serves: [G-4](../goals.md#1-the-goals) (whole-session times close to Python). The experiment: E-587 ([the registry](../record/experiments.md); `experiments/implementation/ftl/`, README §2 and §4).

## 1. What the profile shows

All numbers: `using TraitWorld` in fresh processes, product setting, strict mode off, an image already written, TraitWorld `unified` 4fc42fa, a compute node at a load of 77 to 85 of 128, 4 cores.

- **The load is the walk.** On julia `ftl` f8be36adae (the heads' rule with the holes closed), the load takes 0.614 to 0.633 s with 15,164 replays; 0.468 to 0.477 s with the walk's invalidation off.
- **No replay changes anything.** Julia's invalidation log holds 47 instances at the load, all from 4 method insertions; none from the membership walk. No cache entry is lowered (`jl_membership_stat(5)` = 0).
- **96 % of the replays are of one kind.** 14,559 of the 15,164 replays, and 478 of the 481 ms the replays take, are of the methods whose type variable another argument binds (`_setindex!`, `get!`, `setindex!`, `convert`, …; §5.5's bullet on them). Each is replayed at every set of every walk's closure.
- **The replays repeat.** 8,853 of the 15,164 repeat a (method, signature) already replayed in the same activation. The derived walks of the kept forms repeat once per membership whose closure reaches them (`Dynamic{Z} where Z<:Solvable{T}`: 14 times).
- **The ports.** At the ODE port's load and at NetworkDynamics', no replay of any image ends code either. The time there is mostly repeated derived walks: at TraitNonlinearSolve's activation, Core's kept forms of `Callable` are walked once per membership that reaches `Callable`, about 180 ms each, 2.56 s in all.
- **Where the growth came from** (E-531's library held fixed, TraitWorld 57879c3): 238 replays and 48 to 49 ms at julia bfaf484f55; 790 and 51 to 52 ms after the audit's commits of 2026-11-23 (196b8e344a) and still at 27f925b599 (2026-12-08); 18,511 and 609 to 614 ms with e996deb31f (the replays of the methods whose variable another argument binds) and its fix 125ce672a5. The audit's soundness fixes cost about 3 ms; e996deb31f costs about 560 ms.

## 2. The proposal: four replays an activation does not need

At an image's activation, all the image's entries are in force before the first walk, and every walk runs in one world, the entries' world, before the counter advances to it (§5.5, §9). Two facts of §5.5 then say that some replays can change nothing:
- **(F1) A membership adds no method:** a call that matched the replayed method in the world before the membership has the same matches after it. Only a call at the replay's own signature, or a narrower one, can change.
- **(F2) Code compiled before the image does not name a type the image defines;** and the image's own code is validated with its memberships in force. This is the premise of the existing cut for a set of the image.

The four parts:

1. **A variable replay of a (member, set) runs once per activation.** Such a replay's signature is the method's with the set where the other argument binds the variable and the member where the variable types an argument. It is a function of the method, the set and the member. A second replay of the same, in the same world, meets what the first ended: nothing.
2. **No variable replay at a set the image defines.** The signature has the set in an invariant place (`Array{X}`, `Memory{X}`, `Type{X}`). A call it could change is at that signature or narrower, so it names `X` (F1). No code compiled before the image names `X` (F2).
3. **A walk of a (member, set instance) runs once per activation.** Its replays are at the same signatures, the sets being the instance's closure in the same world. This takes the derived walks that repeat.
4. **No walk of a member whose outermost type the image defines** (`MyType`, `MyType{T} where T`). Every type under such a member names that type. So no code compiled before the image is at one, and a wider call matched before (F1, F2). The existing cut for a set of the image is the case where that type is a set. A pattern whose outermost type is older (`Vector{Z} where Z<:S`) is not covered: its bottom instance is older (hole A).

Each part is behind `jl_set_membership_activation_cut(mask)` (bits 1, 2, 4, 8; default all), a control for measurements like `jl_set_membership_walk_invalidates`; no setting a user chooses turns it off. A declaration in a session is not touched: there, code compiled earlier in the session can name the session's sets and types.

**The text it would put in §5.5** (after the bullet "At an image's activation"):
- At an image's activation, a membership whose member's outermost type is one the image defines is not walked: every type under it names that type.
- In the walks of an activation, a replay of a method whose variable another argument binds is left out at a set the image defines, and runs once for each set and member; a walk of a member at a set's instance runs once. Each such replay would be at a signature that names a type no earlier code names, or repeat one in the same world.

## 3. What it gives, and what it ends

Each load: fresh processes, two runs (three for `using TraitWorld`), product setting, strict mode off, an image already written; julia `ftl-load` 74a0275593 (b3), TraitWorld 4fc42fa, the ports at their heads; a compute node at a load of 78 to 83 of 128. "The same ended" compares the sets of instances in Julia's invalidation log with the cut off (`logs/cmp-b3.txt`, `logs/cmp-b3m5.txt`).

| Load | the cut off | parts 1 and 3 (mask 5) | the same ended | all four (mask 15) | the same ended |
|---|---|---|---|---|---|
| `using TraitWorld` | 0.586–0.634 s, 15,164 replays | 0.348–0.377 s, 6,605 | yes | 0.168–0.169 s, 1,392 | yes |
| the library loaded late (E-515's work first) | 1,465–1,518 ms | 710–716 ms | yes (12 of 122,126) | 232–250 ms | yes (12) |
| the ODE port | 4,109–4,174 ms, 44,221 replays | 1,625–1,701 ms, 26,445 | yes | 426–439 ms, 1,392 | **no**: 2 fewer |
| the forks (CSV, DataFrames) | 3,200–3,300 ms, 56,613 | 2,094–2,147 ms, 22,016 | yes | 1,623–1,752 ms, 12,628 | yes |
| NetworkDynamics | 7,956–8,536 ms, 83,344 | 5,225–5,409 ms, 52,989 | yes | 2,137–2,433 ms, 1,392 | **no**: 2 fewer |

- **The two instances all four parts keep** are TraitIndexing's own image code at its own types (`_read` at `Dynamic{SeriesProvider{Float64,Float64}}` and `Dynamic{ValueProvider{…}}`). With the walk they end in world 40596, during a later image's activation; no replay of the per-replay log ends them (`logs/why_read-b3.txt`); part 4 alone keeps them. With part 4, every edge they hold selects the same method in the loaded world as when they were compiled (`logs/why_read2-b3.txt`). So the walk's ending looks conservative, but what ends them is not identified.
- The parts apart, at the library's load: bits 1 and 2 0.169 to 0.171 s (1,719 replays); bit 2 alone 0.218 to 0.231 s; bit 1 alone 0.335 to 0.357 s; bits 4 and 8 0.329 to 0.333 s (6,666).

The probes, with the cut on: P1, P3 0 stale; P4 (a store into a `Vector{X4}` of an earlier image's set, and a generic method bound by the array, compiled before an image whose set joins `X4`) 0 stale, 124 replays against 248 without; P5 (an image's own code compiled before its own membership) 0 stale, the membership left out. Gate n76 passes.

## 4. What the review should check

- **Dispatch's own state (parts 2 and 4).** A replay also keeps dispatch's state, whatever code exists: it clears the fast-path bit `METHOD_SIG_LATEST_ONLY` of the replayed method and of the methods its signature meets, and adds interferences both ways (`invalidate_intersecting`, `src/gf.c`; [open issue 255](../open-issues.md#5-implementation-and-measurements), PE-35). Parts 1 and 3 repeat an identical replay in an unchanged table, so the state they would set is set. Parts 2 and 4 skip it.
  - The interference record is read only for two closed signatures (`method_in_interferences`); a pair in which a set occurs is asked in the query's world. A skipped replay leaves the record stale only for two closed signatures whose meeting a membership creates (a type variable bound to the set by both).
  - The fast-path bit is read by dispatch itself (`ml_matches_visitor`: a call at run time, `which`, inference), by an image's validation (`verify_call`), and by a later method's insertion (`get_intersect_visitor`). Each stops at a method that has the bit and is the only one at its signature. A bit a skipped replay leaves set makes dispatch drop a method the membership made meet it ([the Opus review](../reviews/2026-12-13-activation-load-cut.md), R8 to R10). (Corrected after the review; this bullet first named the insertion only.) P6 (an image's own `M6{T}` with its own method joins a set with a method; a session adds `h(::M6{Int})` after a caller at `M6{Int}`) holds under every mask: the caller also ends through its call signature. Whether that path always covers the case is reasoned, not shown.
  - Proposal for parts 2 and 4 if the review wants the state exact: keep the scan and its state updates, and skip only the search for code after it (open issue 255's (a)). The profile puts most of a replay's time in the scan, so this keeps less of the gain.
- F2 for part 4: a type an image defines is never under code compiled before the image, including through `Type{T}` values held in a global or a closure, and through an extension's image.
- Part 1 and part 3's premise that the activation's walks see one state of the method table: no method is inserted between two walks of one activation (they run under the world counter's lock).
- What ends TraitIndexing's two instances with the walk (§3).
- The remaining 1,392 replays at the library's load end nothing either. They are at Base's and Core's sets and at the library's members that are Base's types (`AbstractArray`, `Int`), which code compiled before can name.

## 5. If it is not taken

The cost stands as a tension, G-1 (soundness of the walk) against G-4 (the load): about 0.42 s of the library's 0.6 s load, 1.2 s of its late load and 3.7 s of the ODE port's 4.1 s load, for replays that the profiles show end nothing. With parts 1 and 3 alone, about half of it.
