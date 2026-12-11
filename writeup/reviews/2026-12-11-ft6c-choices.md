# Review: FT-6c's three choices beyond the review of GT-40, C-179, 275 and 278 (2026-12-11)

**Asked by the main session (2026-12-11),** under the user's standing rule for W-192: a change to a design decision is reviewed by an Opus agent before it stands. FT-6c (julia `next` 5698a45a0c, TraitWorld `unified` 2b4243b, writeup 1f801a0) built [the review of GT-40, C-179, 275 and 278](2026-12-11-gt40-c179-275-278.md). It made three choices that review did not endorse. What was reviewed:
- 2 (c) as built: the member hook during a generated function's expansion ([compiler §10.4](../reference/compiler.md#104-the-member-hook), julia 5698a45a0c, gate n92);
- T-185: rule 10's check at a `Callable` method whose `S` another argument binds ([traits §6.8, §9](../reference/traits.md#68-who-may-add-a-method), the design note's rules 7 and 10);
- open issue 278's rule as built (julia 9262acc035, TraitWorld 8b01f2f; gate n95; [compiler §2.7](../reference/compiler.md#27-fully-typed-mode); [traits §14.3, §14.4](../reference/traits.md#143-the-package-check); rule 19);
- and, in passing, [open issue 279](../open-issues.md#4-design).

**How it was done.** By one Opus agent. No further agent.
- Read: `CLAUDE.md`; the review above and its addendum; `session-notes/2026-12-11-ft6c.md`; `experiments/implementation/ft6c/README.md`, `diag/t185.jl`, `logs/diag3.log`; [compiler](../reference/compiler.md) §2.7, §7.6, §10.4 and rows C-31, C-180, C-190; [traits](../reference/traits.md) §6.8, §9, §14 to §14.4 and row T-185; [the design note](../plans/2026-12-09-fully-typed-packages.md), rules 7 to 10, 18, 19; open issue 279; gates `n92_member_generator.jl`, `n95_abstract_residual.jl`.
- Read the code: julia `next` 5698a45a0c (`julia-next`): the diffs of 5698a45a0c and 9262acc035; `src/gf.c` 95-120, 580-665, 675-730, 7870-8060, 8120-8260, 8435-8455; `src/task.c` 425-440, 669-700; `src/threading.c` 943-1025; `src/method.c` 780-800; `src/subtype.c` 1205-1235; `Compiler/src/abstractinterpretation.jl` 498-540, 1576-1585; `Compiler/src/typeinfer.jl` 2495-2520. TraitWorld `unified` 2b4243b: `src/declared.jl` 259-326, `src/implement.jl` 610-627, 910-962, `src/contract.jl` 55-90, the diff of 8b01f2f (`src/package.jl`, `src/composing.jl`).
- Ran three probes on a compute node (csp14c01, 4 cores, QoS standby, each a minute or two). The scripts and their output are in §5, which is their only home.
- Each finding is marked **verified** (a probe's output or a line of code) or **reasoned**.

**Status.** Findings for the main session. Nothing here is in force.

## 1. Verdict

| | Item | Verdict |
|---|---|---|
| 1 | 2 (c): the hook runs inside a generator's expansion with the pure callback's restriction lifted | **Reject as built; keep its aim.** The flag the builder worried about is sound: it is per thread in storage, but it behaves as the task's state (verified). The defect is the lock. Inside an expansion that inference reached, the hook runs under `jl_typeinf_lock`, a runtime lock whose frame lives on the thread. Lifting the restriction re-enabled task switches there. A check that yields then hangs the process (one thread) or crashes it after a migration (verified, §5 probe 1). [Compiler §10.4](../reference/compiler.md#104-the-member-hook) already says "No runtime lock is held while it runs". The principled form makes that rule true: where the task holds a runtime lock, dispatch does not run the hook; it reads a kept answer or notes the member for the queue, as inference does. As a net, a task switch is refused while the task holds a runtime lock. Constant evaluation (2 (d)) has the same defect, from before FT-6c. |
| 2 | T-185: rule 10's check reports `mapt(f::Callable{Tuple{T}, S}, ::Type{S}, v)::Vector{S}` as `Any` | **A defect of rule 10's check, not of the design.** The check infers the method at the intersection with its variables free (implement.jl:617-623, declared.jl:304-319). Julia's inference cannot relate a result to a free variable, so it widens on both sides. Judged at stand-ins, the same inference finds every form within, `Vector{O2}` against `Vector{O2}` (verified). The check is also too lax: it passes a method disjoint from its declaration, `conv(::Type{T}, ::Mine) = 1` under `conv(::Type{T}, x)::T` (verified). Rule 10 should judge at the check signature, with the same stand-ins in the method and the declaration. T-185 should be rewritten as that defect, both directions. |
| 3 | Open issue 278 as built: the count of methods past inference's split, not a changed result, breaks composing | **Endorse the residual and its place, with two changes to the reasoning.** (a) In the intended design, a call at a value read from a *closed* site of an abstract type that is no set branches over the types counted there ([compiler §7.6](../reference/compiler.md#76-a-closed-build)). Another package's methods then change nothing. The count decides only at a site the build cannot close. Gate n95's refusal comes from C-180, which is not built (verified: the program's own check refuses n95's call too). (b) "A method that only changes the result is no fault" holds for a "no method" (rule 15). But where the call is split over the methods, a new method's result joins the call's result. The recheck finds both effects, because it infers the entry again with the method in force. So state what can change, not only the count. |
| 4 | Open issue 279 | **Rule 19's, not a separate defect.** It is the same net. It needs a trigger rule 19 lacks: a type declared under a tested abstract type, not only a method added. §14.4's claim "every other point … is settled" is false for tests met in Julia's code, so it is a deviation of §14.4 as well as an open issue. |

**One pattern runs through items 1 and 3: the built code departs from a rule the reference already states, and the departure is then read as the rule.**
- Item 1: §10.4 says no runtime lock is held while the hook runs; FT-6c's text and code took the restriction off inside a lock.
- Item 3: §7.6 says a closed abstract site branches over its counted types; the rule as built reasons from the deviation C-180 (dispatch by method count).

## 2. Findings

### 1. 2 (c): the hook inside a generated function's expansion

**The flag is sound (verified, §5 probe 1 (a); by reading).**
- `in_pure_callback` is a field of the thread's state (`julia_threads.h:162`).
- Every save and restore re-reads `jl_current_task->ptls`. That holds in `jl_code_for_staged` (method.c:791-894), `jl_type_infer` (gf.c:590, 636), `jl_type_infer_code`, `jl_call_in_typeinf_world` (gf.c:682-727) and `member_hook_apply_` (gf.c:7965-7978).
- `jl_switch` refuses a switch while the flag is set (task.c:682). So a task never leaves a thread with the flag set, and never arrives at one where another task set it.
- After a migration, the restore writes the thread the task now runs on, which is right for the task. The thread it left keeps 0, which is right for the tasks there.
- `jl_member_queue_drain` caches `ptls` (gf.c:7994), but uses it only before the hook runs.
- The query world is per task (`ct->membership_world`, subtype.c:1218-1233). So is being inside a check (`jl_member_check_tasks`).
- Probe 1 (a): the hook switches to another task inside the expansion. The flag reads 0 in the hook and 1 again in the generator afterwards.
- A per-task flag would change nothing.

**The lock is the defect (verified, §5 probe 1 (b), (c)).**
- `gen92(Int)` compiles through `jl_type_infer`. It takes `jl_typeinf_lock` (gf.c:608; upstream's lock, #60689) around inference.
- The generator runs inside that inference. Its dispatch at an unchecked member runs the hook in place (`member_hook_at_dispatch`, gf.c:8191, 8450). With FT-6c, the drains that hook calls run there too (gf.c:8246, 8257).
- A `jl_mutex_t`'s frame is pushed on the *thread's* list (`self->ptls->locks`, threading.c:996-1014). Its waiters spin, and do not yield to the scheduler (threading.c:943-990). `ctx_switch` asserts that no such lock is held at a switch (task.c:438): a release build does not check.
- Before FT-6c, a switch in the hook raised "task switch not allowed from inside staged nor pure functions". The check then failed for where it ran: the original 2 (c). Lifting the flag makes the switch succeed, with the typeinf lock held.
- **(b) One thread:** the hook yields to a task that needs inference. That task spins in `_jl_mutex_wait` at gf.c:608, whose owner is suspended. The process hangs until the timeout (exit 124).
- **(c) Two threads:** the expanding task enters the hook on thread 2, sleeps, and resumes on thread 1. Its `JL_UNLOCK` pops thread 1's empty lock list: `len--` on a `uint32_t` 0. The next `JL_LOCK` (gf.c:648) writes `items[UINT32_MAX]`: segmentation fault in `jl_lock_frame_push` (threading.c:1007), in 4 of 4 runs with the forced migration (the thread trace printed in one; the other three end in the same frame). Thread 2's list keeps the frame, so `member_may_wait` (gf.c:8133) would refuse every later wait there, which disables C-31's wait on that thread without a word (reasoned).
- **Can the library's own check switch?** Under contention, yes (reasoned). The library reads a set's contract kept in an image through `_image_contract`, which takes a `ReentrantLock` (contract.jl:51, 60-86); a contended `lock` waits, which switches tasks. Whether a member's check reaches it was not traced. Any hook can switch: gate n92 installs its own. Sleeping, I/O and a `Channel` switch tasks; locks, allocation and GC safepoints do not.
- **Constant evaluation (2 (d)) has the same defect from before FT-6c (reasoned).** Code that inference evaluates runs under `jl_typeinf_lock` with the flag cleared (gf.c:590-591), and its dispatch runs the hook in place. Upstream keeps "no switch under the typeinf lock" through the flag for generators and through effects for constant evaluation (a yielding function is not foldable). The hook, which is not foldable, is the first code to break it.

**What the reference already says.** Compiler §10.4: "No runtime lock is held while it runs." And: "Inside a check is the task's state, not the thread's: a check may yield and resume on another thread." Both are right, and together they are the design. The built hook breaks the first inside inference, and then the second is unsafe.

**The principled form (reasoned).** Dispatch inside inference treats a member as inference does. The hook runs where no runtime lock is held, and nowhere else.
- Where the task holds a runtime lock (`ptls->locks.len != 0`: inside inference, a generator's expansion, a constant's evaluation), dispatch at a member does not run the hook:
  - a kept answer is read: a pass passes, a failure raises its `ImplementError`;
  - a member with no answer is noted for the compile queue, with the code that rests on it. For a generator, that is the instance whose expansion runs. For a constant's evaluation, it is the calling frame, which already noted it (§10.4, 2 (d)).
- The call runs. The drain at the outermost inference's return runs outside the lock (gf.c:651-658) and before the code runs. A failure there ends the code the expansion fed. Its next expansion reads the kept failure and raises.
- The member's method may run once inside the expansion before its check. A generator must be pure anyway, and its output is the code that the failure ends.
- So the restriction on reflection stays lifted wherever the hook does run (FT-6c's aim, gate n92), and no check runs under a lock.
- **The net:** `jl_switch` refuses a switch while the task holds a runtime lock ("task switch not allowed while the runtime holds a lock"). That turns `ctx_switch`'s assertion into an error, at the cost of one load per switch. A hook reached by a path not yet known then raises (a check that fails for where it ran, so it is no answer), instead of hanging or corrupting a thread's lock list.
- **Rejected alternatives:** a per-task flag (the flag is not the defect); keeping the restriction (the original 2 (c)); refusing to switch but keeping the inline run as the only rule (a contended lock in the check would turn into a failure for where it ran, unless the refusal is also no answer and the use is deferred, which is the form above with more code).

**Recommendation.**
- *Compiler §10.4*, replace "The hook runs as inference runs: outside a pure callback's restriction on reflection, so a check inside a generated function's expansion is asked as anywhere else, …" with: "**The hook runs where the task holds no runtime lock,** outside a pure callback's restriction on reflection, in the latest world. Where the task holds one (inside inference: a generated function's expansion, a constant's evaluation), dispatch at a member treats it as inference does: a kept answer is read (a failure raises), and a member with no answer is noted for the queue with the code that rests on it: the instance whose expansion runs, or the frame that evaluates the constant. The queue is drained when the outermost inference returns, outside its lock, before the code runs. A task switch is refused while the task holds a runtime lock. It is not asked in a finalizer. A check does not fail for where it ran."
- A new C- row of §10.4: "The hook runs where the task holds no runtime lock." Not met: dispatch inside a generator's expansion and inside a constant's evaluation runs it under `jl_typeinf_lock`, and a check that switches tasks there hangs or corrupts a thread's lock list. Expected-failure check: §5 probe 1, modes (b) and (c), as a gate (`n92b_member_generator_yield`, one and two threads, a timeout). The gate must pass with no hang and no crash, and with the check's answer in place before `gen92`'s code runs.
- Gate n92's header should not say "the hook runs as inference runs" until the row is closed.
- The decision row for 2 (c) (mine) stands for its aim, the restriction on reflection lifted, and needs the lock's condition. This is a correction of a rule built in FT-6c, not a new decision.

### 2. T-185: rule 10's check at a `Callable` method bound by another argument

**What the check does (verified, by reading).**
- `_declared_verdicts` (declared.jl:288) takes `s = typeintersect(msig, esig)`, a signature whose variables are free.
- It infers the method there (`_infer_new_method`, implement.jl:617-623), with the static parameters from `jl_type_intersection_with_env`: free `TypeVar`s.
- It compares the result with `declared_result_at(esig, rt, s)` (abstractinterpretation.jl:1576-1585). Where the variables stay free, that rewraps the declared result: `Vector{S}` becomes `Vector{S} where S`, which is `Vector`.
- Julia's inference is not relational. A result that names a free variable (`Vector{S}` with `S` bound by `::Type{S}`) has no type in the lattice that says "the same `S` as the argument". It widens to `Vector`, or to `Any` where a callee widens further (the forwarders, the return's conversion at an unknown type).

**Both directions are wrong (verified, §5 probe 2).**

| Method | As built | At stand-ins |
|---|---|---|
| `mapt`, the method as written and its `Compiled{Z}` form | wider: `Any` against `Vector` | within: `Vector{O2}` against `Vector{O2}` |
| `mapt`, the union form | within: `Vector` against `Vector` | within: `Vector{O2}` against `Vector{O2}` |
| `mapd!` (destination `Vector{S}`), same three forms | the same as `mapt` | within |
| `conv(::Type{T}, ::Mine) = 1`, declared `conv(::Type{T}, x)::T` | **within**: `Int64` against `Any` | disjoint: `Int64` against `O1` |
| `wrapv(::Type{T}, ::Mine) = Any[1]`, declared `::Vector{T}` | **within**: `Vector{Any}` against `Vector` | disjoint: `Vector{Any}` against `Vector{O1}` |

- The union form passes as built only because both sides widen to `Vector`, and `conv` and `wrapv` show that this widening passes wrong methods.
- Base declares no result that names a variable yet. So the lax direction is latent for Base, and live for every `@declare` that names one. Rule 22's `convert(::Type{T}, x)::T` would be the first in Base.

**So the design is right and the check is wrong.**
- Rule 7's form (`S` bound by `::Type{S}` or a destination `Vector{S}`) is fully typed: probe 2 at stand-ins, and the package check's own verdict in `diag3.log` (`S (open): parametric`).
- Rule 10 says the method "is checked at its definition against the declared result" but not *where*. The package check already has the right where: the check signature ([traits §14.1](../reference/traits.md#141-the-opaque-stand-in)), an opaque stand-in per variable and the box at a trait.
- At consistent stand-ins the comparison is exact, because both sides are concrete. And it is relational, because the method and the declaration share the stand-ins.
- It is sound by the same parametricity the package check rests on. A method within at fresh stand-ins is within at every instance, since a type test on the variable narrows, as §14.1 already does. A method disjoint at a stand-in is wrong at that type, which a user can define.
- A second, smaller point: the reports name forms the author did not write (`mapt(f::Compiled{Z} where Z<:…)`). The kept forms can differ legitimately (a wrapper's result is not asserted, GT-24), so each form should be judged. But a fault should be reported once, at the written method, naming the form ("where compiled for the function").

**Recommendation.**
- *Traits §6.8*, the bullet "The method's result is inferred where it meets each declared signature it overlaps, and judged against that declared result": "The method's result is inferred where it meets each declared signature it overlaps, at that meeting's check signature (§14.1): each `where` variable at a fresh opaque stand-in, the same one in the method and in the declaration, a trait at its box, a type test narrowing. It is judged against the declared result at the same stand-ins. So a result that names a variable is judged for that variable: `Vector{S}` is within `Vector{S}`, and `1` is disjoint from `T`. A fault in a form the method's erasure adds is reported at the method as written."
- *The design note, rule 10*: append "…against the declared result, at its check signature (rule 7's stand-ins), so a declared result that names a variable is judged for the same variable."
- *Traits §9*: unchanged; it is right.
- *T-185*: rewrite as the check's defect, in both directions. "Rule 10's check infers a method at its meeting with the declaration with the variables free, and reads the declared result rewrapped. A result that names a variable widens on both sides. It reports `mapt`, bound by `::Type{S}`, as `Any`, and passes `conv(::Type{T}, ::Mine) = 1` under `conv(::Type{T}, x)::T`." Expected-failure check: §5 probe 2's table. It retires when the check judges at stand-ins.
- Gates n82 to n84 can keep the box at a stated signature. Once T-185 retires, `::Type{S}` is as good.

### 3. Open issue 278's rule as built

**The residual is at the right place (reasoned).** Rule 19's recheck infers the checked package's entry again, at its own signature, with the adding package's method in force. Whatever that method changes in the entry is found there: whether the call resolves, its result, and what the code after it can then resolve. The place, a residual per call of Julia's undeclared function at an abstract type that is no set, is right.

**The stated reason reads the deviation as the rule (verified, §5 probe 3; compiler C-180).**
- Compiler §7.6: "A place typed by an abstract type that is no set is a set by use where it is closed … A call at a value read from it branches over the types counted at its sites, each branch the call at the type".
- Gate n95's place is closed. It is an internal `Ref{Shape}` that only `PAbs` stores to, and its initial value is a constant built while loading. In the intended design, `identity(LAST[])` branches over `{Square}`, whatever methods `QAbs` adds.
- C-180 says this rule is **not built**: "such a place's call stays dynamic and is refused". In probe 3, with `QAbs` loaded, the program's own check (`fully_typed(main, ())`, the build's check in a session) refuses `identity(::Shape)` at the internal `Ref{Shape}`. So the refusal the gate shows is C-180's, not the intended design's.
- In the intended design the method count decides only at a site the build cannot close (a value it does not follow: a builtin's result it does not name, a foreign call's, a value the runtime made). There the call resolves by the function's methods: one method because "the methods are final", a few by inference's split, and past the split it stays dynamic and is refused.
- So, in the intended design, rule 19's report in `QAbs`'s precompile is a false alarm for n95's case. Until C-180 is built it is a true one.

**"A method that only changes the result is no fault" is half right (reasoned).**
- It is right for a "no method": a branch with no method where another applies is the rest of a split (rule 15).
- But at a non-closed site, where the call is split over the function's methods, a new method's result joins the call's result. `PAbs`'s code after the call is inferred at the join. A wider result can leave a later call unresolved: a union past the split, or a type no method of a later call covers.
- The recheck finds that too. So the rule should say what another package's method can change at such a call, not name the count alone.

**Recommendation.**
- *Traits §14.3*, the bullet "No method of a function the module does not own is final in the check": keep it. Replace its reason with: "Another package's method at such a call can change whether the call resolves, past the methods inference splits, and its result, which the code after it reads. In a program's build a call at a value read from a closed site branches over the types counted there ([compiler §7.6](compiler.md#76-a-closed-build)), and only a site the build cannot close leaves the call to the function's methods. The check lists every such call until a site's closure is known to it (C-180)."
- *Traits §14.4*: the residual's description gains "at a site a build may not close".
- *Compiler §2.7*: unchanged; it states the mechanism, not the reason.
- *Gate n95*: its header says "the call at `Shape` then has more methods than inference splits, so it stays dynamic, which a build refuses". It should add: "until C-180: in the intended design the place is closed and the call branches over `Square`; then this case passes without a report, and the case that keeps the residual is a value the build does not follow (a `fetch(::Task)` or a `ccall` result asserted `::Shape`)". Add that second case now, so the gate keeps its point when C-180 is built.
- *C-180's row* should name the consequence: rule 19 reports, at a closed abstract site, a composing failure that the intended design does not have.
- *Later, with C-180:* a site the package check can see is closed (every store in the checked module's own code, its type internal by rule 8) needs no residual.

### 4. Open issue 279: the tests met in Julia's code

- **It is rule 19's.** Rule 7 says the tests met in Base's code are listed "as rule 14's residual is", and rule 19 reads the residuals. A test that another package's type or method can turn is a point another package can change. That is the net's definition (traits §14.4).
- **It needs a trigger rule 19 lacks.** Rule 19 fires where a package adds a method to a residual's function, or joins a checked package's trait.
  - A test `x isa Number` in Base's code at an entry's variable turns where a package *declares a type* under `Number`, with no method added. The branch it opens was never met at the stand-in, so none of its calls is a residual.
  - A test by method table (`hasmethod`, `applicable`) turns where a package adds a method, as a call does.
  - `isa` at a concrete type cannot turn.
  - A trait computed from the type (`IteratorSize(::Type)`) is already a call at the variable, and so already a residual.
- **It is also a deviation, not only an issue.** §14.4 says "Every other point another package can change is settled where it is changed or refused in the checked package's own check". For these tests that is false today. The rule is decided (the narrow reading), so the gap is a T- row of §14.4 with an expected-failure check (Base's `x isa Number` branch at a variable; a package declaring `QNum <: Number`; the entry rechecked). Open issue 279 keeps only the probe of which tests can turn.
- *Rule 19 of the design note*: add "and the type tests met in Julia's code at such a type, where the package declares a type under the tested type or adds a method a test by methods reads".
- With C-180 built, the same closure argument as in item 3 applies to tests at a value read from a closed site.

## 3. What the references should say

The texts are given with each item above. In one list:
- **Compiler §10.4:** the hook runs where the task holds no runtime lock; dispatch inside inference reads a kept answer or notes the member; a switch is refused under a runtime lock (item 1). A new C- row with gate `n92b`.
- **Traits §6.8, the design note's rule 10:** the result is judged at the check signature, the same stand-ins in the method and the declaration; a fault in a kept form is reported at the written method (item 2). T-185 rewritten, both directions.
- **Traits §14.3, §14.4:** the residual's reason (whether the call resolves, and its result), and its reach at a site a build may not close (item 3). C-180's row names the false alarm. Gate n95 gains a case at a site the build does not follow.
- **Traits §14.4, the design note's rule 19:** the tests met in Julia's code, with the trigger of a type declared under a tested type (item 4). A T- row of §14.4.

## 4. What the main session should decide

1. Item 1: the form that never runs the hook under a lock (this review's proposal), or the inline run with switches refused and a refusal taken as no answer. Both need the net in `jl_switch`. The first is simpler and keeps §10.4's existing sentence true.
2. Item 3: whether gate n95's second case is relabelled now as C-180's interim, or waits for C-180.

## 5. The probes

All ran with `tools-local/onnode.sh -c 4` (csp14c01, QoS standby), julia `next` 5698a45a0c, TraitWorld `unified` 2b4243b. The scripts were kept in a scratch folder in the workspace and removed afterwards: this section is their only home.

**Probe 1 (item 1).** `julia-next/julia -t <1,0 | 2,0> --startup-file=no --project=experiments/implementation p1.jl`, `MODE=a|b|c`, a 40 to 120 s timeout.

```julia
using Traits
const MODE = ENV["MODE"]
const LOG = Any[]
pure() = ccall(:jl_is_in_pure_context, Int8, ())
marker!() = (push!(LOG, (:other_task_ran, Threads.threadid())); nothing)
fresh93(x) = x + 1
needs_compile() = (push!(LOG, (:other_task_needs_inference, Threads.threadid())); fresh93(1); push!(LOG, :other_task_compiled); nothing)
marker!(); empty!(LOG)
const OTHER = Ref{Task}()
@trait Sized92
struct W92{P}; x::P; end
sz92(w::W92) = 1
twice92(x::Sized92) = 2 * sz92(x)
@implement Sized92 W92{P} where {P}
function hook(@nospecialize(T), @nospecialize(X))
    a = Threads.threadid()
    push!(LOG, (:hook_enter, T, :thread, a, :pure, pure()))
    if MODE == "c"
        for i in 1:400
            sleep(0.001); Threads.threadid() != a && break
        end
    elseif isassigned(OTHER) && !istaskstarted(OTHER[])
        schedule(OTHER[]); yield()
    end
    push!(LOG, (:hook_leave, T, :thread, Threads.threadid(), :pure, pure()))
    Core.println("hook: entered on thread ", a, ", leaves on thread ", Threads.threadid(), ", pure flag ", pure())
    nothing
end
hook(Int, Int); empty!(LOG)                       # compiled before it is installed
ccall(:jl_set_member_hook, Cvoid, (Any,), hook)
@generated function gen92(::Type{T}) where {T}
    push!(LOG, (:gen_before, :thread, Threads.threadid(), :pure, pure()))
    n = Base.invokelatest(twice92, W92(1))        # dispatch at an unchecked member, in the expansion
    push!(LOG, (:gen_after, :thread, Threads.threadid(), :pure, pure()))
    return :($n)
end
MODE == "a" && (OTHER[] = Task(marker!))
MODE == "b" && (OTHER[] = Task(needs_compile))
busy(t) = (t0 = time(); while time() - t0 < t; end; nothing)
busy(0.0)
hookentered() = any(e -> e isa Tuple && e[1] === :hook_enter, LOG)
hookentered()
r = if MODE == "c"
    # the expansion starts on thread 2 (thread 1 spins); once the hook sleeps, thread 2 gets a busy task and thread 1
    # waits, so the expanding task resumes on thread 1
    t = Threads.@spawn gen92(Int)
    t1 = time(); while !hookentered() && time() - t1 < 20; end
    u = Threads.@spawn busy(0.3)
    busy(0.05)
    fetch(t)
else
    gen92(Int)
end
println("gen92(Int) = $r"); foreach(println, LOG)
s = Threads.Atomic{Int}(0)
Threads.@threads for i in 1:64
    f = eval(:(x -> x + $i)); Base.invokelatest(f, 1); Threads.atomic_add!(s, 1)
end
println("after: 64 fresh compiles over the threads: ", s[])
```

Output, abridged (the first "hook:" line of each run is the call that compiles the hook):

```
## MODE=a -t 1,0                                  exit 0
gen92(Int) = 2
(:gen_before, :thread, 1, :pure, 1)
(:hook_enter, W92{Int64}, :thread, 1, :pure, 0)
(:other_task_ran, 1)
(:hook_leave, W92{Int64}, :thread, 1, :pure, 0)
(:gen_after, :thread, 1, :pure, 1)
after: 64 fresh compiles over the threads: 64
## MODE=b -t 1,0                                  exit 124 (the timeout), then SIGINT:
_jl_mutex_wait at src/threading.c:965
_jl_mutex_lock at src/threading.c:1023
jl_type_infer_policy at src/gf.c:608
jl_compile_method_internal_policy at src/gf.c:6405
apply_generic_reach at src/gf.c:8501
start_task at src/task.c:1288
## MODE=c -t 2,0                                  exit 139 (4 runs that migrated, 4 crashes)
hook: entered on thread 2, leaves on thread 1, pure flag Int8(0)
signal 11 (1): Segmentation fault
jl_lock_frame_push at src/threading.c:1007 [inlined]
_jl_mutex_lock at src/threading.c:1024
jl_push_inference_entrance_backtraces at src/staticdata_utils.c:203
jl_type_infer_policy at src/gf.c:648
jl_compile_method_internal_policy at src/gf.c:6405
start_task at src/task.c:1288
```

A first (c) run, whose task did not migrate (it started and stayed on thread 1), ended `exit 0`.

**Probe 2 (item 2).** `julia-next/julia --startup-file=no --project=TraitWorld p2.jl`.

```julia
using TraitWorld
const TW = TraitWorld
const CC = Base.Compiler
module G
using TraitWorld
@warn_not_fully_typed @trait_module
export mapt, mapd!
function mapt(f::Callable{Tuple{T}, S}, ::Type{S}, v::Vector{T})::Vector{S} where {T, S}
    out = Vector{S}(undef, length(v)); for i in eachindex(v); out[i] = f(v[i]); end; return out
end
function mapd!(out::Vector{S}, f::Callable{Tuple{T}, S}, v::Vector{T})::Vector{S} where {T, S}
    for i in eachindex(v); out[i] = f(v[i]); end; return out
end
end
module D            # a declaration whose result names its variable
using TraitWorld
@warn_not_fully_typed @trait_module
export conv, wrapv
function conv end
function wrapv end
(@declare conv(::Type{T}, x)::T where {T})
(@declare wrapv(::Type{T}, x)::Vector{T} where {T})
end
module H            # another package's methods, for its own type
using TraitWorld
@warn_not_fully_typed @trait_module
import ..D
struct Mine end
D.conv(::Type{T}, ::Mine) where {T} = 1                 # wrong at every T but Int
D.wrapv(::Type{T}, ::Mine) where {T} = Any[1]            # wrong at every T but Any
end
mutable struct O1 end; mutable struct O2 end; mutable struct O3 end
standins(s) = (u = s; vs = Any[]; while u isa UnionAll; push!(vs, u.var); u = u.body; end;
               s{(O1, O2, O3)[1:length(vs)]...})
world = Base.get_world_counter()
for f in (G.mapt, G.mapd!, D.conv, D.wrapv)
    es = TW._entries(f)
    for m in methods(f)
        f in (D.conv, D.wrapv) && m.module !== H && continue
        for v in TW._declared_verdicts(m, es)
            v.kind in (:within, :wider, :disjoint) || continue
            s = v.sig
            sc = try standins(s) catch; nothing end
            rtc = sc === nothing ? "-" : TW._infer_new_method(m, sc, world)
            dc = sc === nothing ? "-" : CC.declared_result_at(v.entry[1], v.entry[2], sc)
            kc = sc === nothing ? "-" : (rtc <: dc ? :within : typeintersect(rtc, dc) === Union{} ? :disjoint : :wider)
            println(rpad(string(nameof(f)), 6), " form ", rpad(string(Base.unwrap_unionall(m.sig).parameters[f === G.mapd! ? 3 : 2])[1:min(end, 44)], 45),
                    " built: ", (v.kind, v.rt, v.declared), "   at stand-ins: ", (kc, rtc, dc))
        end
    end
end
```

Output (after the definition-time warnings for `mapt` and `mapd!`, which are T-185's):

```
mapt   form Compiled{Z} where Z<:Callable{Tuple{T}, S}    built: (:wider, Any, Vector)   at stand-ins: (:within, Vector{O2}, Vector{O2})
mapt   form Union{Compiled{<:Callable{Tuple{T}, S}}, Dyn  built: (:within, Vector, Vector)   at stand-ins: (:within, Vector{O2}, Vector{O2})
mapt   form Callable{Tuple{T}, S}                         built: (:wider, Any, Vector)   at stand-ins: (:within, Vector{O2}, Vector{O2})
mapd!  form Compiled{Z} where Z<:Callable{Tuple{T}, S}    built: (:wider, Any, Vector)   at stand-ins: (:within, Vector{O2}, Vector{O2})
mapd!  form Union{Compiled{<:Callable{Tuple{T}, S}}, Dyn  built: (:within, Vector, Vector)   at stand-ins: (:within, Vector{O2}, Vector{O2})
mapd!  form Callable{Tuple{T}, S}                         built: (:wider, Any, Vector)   at stand-ins: (:within, Vector{O2}, Vector{O2})
conv   form Type{T}                                       built: (:within, Int64, Any)   at stand-ins: (:disjoint, Int64, O1)
wrapv  form Type{T}                                       built: (:within, Vector{Any}, Vector)   at stand-ins: (:disjoint, Vector{Any}, Vector{O1})
```

The stand-ins here are plain mutable structs, assigned in the order of the intersection's variables. This is a proxy for §14.1's stand-ins: it does not model narrowing at a type test, nor a variable bounded by an abstract type.

**Probe 3 (item 3).** Gate n95's setup, from `using Test, TraitWorld` through `precompile_of`, copied unchanged, then:

```julia
for p in ("PAbs", "QAbs"); ok, out = precompile_of(p); println("precompile $p: ", ok, occursin("the second net", out) ? "  (rule 19 reports)" : ""); end
ok, out = run_julia("""
    using TraitWorld, PAbs, QAbs
    println("identity methods: ", length(methods(identity)))
    main() = PAbs.bump(1.0)
    r = fully_typed(main, ())
    println("program check (a build's), main(): isfullytyped = ", isfullytyped(r))
    show(stdout, MIME"text/plain"(), r); println()
    r2 = fully_typed(PAbs.bump, (Float64,); package = true)
    println("package-mode check, bump(::Float64): isfullytyped = ", isfullytyped(r2))
    show(stdout, MIME"text/plain"(), r2); println()
    """)
println(ok); println(out)
```

Output:

```
precompile PAbs: true
precompile QAbs: true  (rule 19 reports)
identity methods: 7
program check (a build's), main(): isfullytyped = false
not fully typed: main()
  1 call is left to run time, which a closed build refuses:
  …/pkgs/PAbs/src/PAbs.jl:13  identity(::Shape)
      argument 1 is Shape
      ← `getindex` returns Shape at getindex(::RefValue{Shape})
      ← field `x` of `Base.RefValue{PAbs.Shape}` is declared Shape
package-mode check, bump(::Float64): isfullytyped = false
  (the same call, the same chain)
```

Under compiler §7.6's rule for a closed place typed by an abstract type that is no set, the program's call would branch over `Square`, the one type stored at the field. C-180 records that this rule is not built.

## Addendum (2026-12-11): what was done with each finding

By the one agent after the review, on the main session's decisions (its §4: item 1 in the review's form, the hook never run under a runtime lock; item 3's second case relabelled now as C-180's interim). Built on julia `ft6d` c799ff701d, 8bc956f80f and TraitWorld `ft6d` 0942c01, 2db891e, 24772db, 6fc90bb, 3d2513c, merged into `next` 8bc956f80f and `unified` 3d2513c; the checks: `experiments/implementation/ft6d/README.md`.

| Finding | Where it went |
|---|---|
| 1, the hook under `jl_typeinf_lock` | [compiler §10.4](../reference/compiler.md#104-the-member-hook) in the review's text; built (julia c799ff701d): dispatch under a runtime lock reads a kept answer (a failure raises the exception kept with it) or notes the member with the instance whose expansion runs; the drain keeps its notes under a lock; `jl_switch` refuses a switch under a runtime lock, at no measured cost (on in every build). Gate `n92b_member_generator_yield`: on `next` 5698a45a0c the expansion's cases hang (one thread) and fault in `jl_lock_frame_push` (two threads); on c799ff701d they pass. No C- row: nothing stays open that a probe shows. Decision row §15 (the main session's); row (c) above it marked corrected; the alternatives |
| 1, constant evaluation (2 (d)) | covered by the same rule; not reproduced: gate n92b's constant case, with its method marked foldable, passes on both heads, since the compiler does not evaluate a call whose answer is about a set |
| 1, the net | built; no path from Julia code reaches it once the hook runs under no lock (constant evaluation and an expansion already refuse a switch by the pure callback's flag); its check is that every gate passes with it |
| 1, gate n92's header | rewritten to the rule as built |
| 2, rule 10's check (T-185) | [traits §6.8](../reference/traits.md#68-who-may-add-a-method) in the review's text, with three restrictions made on building (mine): the check signature only where the declared result names a variable (a closed result is judged at the meeting, sound by inference's monotonicity; at stand-ins everywhere gate n86 took 13 minutes against 16 s); a narrowed branch only makes a verdict disjoint (at an abstract bound inference reads wider); narrowing at the method's own body only (T-187); the design note's rule 10; built (TraitWorld 0942c01), both directions; a fault at the kept forms reported once at the method as written; T-185 retired to the ledger; gate `n97_rule10_check_signature`, the library's `test/declsigs.jl` and `test/callable.jl` (the bound forms in enforce mode). Decision row §12 (the main session's) |
| 2, gates n82 to n84 | unchanged (the box at a stated signature); `::Type{S}` is as good now |
| 3, the residual's reason | [traits §14.3](../reference/traits.md#143-the-package-check) in the review's text; §14.4 "at a site a build may not close"; the design note's rule 19; [compiler C-180](../reference/compiler.md#deviations) names the false alarm; compiler §2.7 unchanged. Decision row §12 |
| 3, gate n95 | its header names C-180's interim for the `bump` case; a case `bump2` at a `ccall` result asserted `::Shape`, which no build follows |
| 4, open issue 279 | rule 19's: [traits §14.4](../reference/traits.md#144-packages-loaded-together), the design note's rule 19; built (TraitWorld 2db891e): a type test met in Julia's code at an entry's variable against an abstract type is a residual, and a package declaring a concrete type under it has the entry checked again; gate `n96_tested_type_net`. The probe of which tests can turn: Base's generic code at `Any` tests only Julia's own kinds of type and `Function`. 279 closed to the ledger; what stays (tests by methods, parametric types) is T-186. Decision row §12 |
| The pattern of items 1 and 3 | [the lessons](../design/lessons.md), §8 |

Found while building, beyond the review: rule 10's new reading put the walk on the definition hook's path (gate n36), now a run-time site by intent; and the forks' session check showed the library keeping a member's check in progress for all tasks, so two threads read each other as a recursion: the mark is the task's now (TraitWorld 3d2513c, gate `n98_member_check_tasks`; the lessons). Both are in the build notes of traits §5.10 and §6.8.
