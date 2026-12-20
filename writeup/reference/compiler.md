# Compiler and runtime: the reference

This page defines what Julia's compiler and runtime provide to the design: each interface, what it means, and its rules. Each section ends with a status line (Implemented, Planned, Optional, Open), as [the folder's README](README.md) defines them. The [Deviations](#deviations) table lists where the implementation falls short of the page.

- Why each interface is needed, and what compiled code may assume: [`facts.md`](facts.md).
- How the language uses them: [`traits.md`](traits.md) for what a user sees, [`lowering.md`](lowering.md) for what the library's macros emit.
- The implementation is Julia v1.13.2 with the design's changes; its heads are in [the state](../state.md).
- Terms:
  - a **set** is an abstract type whose members may join after their definition: a trait;
  - a **membership** makes a type, a family, an abstract type or a set a member of a set;
  - a **fact signature** is a call signature at which only its stakeholders or a pirate can change dispatch ([facts §3](facts.md#3-fact-signatures));
  - a **run-time site** is a call compiled as a dynamic dispatch, with no edge;
  - the **policy** of a method is whether its code is compiled by facts or plainly.

## Summary

| Part | What it provides |
|---|---|
| [1. The facts inference](#1-the-facts-inference) | Inference that commits across a call only at a fact; run-time sites; `return_type`'s plain answers; effects |
| [2. The policy per method](#2-the-policy-per-method) | Which methods are compiled by facts; one CodeInstance per MethodInstance and policy; calls between policies |
| [3. The dependency record and the deep class](#3-the-dependency-record-and-the-deep-class) | What each CodeInstance assumed; G2 as a predicate over its edges at any depth; one compiled code per result |
| [4. Sets and memberships](#4-sets-and-memberships) | Open abstract types, memberships with worlds, transitive subtyping, intersections, negatives folded with an edge |
| [5. Dispatch](#5-dispatch) | Methods at sets in the method table, specificity, the ambiguity report, a membership's invalidation |
| [6. The kept forms and the definition-time check](#6-the-kept-forms-and-the-definition-time-check) | The box and the wrapper as types of `Core`; the forwarders made where a method is defined; the definition-time check. Keys: [an optional extension](extensions.md) |
| [7. Operations on a value typed by its trait](#7-operations-on-a-value-typed-by-its-trait) | Declared results, the split over members, the table of targets, `Callable`'s call, `IO`'s contract |
| [8. World-checked caches](#8-world-checked-caches-at-dynamic-boundaries) | Caches at dynamic boundaries checked against the caller's world |
| [9. Images and the machine-code cache](#9-images-and-the-machine-code-cache) | Memberships in package images; a record complete enough for a cache of machine code |
| [10. Hooks for the library](#10-hooks-for-the-library) | Definition and image hooks; field-offset intrinsics |
| [11. Changes useful without traits](#11-changes-useful-without-traits) | Inliner and reflection changes |

---

## 1. The facts inference

**The principle.** In code compiled by facts, a call is inferred, with an edge, only at a fact. Every other call is a run-time site, dispatched when it runs. So such code is invalidated only by stakeholders and pirates ([facts §2](facts.md#2-the-guarantees)).

### 1.1 The policy and the interpreter

```julia
Compiler.NativeInterpreter(world::UInt = get_world_counter(); facts::Bool = false, …)
Compiler.facts_mode(interp::AbstractInterpreter)::Bool
```

- `facts` says whether the interpreter infers calls only at facts. `false` is Julia's own inference.
- An inference of a MethodInstance runs with `facts` set to its method's policy (§2). Code of either policy is cached under Julia's own cache owner, with the policy in the CodeInstance's flags (§2.3).
- Only `NativeInterpreter` has the mode. Any other `AbstractInterpreter` infers by its own rules.

**Status:** Implemented.

### 1.2 Fact signatures

```julia
Compiler.is_fact_sig(T)::Bool          # T: a call's argument types, as a Tuple type
Compiler.MAX_FACT_SPLITS = 4
```

`is_fact_sig(T)` is true when `T` is one of:
- any signature of a call of an **owner-only function** whose owner's code code compiled by facts reaches by facts ([facts §1](facts.md#term-owner-only), [§3](facts.md#3-fact-signatures)): the function's type is `T`'s first parameter (in a keyword call, `Core.kwcall`'s, the parameter after the `NamedTuple`); the owner's module (a constructor's: its type's) declares `facts`, or is neutral under the setting `all` (`Compiler.reached_by_facts`);
- a dispatch tuple: concrete types that are not kinds, and `Type{T}` with `T` known;
- a tuple without a `Vararg` tail whose elements are concrete, or tuple types of concrete elements or unions of concrete elements, split by Julia's union-splitting cost at the interpreter's `max_union_splitting`;
- concrete members followed by a `Vararg{E}` tail of a concrete member `E`;
- a closure's call at kinds: the first argument a closure type, every other concrete or one of `DataType`, `UnionAll`, `Union`.

A union at a call's top level is split as Julia splits it, each split a fact signature with its own edge.

**Owner-only functions.**

```julia
Compiler.is_owner_only(F)::Bool        # F: a function's type
jl_set_owner_only(m, name)              # the declaration, on the function's binding
jl_set_open_operation(m, name)          # a trait's operation: open to its members
@compiler_options owner_only = true     # the default, a module's scope option (bit 64): @trait_module's
```

- For a constructor, `F` is `Type{T}`: `is_owner_only(F)` is true where `T`'s binding carries the owner-only flag, or where `T`'s module has the scope option `owner_only` and `T` is neither exported nor `public` there ([facts §3](facts.md#3-fact-signatures)).
- `is_owner_only(F)` is true where the function's binding (`F`'s module and the name of its instance) carries the owner-only flag (`BINDING_FLAG_OWNER_ONLY`), which the declaration sets beside the binding's `public` flag, or where `F`'s module has the scope option `owner_only` (§2.1; a submodule inherits it) and `F`'s name is neither exported nor `public` there, but for a function whose binding carries the open-operation flag (`BINDING_FLAG_OPEN_OPERATION`), which the library sets where a trait declares the operation ([traits §12.2](traits.md#122-pirates)); the owner-only flag wins over it. A closure's type is its module's.
- The answer is read where the call is inferred. The code relies on it through its binding edge to the function: a later `public` or `export` of the function ends that code, as a redefinition of the binding does.
- **Base and its submodules carry the option `owner_only`** (set at Base's start, so each submodule inherits it), with the internals packages extend declared `public` (`base/public.jl` and the submodules); the compiler declares `public` the interface other interpreters and lattices extend ([facts §3](facts.md#3-fact-signatures)).
- Every reader of fact signatures reads the same test: inference (`facts_find_method_matches`) and the G2 predicate's test of a dispatch edge (§3.2).

**Not gated:** `invoke` and `hasmethod` at a declared signature resolve it as Julia does, with an invoke edge at the declared signature ([facts §3](facts.md#3-fact-signatures)).

An operation on a value typed by its trait: §7. With keys, an optional extension, two more forms: [extensions §1.3](extensions.md#13-calls-from-code-compiled-per-key).

**Status:** Implemented (gate `n65_owner_only_public`).

### 1.3 Run-time sites

```julia
Effects.nortsite::Bool          # no run-time site, here or in a callee
```

- **A run-time site is a call that records no edge.** Under the facts mode that is:
  - a call whose signature, or one of whose splits, is not a fact;
  - a call at a fact that Julia's method matching gives up on: more matches than `max_methods`, a call after `:latestworld`, an `invoke` it cannot resolve;
  - the fallback of a split over a set's members (§7.2).
- Its result type is `Any`, its exception type `Any`, its effects unknown, except where a declared result types it (§7.1). Codegen emits a dynamic dispatch.
- **It clears `nortsite`,** an effects bit carried to every caller as `nortcall` is, stored inverted in a CodeInstance's effects.

**Status:** Implemented.

### 1.4 `return_type`

`Core.Compiler.return_type` asks what **plain** inference gives for a call. `collect` of a generator, `map` over an empty collection, broadcasting and `promote_op` use the answer, so it must be plain Julia's in the same world, under either policy.

```julia
Compiler.PlainRTInterp(world::UInt) <: AbstractInterpreter      # its own cache owner
```

**At compile time,** in code compiled by facts, `return_type` is decided in this order:
1. The facts answer, when it cannot be wider than plain inference's: a constant, a concrete type that is not a kind, or `Union{}`. It is folded.
2. Plain inference's answer, when it rests on facts:
   - the signature splits into at most four concrete signatures;
   - each has exactly one method that covers it;
   - every edge of each answer, transitively, is at a fact signature or an invoke edge at the method's own signature.

   The answer is folded, with an edge from the caller to each plain answer.
3. Otherwise a call at run time.

**At run time** the answer is plain inference's, from `PlainRTInterp`, which infers every method plainly. Its answers live under a cache owner of their own. No code runs from that cache.

**Status:** Implemented, but for C-47; revalidating cached answers after loads: Optional.

### 1.5 Effects

Under the facts mode no asserted effect applies over a run-time site, at any depth: a method's `@assume_effects` is ignored where its frame's `nortsite` is clear, and a statement's where its call's is ([facts §8](facts.md#8-asserted-effects)).

**Status:** Implemented.

---

## 2. The policy per method

### 2.1 The module option

```julia
Base.Experimental.@compiler_options facts=true
```

- `facts=true` makes every method of the module compiled by facts, unless the method says otherwise. It emits `Expr(:meta, :facts, 1)` at the module's top level.
- The module flag (`jl_module_t.facts`): 0 plain, 1 facts, 2 never by facts (the compiler's own modules). A submodule takes its parent's flag when created. The flag is saved with the module in images.
- **Two more options,** set the same way and inherited and saved alike, serve the trait language's scopes ([traits §13](traits.md#13-scopes-trait-modules)):
  - `bounded=true`: a method that is not bounded at a trait argument is refused (§6.7);
  - `no_pirates=true`: a pirate is refused by the library's definition hook.
- No option decides how an argument is compiled: the value's type does (§6.2).
- A module's other compiler options (`optimize`, `compile`, `infer`, `max_methods`) apply to its code under either policy.
- **An option set after the module's methods ran** applies to the code compiled from then, as Julia's other compiler options do: a method's next call compiles under the new policy, and the code compiled before keeps its own.

**Status:** Implemented (gate `n69_option_after_use`).

### 2.2 The method flag

```julia
Expr(:meta, :facts_boundary)   # compiled in the policy of the code that reaches it
Expr(:meta, :facts_always)     # always compiled by facts
```

- `Method.facts::UInt8`: 0 as its module says; 1 a boundary; 2 always facts. Lowering carries the meta into every method a definition makes (keyword sorters, positional forwarders). It is saved with the method.
- **The boundary flag is the second policy per method.** A neutral method has plain code only (§2.3), so facts code that calls it rests on code that loads may invalidate. A boundary gives facts code a facts copy that no load discards, for the methods where that matters. Which of Base's methods carry it is a choice of the setting, made by measurement ([evidence](../design/evidence.md)), not a rule of the design.

**Status:** Implemented (gates `f2_policy_flags`, `f6_reach_policy`).

### 2.3 One CodeInstance per MethodInstance and policy

- **The policy of a method's code:**

  | Method | Policy |
  |---|---|
  | in a module of flag 2 (the compiler), whatever its own flag ([facts §6.4](facts.md#64-the-compilers-own-code)) | plain |
  | always facts, or in a module of flag 1 | facts |
  | a boundary | the policy of the code that reaches it |
  | any other (a *neutral* method) | plain in the product setting; under the setting `all`, the policy of the code that reaches it (§2.5) |

- **What reaches code:**
  - compiled code and the interpreter reach with the policy of the code they run;
  - the runtime's own entries reach with the setting's default: plain in the product setting, facts under `all`. They are the C API (`jl_call`, `jl_apply` from C), task entry, finalizers, `@cfunction` pointers, a module's `__init__`, staging a generated function, and a compile request (`precompile`, the compile queues).
  - A top-level thunk's policy is its module's: facts for flag 1, plain for flag 2, the setting's default otherwise.
- **A CodeInstance records its policy** in its flags. A lookup asks for the policy the code is wanted in; a CodeInstance of the other policy never stands in.
- **Code inferred anew by a queue that compiles** (the JIT's, an image's native compile) is inferred under its own policy: a MethodInstance under its method's, as the queue reaches it; a CodeInstance whose source is gone or that has been invalidated, under the policy it records. Never under the policy of the interpreter that runs the queue.
- So a neutral method in the product setting has plain code only, whoever calls it. A method that takes the policy of the code reaching it has up to one CodeInstance per policy.
- Under `--trim` every method is plain (§2.6).

**Status:** Implemented (gates `f6_reach_policy`, `n15_image_policy`, `n69_option_after_use`).

### 2.4 Calls between policies

- **In inference,** a callee whose policy differs from the caller's is inferred under its own policy, in an inference of its own. The caller records:
  - a **result edge** where it emits the call and uses its result type, exception type, effects or a constant result as a type;
  - a **code edge** where it inlines the callee, propagates constants into it or evaluates it at compile time.
- **Constant propagation from plain code into a facts callee** infers the callee again for the constants under the facts policy, in a call stack of its own; the result is the caller's, the edges that inference's.
- **Concrete and semi-concrete evaluation** of a facts callee from plain code use its effects as facts inferred them, with a code edge to its CodeInstance; not over a run-time site.
- A facts caller of the compiler's own plain code propagates no constants into it.
- **A callee that takes the policy of the code reaching it** is inferred under the caller's policy, in the caller's inference.
- **At run time,** every dispatch runs the selected method's code of its policy (§2.3), for the policy of the code that dispatches:
  - **from compiled code:** generic calls, `invoke`, and the builtins that call a function: `_apply_iterate`, `invokelatest`, `invoke_in_world`, `_call_in_world_total`, `Core.invoke`, and the operation of `modifyfield!`, `modifyglobal!` and `memoryrefmodify!`. Compiled code of each policy calls an entry of its own, and the builtin passes the policy on to every dispatch it makes;
  - **from the interpreter:** the policy of the code it runs;
  - **from the runtime's own entries** (§2.3): the setting's default.

**Status:** Implemented, but for C-50 (gates `f6_reach_policy`, `n9_fully_typed`).

### 2.5 The setting `all`

```
julia --compile-by-facts={no*|all}      # or JULIA_COMPILE_BY_FACTS=1 where the flag is not given
jl_options.compile_by_facts             # 1 under all; Base.JLOptions().compile_by_facts
```

- Under `all` every neutral method takes the policy of the code that reaches it, and the runtime's own entries reach with facts ([facts §13.2](facts.md#132-the-setting-all)).
- So every method that user code reaches is compiled by facts. The compiler stays plain, and so do the neutral methods it reaches; their plain code in the system image serves it.
- **The system image.** The build writes `sysfacts` beside `sys`: the last image stage again, from the same base image, under `--compile-by-facts=all` (`make sysfacts-release`). Its writer compiles its list as the runtime reaches it, by facts, and an instance plainly too where plain code (the compiler) reached it while the image was written: an image keeps machine code for each policy of code it holds. A session under `all` whose image is the default one loads `sysfacts`, where it exists; otherwise it says so and keeps `sys`.
- **Images are written under the setting:** a package image written under `all` holds code compiled by facts. An image records the policy of each CodeInstance, so it is correct under either setting, but the other setting finds no code of its policy in it. So each setting keeps its own caches: under `all` a depot's package images are in `compiled/v1.13-facts`, beside `compiled/v1.13`, and so is its store across sessions (§9). `Base.julia_cmd()` passes the flag on, so a package precompiles under its session's setting.

**Status:** Implemented (gate `f6_reach_policy`).

### 2.6 `--trim`

A trimmed build has no facts policy. A binary is a closed world ([facts §13.3](facts.md#133-trimmed-binaries)).
- Every method is inferred plainly.
- The image marks every module as never compiled by facts (§2.1's `never`). The binary's runtime, which does not know that its image was trimmed, then finds every method plain.
- Every static call binds its callee's address.
- An operation's call on a value known only by its trait is compiled for the members the build has ([§7.6](#76-a-closed-build)).

**Status:** Implemented.

### 2.7 Fully typed mode

```julia
Expr(:meta, :fully_typed_warn)       # a method: warn
Expr(:meta, :fully_typed_enforce)    # a method: raise
Base.Experimental.@compiler_options fully_typed=enforce   # every method of the module: off, warn, enforce
```

- **Fully typed mode** ([traits §14](traits.md#14-concreteness-and-fully-typed-mode)) is a method's flag (`Method.facts` bits 4 and 8), or its module's option (trait-option bits 16 and 32), inherited and saved as the others are. The method's own flag wins.
- **A method in the mode is compiled by facts** (§2.3): the mode is about the facts the code rests on.
- **The fault of its code at a signature,** known when inference finishes: a run-time site, in it or in a callee compiled by facts (`nortsite` cleared, §1.3), or a call left to dispatch when it runs, in it or in a callee of either policy (`nodyncall` cleared: a call with no target or more methods than inference splits, a lookup flagged ambiguous, or a lookup that does not cover the call where a match is no case (below); and a call that the record of the code as written (§3.4) leaves to dispatch on a path that returns; a call that only throws, and an operation's call on a value known by its trait, are none). The result's type is no fault.
  - **The record reads a call as the code compiles it.** A splat is settled only where every splatted argument has a length inference knows. `!==` and `>:` at two arguments, `TypeVar` at a `Symbol`, `UnionAll` at a `TypeVar` and a folded `return_type` are builtins. A call evaluated to a constant the code puts in its place is that constant. **A lookup is settled for its cases** where every match, of every split of a union, is a case: its static parameters known, its signature within its method's, its method taking the call's arguments, and, where the cases are tested (a lookup that does not cover the call, or more than one match), a signature of the call's length without a vararg tail; and code that runs it without dispatch: the callee's constant in the call's place, or an instance the code invokes. In a session that instance is the match's compileable signature, which a signature at an abstract type or a set has not, but at a `@nospecialize` argument; so a match there is no case, even where the session inlines it. A closed build invokes the instance at the call's own types. Where the lookup does not cover the call, the code tests the cases and raises `MethodError` in the rest, which is no fault ("no method", below); a split no method takes is part of that rest; a method defined later that meets the signature the lookup does not cover ends the code. A lookup with a match that is no case (among them a match whose static parameters are unknown, but one covering match the code can compile), a lookup flagged ambiguous, and one at a vararg signature leave the rest to dispatch. A call left to dispatch reaches only what the code compiles through it.
  - **A call into which constants propagated** is read at its constant's frame where that frame is settled and its instance is not, and is then inlined (§7.6); at both where neither is settled. A call into a member of its own recursion cycle is read at its instance.
- **A recursion cycle shares its members' faults,** as it shares their effects: a call that any member's optimized code leaves to dispatch is a fault of each.
  - With a method in the mode, every member's optimization passes run first, then the faults are joined, and only then is each member's check placed and its code finished. No member is inlined into another there.
  - Without one, the cycle is optimized as in Julia, each member inlined into the members optimized after it, and the faults are joined after the passes. So a caller of any member answers for a call that another member's code leaves to dispatch.
  - The record states the same rule (§3.4): a call into a member of its frame's own cycle has below it the answer the cycle shares.
- **Code with a fault starts with a check:** `jl_not_fully_typed(svec(mi, level, warned, kind, rt))`, a call into the runtime that reaches the library's hook (`jl_set_fully_typed_hook`) in the latest world. Under warn it runs the hook once per check; under enforce at every run, and the hook raises. Without a hook, enforce raises Julia's error.
- **The check is never folded or removed:** the code's effects are neither consistent, nor effect-free, nor nothrow. A caller that inlines the code inlines its check; a caller of the other policy that propagates constants into it infers it again under its own policy (§2.4), check included.
- **Under warn the check warns once per signature in a session:** the sites that warned are the session's, not the code's, which an image keeps.
- **Fully typed code has no check** and pays nothing.
- **Fully typed has one definition, with the setting as its parameter** ([facts §3](facts.md#3-fact-signatures), "What is final"): every call, in the code and in what it calls, is settled in the setting. A session settles a call at a fact signature; a closed build settles every call whose targets it can list.
- **The fault is the closed build's refusal** (§7.6): the mode asks whether code is fully typed when closed. Code without a fault at a signature is what a closed build compiles from that signature with no call left to run time, and no other code. Both read one rule: a run-time site is a call that neither the caller's types nor the members resolve.
- **A call no method takes, "no method":** a `Core.throw_methoderror(f, args…)` in the checked code where no method applies at the types the statement knows, or where the call is ambiguous there (at concrete types the lookup lists no method for an ambiguous call, so the ambiguous methods are asked apart). A statement where a method applies at those types is the rest of a split, and no fault; a closed build's call at a set with no member is none either: no value reaches it (§7.6, `IR_FLAG_NO_MEMBER`).
  - **Its owner** is the method whose code makes the call, as written (a call inlined from a constant's frame is its callee method's): that method's own mode first, then its module's (`jl_method_fully_typed`); a module's mode does not cover its submodules. Otherwise the program's own code answers: the modules of the entry methods (the check's mode's `program` (`CompileMode`); a build's `trim_program!`) and their submodules. A root module (Base, a package) is no other module's submodule.
  - **Lifting:** the statement is also the first owned frame's on each chain of calls that can only raise because of it, named at that frame's line with the call it makes there. A call is read as written, every arm of one call of one method at one line together: it can only raise where no inlined arm leads out of its code and every invoked or dispatched arm infers `Union{}`. The chains run through every caller the verifier saw.
  - **Severity:** refused where a frame that answers for it is in `@enforce_fully_typed`, or is the program's own code and the program asks; reported in `@warn_not_fully_typed`, and in the program's own code in a build that does not ask; otherwise counted, per package. The message names the owners of the failing call's function and argument types, at any depth (Lemma O).
  - **In a package's check,** a statement whose call holds a stand-in or a set of the checked module is that module's (`verify_standin_owned`).
- **The check of a package** (`closed_check(…; package = true)`, [traits §14.3](traits.md#143-the-package-check)): a set's members are not final there, so the closed rules that are a program's (`closed_program`) are not taken: a split over the members, a fold on a membership's absence, a choice at a set evaluated at compile time, a `Callable`'s split.
  - An operation's call, a declared function's call (read through `closed_package_check`) and a call that a program's build branches over the members at (the function barrier) are inferred at their declared or as-written result. Each is flagged `IR_FLAG_OPEN_SET` wherever the check leaves it to dispatch (an operation's call it does not split, whose split has no case, or past its candidates), and so is a declared call's check of its result (`Core._declared_result`); the verifier takes them as resolved: a program's build branches over the members it has, or resolves the call at each instance.
  - **It stops at a declaration** ([traits §14.3](traits.md#143-the-package-check)), the mode's `modular`, on for a package's check: a declared function's call with no open argument (`declared_call_result`, `closed_modular_result`) is settled where its signature is trusted (`declared_entries_trusted`: Base's and Core's by the module chain; a package's for the functions its mark lists), a method covers it (`findsup`), no argument carries the checked module's code (`carries_module_code`, against the mode's `root`), and no argument is known beyond its type but a function of another module. Its result is the declared one, narrowed by Julia's own cached result at a dispatch tuple (`jl_rettype_inferred`, world-checked and policy-aware), else the declared one where concrete; a cached condition, or a cached result disjoint from the declaration, leaves the call inferred. The call becomes the declared call (`DeclaredResultInfo`), flagged `IR_FLAG_OPEN_SET`; its callee is not inferred. The settled calls are recorded (`ClosedCheck.settled`) for the library's residuals.
  - The wrapper of a value known only by `X` is `Compiled{<:X}`.
  - The compiler's rules stay: joins within 64, a call compiled at its own argument types, `@nospecializeinfer`, the invoked code's policy, the call in the latest world, `Callable`'s `_apply`.
  - The mode's `hook` is called at each known call, no builtin's, that takes an open value (`declared_open_argument`): the library's boundary pass. The members the check assumes at a place are its input (the mode's `assumed`).
  - **No method of a function the module does not own is final there either:** other packages add methods in the programs that use the module, as they add members. At a call the check resolves at an argument typed by an abstract type that is no set (a field typed `S`, an assertion `x::S`, an undeclared function's abstract result), the hook is asked too, `hook(interp, f, argtypes, sv, :abstract)`, and the library judges the call ([traits §14.3](traits.md#143-the-package-check)). The call itself is inferred as written.
  - The check's code is not added to `newly_inferred` and not compressed, and is taken out of the caches at its end (`jl_mi_cache_remove`, `closed_drop!`).
  - **A package's check keeps the typed code as written of each frame at a stand-in** (`ClosedCheck(…; unopt = true)`): a copy of the frame's code after inference annotates it and before the optimizer rewrites it, for each instance whose types hold a stand-in, not a constant's frame. The library's walk reads its type tests there, from the check's own inference ([traits §14.1](traits.md#141-the-opaque-stand-in)); the copies live with the check and reach no image.
  - A check kept between calls is of the mode it was made in.
- **A call settled when closed and not in a session** (an operation called at a value typed `Any`, which a build branches over the operation's methods) is no fault of the mode. The check's report lists such calls apart: they are the difference between fully typed when closed and fully typed in a session ([traits §14](traits.md#14-concreteness-and-fully-typed-mode)).
- **The check that answers for the build is the build's own code, run in the session:** `Compiler.closed_check(mis, world, overlay)`.
  - It infers the method instances `mis` and what they reach by a closed build's rules (§7.6), every method plainly, in the build's rounds, and runs the build's verifier over the result.
  - Its code has an owner of its own, the check's object (`Compiler.ClosedCheck`). No other inference finds it, so the session's code holds none of the build's splits.
  - Its code keeps its trees from round to round: a further round infers again every instance whose inference read the members in an earlier round, with its callers. An instance whose split was met in a constant's inference counts with its nearest caller whose result is cached, whose code holds it.
  - A check made afresh ends its code with it. A check kept between calls (`keep`; the library keeps one per entry signature and build Base) keeps its code, with its trees, and that code ends as any code does, by the definitions after it.
  - At each call of a kept check, the code whose inference met an operation's call or a split read the program's members. Where the members are those its splits were inferred with, it replays what its inference noted of them; where they differ, it is inferred again, with its callers.
  - It asks memberships in `world`, as a build asks them in the world it compiles for.
  - `overlay` is a method table with the methods a build replaces in Base ([traits §16](traits.md#16-compiling-ahead-closed-programs)). The check's inference and its verifier look methods up through it, laid over the session's, as Julia's `OverlayMethodTable` does.
  - It returns the calls a build would refuse and each instance's caller. The library's `fully_typed` is this list, with root causes from the record of each inferred call in the session (§3.4): the calls the session leaves to run time, each argument's reaching definition, a call's result followed into its callee's record.
- **The mode's hook asks that check** for the signature and raises, or warns, only where it lists a call.

**Status:** Implemented (gates `n9_fully_typed`, `n111_uncovered_lookup`, `n112_covering_lookup`, `n114_cycle_shares`, `n115_ambiguous_lookup`), reading the optimized code, but for C-189; reading the record of the code as written (§3.4): Planned, with its rules for a call as written and for constant frames, and the owner of a "no method" as written, but for C-187; what a closed build compiles through a call it leaves to dispatch: Open ([open issue 286](../open-issues.md#5-implementation-and-measurements)). The check of a package: Implemented (gates `n83_package_check`, `n84_package_composes`, `n85_check_leaves_nothing`, `n95_abstract_residual`), but for C-175 and C-176.

---

## 3. The dependency record and the deep class

### 3.1 The record

A CodeInstance's edges name everything its code assumed:
- **dispatch edges:** facts at signatures, including "no method" and "ambiguous";
- **result edges:** an emitted call whose result type, exception type, effects or constant the caller used as a type. Nothing else is a result edge;
- **code edges:** the identity of each inlined, constant-propagated or concretely evaluated callee: the method and a digest of its lowered code;
- **binding edges:** the global bindings it reads;
- **layout identities:** the types whose fields it reads, by path and layout;
- **absence edges** and **positive memberships** it folded (§4.8, §5.6).

The backedge iterator, `verify_method`, codegen's walkers and the image writer read every kind. Targets are named by identities stable across sessions where one serves (§9).

- **A positive membership is recorded as its entry.** Where inference folds a positive answer through an entry (§4.8), or a dispatch match passes through one (§5.3), the entries the answer rests on join the record: each entry in force in the world being inferred on a `TypeName` reachable from the member (its supertypes, parameters and entries' instances) whose set reaches a set the question names. A chain of memberships records each link.
- The code's worlds start no earlier than the latest of those entries'. An entry in the record takes no backedge: the membership's method takes it (§5.6). A redeclared membership keeps its answer; one taken back deletes its method, which ends the code (§4.3).
- Validation of a loaded image's record takes an entry's worlds where the entry is in force in the session, and refuses the code where it is not (§9).
- **A dispatch edge keeps the call's signature where the call reached an instance wider than its own match:** a method compiled once at a set (§6.3) or inferred without specializing on a `@nospecialize` argument (`Base.@nospecializeinfer`), and a call of `!==`, whose one method is inferred once, at `(Any, Any)` (`Base.@nospecializeinfer`), while the call is matched at its own types. The edge names the call's signature with the instance, and so does its backedge. A method defined later invalidates the caller only where it replaces the matched method over the part of the call's signature it meets. So a caller at `Int` of `Base.@nospecializeinfer k(@nospecialize(x))`, which reaches the instance `k(::Any)`, stays valid when a method `k(::String)` is defined. The callee's own invalidation reaches the caller as through any backedge.

**Status:** Implemented, but for C-51 and C-52 (gates `f7_membership_edges`, `n21_callsig_backedge`).

### 3.2 G2 as a predicate

When a CodeInstance of either policy is finished, the **G2 bit** in its flags records whether it is **deep G2** ([facts §1](facts.md#term-deep-g2)):
- every dispatch edge of its record is at a fact signature;
- every callee among its edges is a CodeInstance that carries the bit.

The rest of the record needs nothing more: a binding edge, an absence edge (only a membership of its pair breaks it, by an owner or a pirate: [facts §10](facts.md#10-memberships)), a positive membership, an `invoke` edge at a declared signature. An instance whose edges are bindings only carries the bit.

**How it is decided.** A callee is finished before its callers, and its bit is final then. So the bit is decided from the record's own edges and their bits, with no walk.
- **An inference cycle** is decided as one: where every member's record passes, every member carries the bit; otherwise none does.
- **An edge names the callee's code where it exists when the caller finishes.** Where inference had no CodeInstance for a callee when it reached the call (a recursion through it, a limited inference) and the callee was finished before the caller, the edge names the CodeInstance of the policy the call reaches, valid in the caller's worlds. The backedge is the same, on the instance: a definition that changes dispatch at the callee ends the caller; of the callee's code, only the CodeInstance named does.
- **A callee named by its MethodInstance alone** (it had no code when the caller finished), outside the instance's own cycle, does not carry the bit: its backedge reaches the caller from whatever code it gets.
- **An edge that names a Method alone** (a callee whose inference gave up) names no code, and holds no backedge.
- The bit is kept with the CodeInstance in images.

**Readers.** G2's claim ([facts §2.2](facts.md#22-g2-stable-caches)), strict mode's walk ([facts §11.2](facts.md#112-strict-mode)), the image's rule for what it keeps (§9), and the counts of the evidence read the bit, and nothing else.

**Status:** Implemented (gate `f4_g2_bit`).

### 3.3 One compiled code per result

- **An instance's code is compiled once per result.** A CodeInstance that a compile request brings and the cache does not hold takes the code of an equivalent one in the cache: of the same instance, owner, policy and result type, valid in the request's world.
- Every entry of the instance's cache is a candidate, a compiled one first. Only where there is none is the new one cached and compiled.
- A static call binds its callee's address. A callee's invalidation invalidates its callers through their edges, as in Julia.

**Status:** Implemented.

### 3.4 The record of each inferred call

§3.1's record is the code's edges: what its validity rests on. This record is of the code's calls: what the checks read.
- **What it holds.** Inference keeps, with each code instance it makes in a check, and in a session for code in a fully typed mode, a record of each call its code as written makes:
  - the statement, and what settled the call: a fact, a split, an operation, a declared function, a `Callable`'s call, a builtin, a constant; or a run-time site, a call left to dispatch, "no method";
  - whether it returns, only raises, has its result from a declaration, is left to the program's members or is marked to be inlined (§7.6);
  - what lies below it in the code it invokes: a run-time site, a call left to dispatch;
  - its targets among the code's edges; a code instance among them that holds no code and no record (an edge made for a result inference did not cache, or the code instance of a frame inference limited) stands for its instance, which the caller's code invokes;
  - for a call not settled, its callee, its argument types and each argument's reaching definition (a value a call made names that call's function; a variable joined from paths of different types, the types);
  - for each value its code returns whose type is not concrete, that value's reaching definition;
  - for an operation's split in a closed build, whether a branch's result is wider than the operation's declared result (asserted) or disjoint from it, as the build's inliner decides each case (§7.6): its result is the constant the inliner puts in place, else the result of the code it runs, the instance's where it is invoked (a concrete result too large to put in place is invoked) and the constant's frame's or the semi-concrete code's where it is inlined, both read where the optimizer decides which;
  - for a member of a recursion cycle, the answer the cycle shares (§2.7), and each of its calls into the cycle flagged;
  - for a constant's frame, the bits of its finished code, which no code instance keeps.
- **When it is written:** where the call's result is final, before the optimizer. It reads each call by the rules of §2.7.
- **A recursion cycle.** A call into a member of its frame's own cycle takes no bits from that member, whose code is not finished. Where the cycle is finished, every member's answer is the cycle's: each member's own (its record's, or, for a member inferred without one, its code's bits after the optimizer's passes), joined. Each member's record keeps it, and has it below each of its calls into the cycle. So the answer is the same whatever member was inferred or finished first. A member without a record joins by its bits, which hold the cycle's merged effects ([open issue 298](../open-issues.md#5-implementation-and-measurements)).
- **Settled below.** A call into which constants propagated is read at its constant's frame where that frame is settled below and the call's instance is not (§2.7). What lies below a record is settled where every row of every record it reaches is settled and every target with no record has code whose bits (`nortsite`, `nodyncall`) are set; a target with no code yet is not settled. So the answer is one for each strongly connected component of the records' targets, whatever the order of the questions, and it is kept in no record. A constant's frame inferred without a record (in a session, a callee in no fully typed mode) is read by its code's bits; a frame whose record the mode keeps but inference limited, so that it has none, is read at its instance.
- **In a check, a row written while a target had no code yet is read again** where the check's inference is finished (its last round), over the finished records: whether a call into which constants propagated is read at its constant's frame, at both or at its instance, and what lies below it. A match inference had not reached is inferred by another entry or by the build's queue, so the answer at writing depends on the order of the entries; read again, it does not on the cases checked (gate `n113_marking_order`). Inference itself does: whether it propagates constants into a call ([open issue 297](../open-issues.md#5-implementation-and-measurements)). The reading is one pass, and a cycle's answer is not computed again after it ([open issue 300](../open-issues.md#5-implementation-and-measurements)). In a session a row written while a target had no code is not read again ([open issue 299](../open-issues.md#5-implementation-and-measurements)).
- **Where it is kept:** in the code instance's `analysis_results`, so with the code's owner, policy, worlds and invalidation, and in an image with the code.
- A record made again for code made earlier is used only where the code it describes, of the same policy, has the same result and effects.

**Status:** Planned: written in every check and for fully typed session code; read by `fully_typed`'s session sites and root causes (traits §14; gate `n110_session_sites`), by no check (E-598, E-600); settled below per component (gate `n109_settled_below`); a recursion cycle's shared answer (gate `n114_cycle_shares`); a check's rows read again over its finished inference (gate `n113_marking_order`); asserted and disjoint results (gate `n116_declared_results_named`); but for C-187.

---

## 4. Sets and memberships

### 4.1 Sets

- **A set** is an abstract type whose `TypeName` has the `open` bit. A trait's declaration sets it; a set is open from its declaration.
- Every other abstract type is closed, Base's and Core's included.
- **`never_member`:** a bit on Core's kinds (`DataType`, `UnionAll`, `Union`, `TypeVar`, `Module`), the builtins' types, opaque closures and the memory types. A membership of one is refused.
- A set's declared supertype is `Any` or a set. A closed abstract type is never a member of a closed abstract type through a set.
- **A set's `TypeName` carries its contract,** written once by the library at the declaration and saved with it in images ([lowering §2](lowering.md#2-trait)). The same slot holds a closed abstract type's contract, which `jl_declare_contract` writes (§7.1). A set's contract holds:
  - **the operations, each an entry** (`jl_set_contract_operations(X, ops)`, an `svec` of entries): the function; the declared signature, a tuple type with the receiver at the set's instance `X{P…}` under the set's parameters and the operation's own variables (`Tuple{typeof(kget), KVec{T}, Int} where T`); the declared result in the same variables; the default's method where a default serves the operation, else `nothing`; and, where given, the positions the operation types `Self`, an `Int` (bit 0 the result, bit i the i-th argument, `Self` or `Type{Self}`), which §7.1 reads;
  - the declared fields, with their types and whether read-only;
  - each parameter's definition;
  - whether the set erases by default (`@default_dynamic`), a bit the method definition reads to make forwarders (§6.3).

  The compiler reads it without an edge: it never changes after the declaration.
- **`Core.declared_fieldtype(X, name)`** is the set's `fieldtype`: the declared field's type, or `nothing`; `Core.declared_fieldtype(X, name, :const)` its read-only flag (`jl_set_declared_fields_const`). Inference folds it at a constant set and name with no edge; at a name not constant it gives `Union{Nothing, Type{T}…}` over the declared fields.
- **An operation is no method.** An entry without a default has no method at the set: the set has a method of an operation's function only where a default serves it ([traits §4.1](traits.md#41-operations), [§4.2](traits.md#42-defaults)). A closed type's entries are made from its operations' methods at `::T`, with the result `Any` (§7.1).
- **An entry declared `::Self`,** with its receiver typed by the set, declares the set at the receiver's parameters: each member's method is checked to return the receiver type, the member's or its forwarding field's ([traits §4.4](traits.md#44-self)), which is a member there. A result that names `Self` inside another type declares none.

**Status:** Implemented.

### 4.2 Memberships

- **A membership is an immutable entry on the member's `TypeName`,** never on the set's:
  - the set;
  - the member pattern: `S`, `S{T} where T`, an abstract type, a set instance, `Type{S}`;
  - the set's instance for the pattern (`X`, `X{T}`);
  - the receiver: the member itself, its forwarding field, or none where defaults serve every operation (what keys would read, [extensions §1.2](extensions.md#12-the-key-as-a-type));
  - `min_world` and `max_world`;
  - the declaring module;
  - the forwarding field, if any.
- A `TypeName`'s list of entries is replaced copy-on-write; readers take no lock.
- `jl_declare_membership(member, set_instance, declarer, by, receiver)` declares one. The library checks ownership and the contract first ([traits §5.10](traits.md#510-checks)).
- `jl_delete_membership(member, set_instance, deleter)` takes one back (§4.3). The library checks ownership first ([traits §5.13](traits.md#513-taking-a-membership-back)).
- **A pattern's variable bounded by a `Union` of types** (`I where {I <: Base.BitInteger}`) is declared as one entry per type of the union.
- **`struct S <: X`** with a set `X` makes `X` the declared supertype of `S`, as for any abstract type: subtyping answers `S <: X` by the chain. The library's `@implement X S`, which the language requires after it, declares an entry like any membership's, recording the receiver ([lowering §3](lowering.md#3-implement)). It changes no subtype answer; the readers of the entry lists see the membership: images, the member hook (§10.4), the ambiguity report (§5.4), the candidates (§7.2).

**Status:** Implemented.

### 4.3 Worlds

- A membership is declared as a method is inserted: under the world counter's lock, the entry gets `min_world = counter + 1`, is published, and the counter advances.
- **Strict mode's check** runs between the entry's publication and the advance: the ambiguity report (§5.4) is asked for its findings in the entry's world. Under the lock nothing else can enter that world, so it is asked before the counter reaches it. On a finding the entry is **retired before it begins** (`max_world = counter`): live in no world, never removed from its lists, which readers walk without a lock. A redeclaration's old entries are in force again, the counter does not advance, and the declaration throws. The set's candidates and the image's list of memberships take the entry only once the check passes.
- **The walk (§5.5) and the ambiguity report run in the entry's world before the counter advances to it,** so no task runs, in the new world, code the membership ends.
- A type whose only entry is retired keeps a non-empty list: the presence tests that read the list's length stay conservative.
- The library's declaration is followed by `Expr(:latestworld)`, so the declaring code sees its own membership.
- A task in an older world does not see it.
- **An entry ends as a method's deletion ends a method.** It ends in two ways, and is never removed from its lists, which readers walk without a lock; a reader skips an entry not live in its world.
  - A redeclared membership gives the old entry a `max_world`, declares a new one, and invalidates the code compiled for the old membership and the callers that folded against it.
  - **A membership taken back** (`jl_delete_membership`): under the world counter's lock its entry gets `max_world = counter` and its method (§5.6) is deleted in the same world; the walk for the removal runs (§5.5); then the counter advances. The entry leaves its set's candidate index and the image's list of memberships, and the member hook's kept answers for the pair (§10.4) go with it. A pattern's entry ends every member it made.
  - A trait's membership in its supertraits and `Dynamic{X}`'s are the trait's declaration, and a member by its definition is its type's: none is taken back alone ([traits §5.13](traits.md#513-taking-a-membership-back)).
- **`Callable`'s memberships** are entries like any set's (§7.4): every `Function` by Core's entry.

**Status:** Implemented.

### 4.4 Transitivity

- `A <: B` and `B <: C` give `A <: C`, whichever link is a declared supertype, a membership, or a set's membership in a set.
- **`<:`, `isa`, intersection and dispatch read the same relation,** so `isa(x, T)` and `typeof(x) <: T` agree.
- The entries of every type on a member's supertype chain are consulted.
- A composed membership holds from the latest `min_world` of its links; with several chains, from the earliest of those.
- A membership that would close a cycle among sets is refused, by a check over every path.

**Status:** Implemented; not at a `never_member` type under a member's closed supertype (C-191).

### 4.5 Subtyping

- **A membership is one more supertype of its member, inside subtyping's walk.** Where `S`'s supertype chain does not meet an open `X`, `jl_subtype` takes the entries of `S` and of each type on its chain. For each entry, it continues the same walk from the entry's instance, in the same environment, as it continues from a declared supertype. The pattern's variables join the walk as existential variables. The choice among a type's entries is made as a union's is.
- So set-in-set entries are followed transitively, and a miss is `false`.
- **Parameters are invariant.** With `S`'s entry for `X{Int}`: `S <: X{Int}`, `S <: X{<:Real}` and `S <: X{>:Int}` hold; `S <: X{Real}` does not.
- **A method's `where` variables and `X{<:T}`'s existential variables** are the walk's own. So dispatch at `f(::X{<:T})` and `f(::X{T}) where {T}` sees members as `<:` does.
- **Only entries whose set reaches the queried set are choices.** Reachability between two `TypeName`s is memoized per world range. So a type with many entries on its chain (BaseTraits' families on `AbstractVector`) costs a walk only for the entries that can lead to the set asked about.
- **A membership adds subtype answers, never type equalities.** Inside an invariant parameter, two types are equal where they are equal by their declared structure: the equality test consults no entry. So `Vector{Union{X, S}}` and `Vector{X}` are two types in every world, whether or not `S` is a member of `X`.
  - A type variable bound inside the invariant parameter belongs to the equality: its bounds are compared without entries. A variable bound outside it is asked with entries, as at the top level.
  - A variable's bound is a subtype question: `Vector{<:X}` takes both, once `S` joins.
  - `<:`, `isa`, `==`, intersection and dispatch read the one rule, at a concrete container type and at an abstract one (`AbstractVector{X}`), in code compiled before a membership and after it. So a test compiled before and the same test asked fresh agree.
  - The membership's walk replays no method that names the set only as an invariant parameter (§5.5): no type under it changes.

**Status:** Implemented.

### 4.6 One instance per member

A membership that would give a member a second instance of a set, differing in a parameter that is not an input, is refused at `jl_declare_membership`. The runtime checks it: exactly for a concrete member; for a pattern, by intersecting it with each pattern that already reaches the set. The library reports the refusal as `ImplementError`.
- **The runtime knows a set's inputs:** the library writes them once at the declaration, before the set has a member (`jl_set_input_params(X, mask)`, a bit for each of the first eight parameters, on the set's `TypeName`; images keep it).
- The check asks the member against the set at the new instance's input values, its other parameters free. A redeclaration ends only the entry at the same input values.
- **An entry's instance is compared parameter by parameter.** A member is in the instance its entry names. So this check, and the test whether a member is in an instance, pair an entry's instance with the instance asked about parameter by parameter, and do not read two instances as overlapping (§4.9).
- **An image's membership at activation** is treated as a declaration: a second instance is refused with a warning, and an older entry in force for the same member, set and inputs ends where the activated one begins. Two images that declare one membership leave one entry in force, the later image's.

**Status:** Implemented (gates `n10_inputs`, `n12_image_instances`).

### 4.7 Three layers

Questions about open sets are answered in three layers:
- **`<:` and `isa`** read the entries: the answer in the current world.
- **`jl_type_intersection`, `jl_has_empty_intersection`, `obviously_disjoint` and the type cache** stay exact in the current world: a known member keeps the exact result; a concrete non-member gives `Union{}`; an abstract type that no entry relates to the set meets it as their intersection `All{X, T}` (§4.9): the members of `X` below `T`, whenever they are declared. Dispatch's match construction and the inliner's union split see only members. A concrete type no entry of whose chain can reach the set is obviously disjoint from it, by the reachability of §4.5.
- **`jl_could_join(S, X)`** answers whether `S` could become a member of `X`. Inference's lattice uses it, to know which negatives need an edge (§4.8); dispatch's match construction does not.

**Status:** Implemented.

### 4.8 Negatives fold with an edge; positives through entries

- **A question about a set's declaration** (its contract, its declared fields) is no question about its members: the compiler answers it at a constant set, without an edge.
- **An answer about a set that inference does not fold is not consistent,** and a call given a set's type as a constant is not evaluated at compile time: code run by the compiler records nothing for the questions it asks. A shortcut that settles a question by the types' structure (whether a membership could join two types; whether a positive came through an entry) covers every shape subtyping walks: a `Vararg` tail, `Type{S}` against a type that is no set, a parameter through a declared supertype.
- **A lookup at a call that names a set relies on the absences of what it drops.** A method whose type at a position is no member of the set there (`g(::S)` at a call at `X`) is dropped; the lookup returns one absence per set, at the union of the dropped types, or every membership of the set where no pair can be named. Inference records them with the call.
- **A builtin's test, or the optimizer's pruning, by an empty intersection about a set proves nothing where no frame records the pair** (`===`, a store, `invoke` at an instance, a `Callable`'s argument check). A store's unproved test about a set is not consistent, as an unfolded `isa` is not.
- **A choice among methods at a set that the code leaves to the run is such an answer,** and so is `applicable` there: neither is evaluated at compile time. `hasmethod`'s "no method" at a set folds only with the absence edges of the pairs the lookup dropped: not where the types name a set, nor where a method that meets them rests on memberships. In a closed build, where every set's members are final (§7.6), none of these is such an answer: the choice and `applicable` are evaluated at compile time, and `hasmethod`'s "no method" folds, as in plain Julia. A type in a pattern bounded by a set (a kept form, `Compiled{Z} where Z<:X`) is no final non-member: its membership rests on its parameter's.
- **Code that relies on a pair's absence holds only in the worlds where the absence does:** a folded negative, and a lookup that dropped a match met only at an intersection no type is in, cut the code's worlds to those in which no membership of the pair is in force. **A positive answer through an entry** records the entries of either side, both bounds of each type variable included; the code's worlds begin at the latest of them.
- `has_open_set(t)` is true when `t`, a parameter of `t`, a component of a union or intersection in `t`, or a bound of a type variable in `t`, lower or upper, is an open set (or, with keys, a key: [extensions §1.2](extensions.md#12-the-key-as-a-type)); it is cached on the type object. `isa_tfunc`, `subtype_tfunc`, `typeassert_tfunc`, `tmeet`, `typesubtract`, the `hasintersect` sites and `Conditional` refinement consult it before folding a negative.
- **A negative answer about a type and a set folds where it holds in the world, with an edge.** For a concrete type `S` and a set `X`, Core's `Callable` among them (§7.4), "`S` is not an `X`" is folded, and the code records an absence edge at the pair (§5.6). A membership of the pair declared later invalidates that code, as a method definition invalidates a call that found no method ([traits §3.4](traits.md#34-open-and-closed), [facts §10](facts.md#10-memberships)). An image's code with such an edge is checked when the image is validated (§9).
  - It holds wherever the code is compiled: while a declarer of the pair is still loading, and for a type or set of `Main`.
  - **No edge is needed** for a closed abstract type or a type with the `never_member` bit: their answer never changes.
- **A test proves its own positive.** In the branch where `x isa X` holds, `x` is known as an `X`, where `X` is under what was known of `x` (a value typed `Any`, or by a supertype of the set). The test ran, so no edge is needed and no world is raised. Nothing else is refined: the other branch keeps what was known, and a type that could still join `X` is not dropped from the true branch. So a result annotation at a trait, `f(…)::X`, gives callers a result known as `X`.
- **A positive answer folds only through an entry,** with an edge to the membership's method (§5.6), and the fold raises the CodeInstance's `min_world` to the entry's. So a task in an older world never runs code that assumed the membership.
- **Code generation decides the positive answers inference folded.** Where compiled code tests a value whose type inference knows, a concrete member `S`, against a set `X` that `S` is under through an entry, the test is decided when the code is compiled. That holds for `isa`, `<:` of constant types, a `typeassert`, the field test of `new` (a struct's field typed by the set, the box's `object` among them), and a store into a field or an element typed by the set (`setfield!`, `memoryrefset!`: storage typed by the trait). Inference records the edge to the membership's method for each such test, as for a folded `isa`, so the code rests on the membership as any fold does: a membership taken back ends it (§5.6).
  - **The proof travels with the statement.** Inference folds `isa` and `<:` to constants. For `new`, a store and a `typeassert` it flags the statement whose type tests it proved (`IR_FLAG_TYPES_PROVEN`, beside the effect flags), each test through an entry with the entry recorded; inlining keeps the flag with the statement. Code generation decides a test through an entry only in a statement that carries it. A store's flag is not its `nothrow`: a store may still throw at its bounds.
  - **So the box a forwarder makes at a member's type tests nothing when it runs** (§6.3, [traits §7.8](traits.md#78-erasing-by-default-the-forwarder)). Where the box does not escape, code generation passes it by reference, and it needs no heap of its own.
  - A value whose type is only known as `X`, or wider, is tested when it runs, as Julia tests a value against any abstract type.
- **An intersection no type is in folds the same way.** For an abstract type `S` that is not a set and a set `X`, the pair (`S`, `X`) is relied on where `All{S, X}` is unmet in the world (§5.4). Its absence edge is met once a type under `S` is a member of `X`, so such a membership invalidates the code that relied on it.
  - Inference folds `isa` of a value of `X` against `S` to `false`.
  - Dispatch's lookup drops a method match whose argument is met only at that intersection, even one more specific than every covering match, and reports the pair's absence edge, which inference records (§5.4). So no instance is compiled at `All{S, X}`: a call `describe(t)` at `t::ColTable` matches `describe(::ColTable)` alone, not `describe(::AbstractString)`.
  - A component under a `where` (`All{AbstractVector{T}, X} where T`) is met where a member is under the component for some value of its variable. A set written with free parameters (`Callable{A, S}`, a parametric set written bare) is asked as the set.
  - An intersection of two sets, two instances of one set among them (§4.9), is not relied on: a type may join both, and the lookup keeps a match at it.
- **Core and Base's own negatives.** Code compiled while Base is built at such an intersection is invalidated, with its callers, at the end of Base's build, in a new world; the image's later code drops the match.

**Status:** Implemented, but for C-51, C-77 and C-79 (gates `n2_open_abstract`, `n18_closed_after_load`, `n20_unmet_lookup`, `n31_isa_narrows`).

### 4.9 Intersections

```julia
Core.All{X, Y}
```

- **`All{X, Y, …}` is an intersection type,** the dual of `Union`:
  - `S <: All{X, Y}` when `S <: X` and `S <: Y`;
  - `All{X, Y} <: Z` when some component is a subtype of `Z`, and `<: All{Z, W}` when it is a subtype of each.
- **Normal form:** components flattened, sorted by the order `Union` uses, deduplicated; a component that is a subtype of another by declared supertypes absorbs it; two closed types with no common subtype give `Union{}`.
- **Normal forms read declared supertypes only.** A membership never absorbs a component of an `All` or a `Union`: `Union{S, X}` stays as written where `S` is a member of `X` by an entry. So a type expression gives the same type object in every world, and two types inside an invariant parameter are equal in every world or in none (§4.5).
- `jl_type_intersection` of two sets, or of a set and an abstract type, that no entry relates is `All{X, T}`, with their known common members' exactness kept (§4.7). A type meets an intersection as the intersection of its meets with each component.
- **Two instances of one set.** A member has one instance for each value of the set's inputs (§4.6).
  - `X{A}` and `X{B}` are disjoint where they agree in every input and differ in another parameter.
  - Where they may differ in an input (two values, or an input a variable leaves free), a type may be a member of both, so they meet as two sets do: their intersection is `All{X{A}, X{B}}`. It is met where the entries put a type in both (an entry that leaves the input free, or one entry at each value) and unmet otherwise.
  - So neither of two methods at such instances is more specific, and a call with a member of both is ambiguous (§5.4, §7.4). A method at the intersection resolves the tie.
  - Inside an invariant parameter two instances are equal or different as written (§4.5). An entry's own instance is paired with the instance asked about parameter by parameter (§4.6).
- `type_morespecific_` ranks `All{X, Y}` above each component, and an intersection with a closed component as a closed type against an open set (§5.2).
- **At an argument typed by an intersection,** the split's candidates are the first component's that are members of every component (§7.2).
- The negative-fold rule (§4.8) treats each component.
- It takes any number of components: `All{X, Y, Z, …}`.
- **The encoding.** `All{X, Y}` is the abstract type `Core.All{Tuple{X, Y}}`, built in its normal form; `Core.All{Tuple{X, Y}}` written so is the same type. The wrapper `Core.All` is an artefact of the encoding, not a type to write. No code reads an intersection's name, supertype or parameter as those of an ordinary type: every site that does (the typemap's names, the fold gates, type instantiation, the variable-occurrence walks) has a branch for it.
- **In the normal form, further:** a variable as a component is in a covariant position, and the diagonal rule applies to it; a `Union` component distributes (`All{Union{A, B}, Y}` is `Union{All{A, Y}, All{B, Y}}`); a component that is itself an intersection under a `UnionAll` is flattened; two closed components whose intersection Julia computes exactly are replaced by it.
- **Its name** is not exported by `Core`.

**Status:** Implemented, but for C-149 (gates `n8_callable`, `n10_inputs`).

### 4.10 Type values

A type value is a member of a set only by an entry whose pattern is `Type{S}`. Such an entry is kept on `S`'s `TypeName`, marked as being for the type value, not on `Type`'s. `jl_isa`'s branch for a type value and `intersect` consult such entries. An entry for `S` answers `S <: X`, never `S isa X`.
- A kind of type object (`DataType`, `UnionAll`, `Union`) meets a set that takes a type value, by its own entry or by one of a set that joins it. So a call at an argument typed by a kind finds the set's method. The membership that first gives the set a type value invalidates the callers at a kind, as any membership does (§5.5).
- A match at a kind, or its absence, rests on the set's entries for type values, which are held on each value's `TypeName` and on no type of the query: its worlds are cut to theirs.
- **Narrowing to a set never leaves the set.** Julia's intersection of a kind and a set of type values (`Type` and `CellType`) cannot say the part inside the set, and gives the kind. An assertion (`x::X`, a declared result) and the branch of a test (`x isa X`) narrow to the set there: the value is of the set. The meet is then the set, which holds the part, never a type outside it. A variable the test is on is of the set in the branch, though the set is under no kind in Julia's lattice (`T::Type` after `T isa CellType`).
- **A tuple holds a type value by its kind** (Julia's: `typeof((Int,)) == Tuple{DataType}`), so a type value read back from a tuple is typed `Union{X, Type}`, and a loop over a vector of type values (`iterate`'s tuple) loses the set ([open issue 270](../open-issues.md#4-design)).

**Status:** Implemented (gates `m1_typevalue_isa`, `n77_closed_type_values`).

### 4.11 Inference's world

Membership queries during inference run at the world being inferred for, not at the world the compiler runs in.
- That world is the task's **query world.** Inference, method matching (`ml_matches`, with the world it is given) and a declaration's walk set it for the length of their query.
- It is restored as the task's world age is, by an exception handler too. Another task never sees it.
- Elsewhere a membership question is asked in the task's world age.
- An image's methods are inserted with their membership questions asked in the world the methods begin in, not in the older world package loading runs in.

**Status:** Implemented.

---

## 5. Dispatch

A method whose signature names a set is a plain method at that set. Memberships and dispatch follow these rules:
- **A membership has worlds, as a method has.** Positive answers fold through their entry, with an edge to its method; negative ones with an edge (§4.8).
- **A membership invalidates as a method does:** the callers whose selection it changes, and the code that folded its absence (§5.5). Taken back, it invalidates as a method's deletion does: the callers whose selection at the member changes, and the code that folded its positive (§5.5, §5.6).
- **Methods invalidate as in Julia,** under ownership ([facts §2.2](facts.md#22-g2-stable-caches)).

### 5.1 The method table

A method whose signature names an open set goes into the linear list of the typemap's level at the set's position, never under a typename's index there. A query at a member reaches it, since the member's supertype chain need not name the set. At the other positions the method is indexed as any other: `ncols(t::ColTable)` is filed under `typeof(ncols)`, then listed one level down. A set-to-methods index serves the ambiguity report (§5.4) and compiling ahead (§9).

**Status:** Implemented.

### 5.2 Specificity

In `type_morespecific_`, at each argument:
- a closed type other than `Any` is more specific than an open set;
- between open sets, by subtyping: a set whose membership in another makes it a subtype is more specific; else unordered;
- an intersection is more specific than each component; one with a closed component counts as closed against an open set.

So `Method.interferences`, `detect_ambiguities` and the insertion walk order these pairs as any others. Inserting `f(::X)` reaches only the specializations of `f(::Any)` and the "no method" facts. The `obviously_disjoint` short-circuit is bypassed where either side has an open set.

- **A later membership can make two methods meet, or order two sets.** `Method.interferences` is recorded when a method is inserted; a method at a set and one at a type that later joins it were disjoint then. Method matching therefore asks a pair in which either signature names an open set with the methods' specificity, in the query's world (§4.11), and reads the record only for a pair of closed signatures.

- **A method's list of the methods that interfere with it is made at insertion.** A reader asks each listed pair in which a set occurs again in the query's world.
- **The list and the method's fast path are made by what could join** (§5.5): the insertion asks, beside the meetings of the world, each meeting a later membership could make. So no membership adds to them; a set taken back out of a set can unorder two sets, and its removal updates both (§5.5).

**Status:** Implemented.

### 5.3 Match world ranges and abstract queries

- A match through an entry carries the entry's `min_world` into its valid worlds, at fixed, vararg and union argument positions.
- **At an abstract query,** a method at a set matches at their intersection `All{X, T}` (§4.7). A closed method that covers the query is more specific (§5.2), so the method at the set is dropped from the matches, as any method a covering more specific one hides.
- At a query at a set, a method at an abstract type matches likewise.
- A concrete query that is not a member meets no method at the set.

**Status:** Implemented.

### 5.4 The ambiguity report at a membership

At `jl_declare_membership`, the report asks which methods the membership makes applicable at the member, and whether any of them is ambiguous there. A warning names each such method, the methods it is tied with and the joint method's signature. Strict mode makes it an error: the report's findings refuse the membership (§4.3).
- **The methods asked:** each method at the new set, and at each set the new set joins by entries live in the entry's world. A retired entry, or an image's entry refused at activation, is no set of the member.
- **The call types:** the method's signature with the member in place of each argument that one of those sets types and that the member is under: as the argument's type, an arm of its union, a component of `All{X, Y}` or a variable's bound. The method's other arguments stay, so the question is asked at the method's own arity.
- **The tied methods:** the matches at those call types, read from the method table, never a dispatch cache, since a cache entry made before the membership may still answer for the call types. A match is tied with the method as `Base.isambiguous` decides: neither is more specific, the two meet at call types that are not unmet (below), and no match more specific than both covers those types. The other method may be at another set of the member, at a set the member is in through its declared supertype, at a closed declared supertype, or at `Any`: `g(::X, ::Int)` against `g(::A, ::Integer)` at `S <: A`, or `h(::X, ::Integer)` against `h(::Any, ::Int)`. A method at a closed supertype alone (`f(::A)` against `f(::X)`) is no tie: it is more specific (§5.2).
- **Through the member only:** a match counts where it covers the member itself. At each replaced argument its type is closed, or the member is under it. So a set joining a set, or a pattern member, is not reported for a method at an unrelated set that it meets only at an intersection: the types there are not this membership's.
- **One warning per method asked,** with every method tied with it. The joint method's signature is the intersection of all their signatures, where sets meet as `All{X, Y}` (§4.9). A tie is named once, at the first of its methods asked.
- **The report names the ambiguities the membership creates:** a method that applied at the call types in the world before the entry is not asked. So a later membership of an ambiguous member, a redeclaration among them, is neither warned about nor refused under strict mode; and for `struct S <: X`, where `X`'s methods apply at `S` by the definition, the membership in a second trait `Y` is the one reported, in whatever order the two are declared.
- **The world:** the search asks the entry's world, which strict mode's check asks before the counter reaches it.
- **The member as an argument only:** a set inside another type's parameter (`f(::Vector{<:X})`) is not replaced. A tie that arises only at a type with the member as its parameter (`Vector{S}`) is raised at the call, as Julia raises any ambiguity; the report does not enumerate the types built from the member.
- **An intersection no type is in.** An argument `All{X, Y, …}` is *unmet* in a world where no type of that world is in every component. Nominal supertypes form a tree, so a common type is in some set component by an entry: the entries live in that world at the set components (and at the sets that join them) are read (`jl_has_unmet_argument`). A `Callable` component is met by every function (§7.4). A `Vararg` tail whose length is not a positive constant is met by its empty tail.
- **Dispatch's lookup:** where every unmet argument's pair is one a negative is folded for (§4.8), the lookup drops the match met only there, also one that would win, at any number of matches, before the matches are sorted and their ambiguity computed, and returns the pairs' absence edges (`jl_matching_methods_cells`). Inference carries them on the lookup's result and records them with the call, so a membership that meets the intersection invalidates the caller.
- **Julia's ambiguity reflection** (`Base.isambiguous`, `detect_ambiguities`) asks the same question in the query's world: an argument met only as an unmet intersection has no value there, as an argument met only as `Union{}` has none. So two methods at a set and at a type no member of it relates (`describe(::AbstractString)` and `describe(::ColTable)`) are not reported until a membership makes them meet, and then by this report.

**Status:** Implemented (gates `m2_ambiguity_arity`, `m2_ambiguity_called_before`, `m2_ambiguity_predates`, `m2_ambiguity_declared_super`, `n20_unmet_lookup`).

### 5.5 A membership invalidates as a method does

- **The walk.** A membership of `S` in `X` replays each method whose signature names `X`, or a set `X` joins: the method is treated as if it were inserted at `S` in place of the set (`jl_membership_dispatch_walk`). The methods are found through the set-to-methods index (§5.1), which lists a method under each set its signature names, a variable's bound included (`f(c::C) where C <: X{T}`).
- **What it invalidates:** the CodeInstances whose selected method changes at the new member, through the dispatch edges they hold, as an insertion does. A caller whose arm at `S` was pruned for want of a method is among them. A selection that becomes ambiguous changes too.
- **What it lowers:** the `max_world` of each leaf-cache and typemap-cache entry whose selected method changes, so the next call looks up again.
- **The replayed method is the one that now applies,** not one that matched before the membership: its own entry is live in the table and is passed over.
- **A caller holds no guard for a call:** its dispatch edge and the absences its lookup recorded (§4.8) are what a membership meets, in a session and in a package image alike. So the code of an image compiled where no method at a set existed is reached as the session's code is.
- **A method at a set defined later** invalidates as any method does: the callers at types that are members. A caller at a type that is no member stays valid, and the membership reaches it when the type joins.
- **A membership adds no method.** A call that matched the replayed method in the world before the membership has the same matches after it: a call at `Any`, or at an abstract argument that met the set. The code that inferred such a call stays valid, and so does the instance of another method compiled at such a signature. A call at the member's own type, or at a union of types that were no members, did not match it: its caller is invalidated.
- **But a membership makes a method at the member's own types apply under a signature that names the set** (`g(::M)` at a call at `X`, once `M` joins `X`). Code at such a signature holds an edge on the set's memberships (§4.8) and ends with the membership's method (§5.6). The walk lowers the dispatch cache entries there: where a method more specific than the replayed one meets the member's signature, the replayed method's instances that meet it count as replaced, as at that method's insertion after the membership; their cache entries are lowered and their own fast path cleared.
- **A membership also adds the types of a pattern whose variable is bounded by the set,** or by a set it joins (`Compiled{Z} where Z<:X`: `Compiled{S}`). The walk replays such a pattern as a member, at the pattern itself. It finds every such pattern, however many: a pattern's set joins the walk's sets, and the search repeats until it adds none. `JULIA_MEMBERSHIP_LOG` gives the count for each walk.
- **Past the depth the walks follow** (eight levels; a union's nesting counts none), and at a lower bound with parameters, the replay is at the method's own signature.
- **A method with a type variable's lower bound that the member meets** (`h(::Ph{T}) where T>:S`) is replayed at its own signature: a lower bound is the one place where the member, not the set, carries the membership, and the method is selected at a call that names the set (`Ph{X}`). A match's worlds are cut by the lower bounds' entries. An entry at every instance of a set (`Callable`) meets a method at any instance.
- **A method whose type variable another argument binds** (`_setindex!(::Array{T}, ::T, ::Int) where T`, `convert(::Type{T}, x::T) where T`: the variable types an argument and stands inside another argument's parameters) names no set. Yet bound to a set by the other argument, the variable takes the set's members at the argument it types. The index lists such methods under a key of their own (128 of Base's 25,056 methods). The walk replays each at every set inside the variable's bounds, at the signature with the variable as the set where the other argument binds it and as the member at the argument it types: `Tuple{typeof(_setindex!), Array{X}, S, Int}`. Where the variable types several arguments, a call has the member in any of them: the replay's signature has the union of the member and the set there. So a store of the member into a `Vector{X}`, or a conversion to `X`, compiled before the membership ends with it.
- **A method that names the set only as an invariant parameter** (`total(v::Vector{Shape})`) is not replayed: whoever joins `Shape`, only `Vector{Shape}` is under it. Where the set bounds a variable (`Vector{<:Shape}`), stands in a tuple or under a union, the method is replayed.
- **The replay's signature is the method's with the member in the set's place,** wherever one signature says what the membership adds:
  - at an argument, under a union, in a tuple's component, in an intersection `All{…}`;
  - in the bound that a type declares for its own parameter (`struct Cell{C<:Shape}`, and a method at `Cell` or `Type{<:Cell}`). No `Cell` at the member could be made before the membership, so no code and no cache entry is at one.
  - So the instances and callers at the other members are kept.
- **Where one signature with the member does not say what the membership adds, the replay's signature is the method's own:**
  - in a bound that the signature sets inside a parameter (`Box{<:X}`, and the kept forms `Union{Dynamic{<:X}, Compiled{<:X}}`, §6.3): `Box{Union{S, T}}` could be made before the membership and is under it only now;
  - in several places below a position's top (`g(a::Box{<:X}, b::Box{<:X})`): a new call has the member in any one of them.
  - Every type the membership adds is under the method's own signature. The replay passes over the method's own entry, and a call that matched the method before keeps its code (above), so the method's own instances and their callers stay.
- **So a new type that joins invalidates nothing:** no call was compiled at it, and the calls at wider signatures matched the trait's methods before.
- **Dispatch's own state does not depend on the memberships in force.** Each of these is asked in the could-join mode, where every type that is no `never_member` meets every set, at every position, and no intersection is unmet (`jl_could_join`):
  - a method's fast path (`METHOD_SIG_LATEST_ONLY`) and its list of interferences, made at its insertion (§5.2);
  - the guards of a dispatch cache entry at a widened signature;
  - an instance's fast path, set where an image's validation finds its edge, where the function has a method at a set (one match alone sets it).
  - So no later membership changes them, and a walk keeps none of them: it ends code and lowers cache entries. An insertion into a function with a method at a set also lowers each cache entry at a set that the new method could meet and no guard covers.
- **At an image's activation, its memberships are in force before its methods are inserted** (§9): first the memberships' own methods (§5.6), then the entries, then the image's other methods, all in the activation's world. Each insertion meets the image's memberships as a later method does in a session.
- **Only a pair of an older member and an older set can change code compiled before the image.** At an image's activation:
  - a membership whose member is new with the image is not walked: a type or a set the image defines, or a pattern bounded by a set of the image whose bottom instance holds no value (below);
  - a set new with the image is left out of each walk: no code made before the image names it, and the image's methods at it are inserted with its memberships in force;
  - a pattern a walk derives (one bounded by a set of the walk's closure) is walked, though it is bounded by a set of the image and its bottom instance holds no value: its instances at the member's types can be older than the image and hold values (`H{M}`, `Compiled{M}`), and the image's membership of an older type puts them under the older sets its set joins. A pattern left out at the top level is left out because these walks cover it.
- **A pair that holds already is no pair,** at an activation and in a session:
  - A membership that the world before already satisfies (its member, for every value of its variables there, under its set) changes no answer: subtyping is the least relation closed under the memberships, and the old one is closed under this one too. It is not walked, nor are the patterns derived from it.
  - Otherwise, for a member whose types are fixed (no set occurs in it, a variable's bounds included, or it is a set), a set of the closure it was already under gains none of its types. That set is left out of the walk, with its variable replays, and the patterns bounded by a set are searched from the other sets.
  - A derived pattern's walk is never narrowed so: the values of its variables are what the membership changes.
- **In the walks of one activation,** a replay of a method at a signature already replayed in the activation, and a walk of a member at a set instance already walked, are left out. All the activation's walks run in one world, under the world counter's lock, and a replay's effects are idempotent: the code it ends and the cache entries it lowers.
- **A pattern whose variable is bounded by a set the image defines** (its kept forms) also covers its bottom instance: the pattern with `Union{}` for that variable, since `Union{} <: S` for every set. That type can be older than the image, and so can the pattern at it (`Vector{Vector{Union{}}}`); no membership into the set puts them there.
  - Such a pattern is not walked where its bottom instance holds no value: it is `Union{}`, or a struct with a field declared as `Union{}` once instantiated (`Dynamic{Union{}}`, `SubArray{T,1,Union{},I,L}`). Then no type built from it holds a value either.
  - Otherwise it is walked as any membership (`Vector{Z} where Z<:S`, a phantom parameter `Tag{Z} where Z<:S`).
- **A task in an older world keeps the old answer:** the invalidated code and the lowered entries end at the world before the membership.
- **Taken back** (§4.3), a membership runs the same walk, as a method's deletion at the member:
  - each method at the set, or at a set it joins, is replayed at the member as if deleted there: the CodeInstances whose selection at the member changes are invalidated through their dispatch edges, and the cache entries that selected such a method at the member are lowered;
  - the instances of those methods compiled at the member (a default's method compiled for `Circle`) end, with their callers;
  - the code that folded the positive ends through its edge to the membership's method, which is deleted (§5.6);
  - a call at the member that selected the member's own method keeps it: its selection does not change. So does a split compiled with the member among its branches, where its branch is the member's own method; a branch served by a method at the set ends with that method's instance at the member.
  - A pattern's members end together, each replayed as one member is.
  - **A set taken back out of a set unorders the methods at the two sides,** which subtyping between the sets ordered while the membership held (§5.2): the methods at the member set and at each set under it, against those at the sets of the closure. Each such pair of one function (their signatures meeting in the could-join mode) loses its fast paths, at the methods and their instances, is recorded in both lists of interferences, and the instances of each at the other's signature end, with their callers; the functions' cache entries are lowered. What could join bounds what a membership adds, not what a removal takes away.
- **A control for measurements:** `jl_set_membership_walk_invalidates(0)` turns the walk's invalidation off, so a measurement can tell its cost from the rest of a load. With it off the guarantees of this section do not hold; no setting a user chooses turns it off.

**Status:** Implemented (gates `m2_dispatch_worlds`, `m2_stale_caller`, `m2_parametric_replay`, `n7_guards`, `n11_late_shadow`, `n25_image_before_set_method`, `n27_invariant_parameter`, `n28_wide_caller`, `n76_bound_variable_replay`, `n106_removal_unorders`; the corpus's rows W1, W2, R8 to R11; the probes of `experiments/implementation/fta1/` and `fta1-review/`).

### 5.6 The membership's method and the edges

- **Each membership has a method** of `Core.implements`, a function of the runtime. The runtime makes the method when it accepts the membership, in the declarer's module, from the entry's world. No program calls the function or defines a method of it; a method of it is deleted only when its membership is taken back (§4.3).
  - Its signature is `(Type{X}, Type{S})` for the instance `X` and the member `S`; under the pattern's variables for a family; `Type{<:S}` for an abstract member.
  - The entry is the membership's record (§4.2). The method is what compiled code's edges rest on.
- **A call's selection records the absences of the methods its lookup dropped at a set** (§4.8).
- **An absence edge** is what code that folded a pair's negative records (§4.8): the signature `(Type{<:X}, Type{S})` with no method, `Type{<:S}` for an abstract `S`. Julia keeps it as it keeps a call that found no method. A membership's method that meets the signature invalidates the code from its world on. So a membership in a subtrait, of a family, or of a type under an abstract `S` meets it by Julia's type intersection.
- **A folded positive** records an edge to the method's instance, as a call to a method does.
- **A refused membership has no method in force:** at a declaration none is added; at an image's load the method the image brought is live in no world (§9).
- **In an image** both edges are saved and validated with the code, as its edges to methods are (§9).
- A call's selection needs no absence edge (§5.5).
- **A membership taken back deletes its method** in the world its entry ends (§4.3). The code that folded the positive holds an edge to the method's instance and ends with it, as callers of a deleted method end. Code compiled afterwards that folds the pair's negative records the absence edge again. A loaded image's code that relied on the membership fails validation on that edge (§9).

**Status:** Implemented; what the membership's method leaves: Open ([open issue 180](../open-issues.md#4-design)) (gates `n29_membership_method`, `n18_closed_after_load`, `n20_unmet_lookup`, `n12_image_instances`).

---

## 6. The kept forms and the definition-time check
<a id="6-keys-and-the-attribute"></a>
<a id="6-keys-the-kept-forms-and-the-definition-time-check"></a>

### 6.1 The key as a type

`Core.TraitKey{X, R, F}`, code compiled per key, is an optional extension: [extensions §1.2](extensions.md#12-the-key-as-a-type). No interface of this reference depends on it.

**Status:** Optional.

### 6.2 How an argument is compiled
<a id="62-compilation-signatures"></a>

- **An argument is compiled as Julia compiles it:** for the value's type, or at the declared type where the method says `@nospecialize`. Nothing beside the values decides which instance runs. `jl_apply_generic`, its caches and the interpreter are Julia's.
- **A box's type is one per set instance,** `Core.Dynamic{X{p…}}`: code for it is compiled once for every member, and its operations dispatch on the held object (§7.1, §7.2).
- **A wrapper's type is one per object type,** `Core.Compiled{T}`: code for it is compiled for `T`, and its operations call the object's own methods, statically.
- **An argument at a set declared `@nospecialize`,** the set one that does not erase by default, is compiled once at the declared set instance, the object passed as itself. Its operations split (§7.2); passing it on is a run-time site. At a set that erases by default the forwarder boxes a plain member whatever the method declares (§6.3).
  - A set written with its parameters as the method's variables (`c::Column{T}`) is compiled at its instance with the variables' values, so a forwarder's box has its parameters.
  - `@nospecialize` is Julia's: a caller that knows the argument's type still infers the method there, and may inline it. `Base.@nospecializeinfer` on the method keeps a session's inference at the declared set, as for any argument; a build keeps that instance where it leaves no call to dispatch, and infers the method at the call's types where it would (§7.6).
- **A `where` variable bounded by a set** is the type of the value given: a member's, a box's or a wrapper's.
- Per key: an optional extension ([extensions §1.2](extensions.md#12-the-key-as-a-type)).

**Status:** Implemented (gate `n33_compiled_as_julia`).

### 6.3 The forwarders
<a id="63-the-attribute-at-a-call"></a>

**A method at a set that erases by default is entered as two methods, made where it is defined** ([traits §7.8](traits.md#78-erasing-by-default-the-forwarder)).
- **Which sets erase:** a set whose contract carries the erasing bit (§4.1), which `@default_dynamic` writes; `Core.Callable`, whose bit Core's build sets; an intersection with such a component.
- **Where:** in the method's definition, from its evaluated signature (`jl_method_def`), as lowering makes a positional default's second method from the syntax. Where the signature names a set, the runtime asks the library's expansion hook (§10.1), which reads the contracts and answers the methods the definition makes; each is then defined as written, the definition hooks run for each. At each positional argument the hook asks whether the declared type is such a set with its parameters given, an intersection with such a component, or a `where` variable bounded by one. A set whose parameters the signature leaves open (a bare parametric set, a parameter `<: B`) erases too: the forwarder takes the open variables as static parameters of its own, the same signature (`c::Column{T} where T`), so that dispatch binds them from the member's membership; the method as written keeps the type as written at the kept forms. Not where an open parameter is an input of the set (`Callable`'s, an `@input`): the member does not fix it. Nor does a `where` variable that another argument names (a struct's own constructor, `T{F}(f::F)`: the call fixes it to the member's type), nor a `Callable{A, S}` whose variables only that argument would bind (a function's type fixes none).
- **The method as written** is entered with each such argument at `Union{Core.Dynamic{<:X}, Core.Compiled{<:X}}`, and a `where` variable's bound replaced the same way.
- **Its forwarder,** one per positional arity that holds such an argument, is a method at the declared types. Its body boxes each plain one at its set, passes a kept form as it is, and calls the function, the keywords passed on whole. With one such argument the box is made by `new` in the forwarder's body, not by a call: compiled once, the argument is typed by the set, and in code compiled by facts a call whose argument is typed by the set is a run-time site. With several, each is boxed by its own call of the library's `_forward_box(D, x, f, args)`: its method at the kept forms passes one as it is, its method at any other value tests a function's signature (§7.4) and makes the box by `new`. The forwarder is compiled per member type there, so the call is at the member's type, and code compiled by facts knows the box; a closed build that knows an argument only by its trait branches at that call over that argument's own members (§7.6).
  - With one such argument whose set's parameters the other arguments fix, the argument is `@nospecialize`: the forwarder is compiled once. Where only the member's own type fixes a parameter (`ip::IndexProvider{I}`, a parameter left open), or where several arguments erase, it is compiled per member type, so that the box's parameters are known and the call is at concrete types.
  - It is entered after the method as written, and records that method, so that reflection shows one definition, and redefining or deleting the method takes its forwarders with it.
  - It is less specific than the method as written at each such argument, so a kept form never reaches it. Dispatch is Julia's.
- **At a `Callable{A, S}` argument** the hook answers, beside the forwarder, an entry at the wrapper's form (`Compiled{Z} where Z <: Callable{A, S}`): it tests the wrapper's object (§7.4) and invokes the method as written.
- **An argument declared at a set is compiled by this section's rule.** Julia's rule that compiles a function argument the method does not call at `Function` does not apply to it: `Function` is merely one member of a `Callable{A, S}`.
- **Not forwarded:** a method `@trait` makes (a default, a kept form's forwarding method), which carries `Expr(:meta, :no_forwarder)` ([lowering §2](lowering.md#2-trait)).
- Images keep both methods, as they keep a positional default's.

**What the rule lets the compiler do less.** Consequences, not promises of inlining:
- **The method as written is compiled once per set instance** for every box, and per object type for a wrapper. A new member compiles none of it.
- **The forwarder's box tests no membership when it runs.** In the forwarder's code at its declared type, the box's field test is decided by the argument's declared type. Where the forwarder's code is compiled for a member's type, inlined into a caller that knows it, the test is decided by the membership with an edge (§4.8). Where the box does not escape, it needs no heap of its own.
- **The definition-time check reads the instance of the method as written at the box** (§6.7): the instance every box runs, inferred once.

**Status:** Implemented, but for C-111 and C-146.

### 6.4 Calls from code compiled per key

An optional extension, with keys: [extensions §1.3](extensions.md#13-calls-from-code-compiled-per-key).

### 6.5 The calling convention

An optional extension, with keys: [extensions §1.4](extensions.md#14-the-calling-convention).

### 6.6 The boxed adapter

An optional extension, with keys: [extensions §1.5](extensions.md#15-the-boxed-adapter).

### 6.7 The definition-time check

- **The check reads one instance: the method's at the box** ([traits §7.3](traits.md#73-bounded-methods)). Its signature has `Core.Dynamic{X}` at each argument at a set `X` (a set, an intersection, a kept form, a `where` variable bounded by one), a vararg at a set as `Core.Dynamic{X}, Vararg{Core.Dynamic{X}}`, and a stand-in where a variable is left free. It is inferred and optimized by the native interpreter, under the method's policy, and cached with its edges: it is the instance a box's call runs, and an image keeps it as code.
- **What it reads:** each call in that optimized code that takes a value at the box (the box, or a value whose type is a set instance) and finds no method, directly or below a call that only throws (each callee read at its call's argument types), or only throws. Each is reported at the outermost frame of the debug information that lies in the method: the line that passes the value.
- **No interpreter of its own, no record kept apart, no list of exempt forms.** The instance's record is the check's record: its edges are what a later definition ends, as for any code.
- **Under the `bounded` option** of the method's module or the method itself, a fault raises `TraitUseError` at the method's definition, from the definition hook (§10.1). A method marked `@unbounded` (`Expr(:meta, :bounded, false)`) is exempt.
- A method whose body names a global not yet defined, or whose only faults are calls of its module's own functions with no method yet, is read again at a definition of that name, and at last at its module's end (§10.1).
- **It is Julia's own inference,** run where the method is defined in the latest world; the compiler code it runs is the system image's, which no package's method ends.
- **What the rule lets the compiler do less:** the check is the compile the box's first call needs, done once. An edit infers the edited method's instance at the box, and nothing else again ([traits §11.2](traits.md#112-definition-checking)).
- **A member's check, the same way** ([traits §5.10](traits.md#510-checks)): for each checked call, the serving method's instance of its own policy, inferred by the native interpreter and kept with its edges, and a check instance: a CodeInstance under the owner `:member_check` on the serving method's instance, its one edge the serving instance at the call's signature (`1, sig, serving`), its result the serving instance's. Where no single method serves the call, the check instance hangs on an anchor's instance with the method table's edge at the signature, its result `Union{}`. Nothing runs a check instance: dispatch and inference ask Julia's own owner. Julia ends it as any caller, and the runtime keeps those that end (§10.2). A definition that would end one is found by the walk over backedges strict mode runs ([facts §11.2](facts.md#112-strict-mode)), and judged by inferring that call again with it before it is visible (§10.1).

**Status:** Implemented, but for C-115 and [traits T-129](traits.md#19-deviations).

### 6.8 A declared result on `Method`

- Lowering records `f(…)::RT` as the method's declared result, where `RT` is a type when the method is defined: built from constant globals, a module's constant bindings (`M.T`), literals and the method's static parameters (`Vector{T}`, `Union{Int, Nothing}`, `Vector{<:Real}`, `DataFrames.DataFrame`). An `RT` computed from the arguments (`::typeof(x)`) or read from a global that is not constant records none. The record does not claim to cover every member. Inference may read it as an upper bound, since the body asserts it.
- **An operation's declared result is no method's:** it is its entry's in the set's contract (§4.1), which covers every member, since each member's serving method is checked to infer within it ([traits §5.10](traits.md#510-checks)). §7 reads the entry. A default's method at the set carries its own declared result as any method's `f(…)::RT` does.

- **A function's declared signatures** are entries on the TypeName of the function's type (`declared`), each `svec(sig, rt, kw, module, file, line)`: `sig` a tuple type of the function's type and its arguments in the declaration's variables, `rt` the result in the same variables, `kw` a `NamedTuple` type or `nothing`.
  - **A type's constructor** has declared signatures too (`IteratorSize(::Type)`): its entries are on the type's own TypeName, with `sig`'s callee `Type{X}`, beside the entries of the instances' calls when the type is callable. Each reader takes the entries whose callee is the one called. Inference reads them at a call of the constructor as at a function's (§7.1).
  - `jl_declare_signature(f, entry)` adds an entry, or replaces the one with the same signature and keywords; entries are replaced copy-on-write and read with no lock and no edge (`jl_declared_signatures(f)`).
  - Images keep them with the TypeName. While an image is written, a declaration on a function another image holds is refused.
  - The runtime checks only an entry's shape; the library checks who declares, the nesting of entries, and each method against them (§10.1). The entries do not cover every method: a plain module's method may break one, so a call that reads them checks the result (§7.1).

- **Base's declarations** are written in `base/declared.jl`, late in Base's build, through `jl_declare_signature` ([traits §10.4](traits.md#104-bases-declared-signatures)); the sets they name are opened there and their memberships declared by the runtime.

**Status:** Implemented (gates `n16_declared_result`, `n81_declared_signature`).

### 6.9 The kept forms in `Core`
<a id="69-casts-and-keep"></a>

```julia
struct Dynamic{X};  object::X; end      # the box
struct Compiled{T}; object::T; end      # the wrapper
```

- **Both are ordinary structs of `Core`,** with no rule of subtyping. Their memberships are the library's: each `@trait X` declares the families `Dynamic{Z} where {Z <: X}` and `Compiled{Z} where {Z <: X}` members of `X`, forwarding by `object` ([lowering §2](lowering.md#2-trait), [§7](lowering.md#7-dynamicx-and-compiledt)). `Core` defines them so that a forwarder made where a method is defined (§6.3) names them.
- **`Core.Dynamic{X}(x)`** holds a member of `X`, `X` a set instance with its parameters or an intersection of such. A bare parametric set raises `ArgumentError`; a value that is not a member raises `TypeError`, by the field test of `new` (§4.8). The box is made by `new` with no conversion: the test is the membership test alone.
  - A box of `X` is itself. A box of a subset of `X` gives its object boxed at `X`. A wrapper gives its object boxed.
  - A box of another set is no member of `X`, whatever it holds: `TypeError`. Its object is boxed with `Dynamic{X}(unwrap(d))`.
- **`Core.Compiled{T}(x)`** holds `x` at its own type. A box gives its object wrapped; a wrapper is itself. The library's `compiled_for(x)` makes one ([traits §7.6](traits.md#76-compiled_forx)).
- **`Base.convert(::Type{Dynamic{X}}, x)`** is the library's method at a type of `Core` it declares the memberships of: it boxes. It is no method at a set: a late load of it ends nothing.
- Lowering knows neither name: a kept form is made by an ordinary call.

**Status:** Implemented (gates `n33_compiled_as_julia`, `m1_no_wrappers`).

---

## 7. Operations on a value typed by its trait

### 7.1 The rule

- **A call of an operation of `X`** whose receiver's inferred type is a set instance `X{p…}` (not a concrete member) is inferred as the operation's declared result at those parameter values. The declared result comes from the operation's entry in the contract (§4.1): of `X`, of a set `X` joins (a supertrait, from the set's own entries, `jl_supertrait_instances`), or of each component of an intersection. Where several entries apply to the call's types, the result is their intersection. No method at the set is read.
- **The same split for a closed abstract type with a contract** ([traits §3.4](traits.md#34-open-and-closed)): a call of one of its operations whose receiver's inferred type is the type is compiled as the split, its result `Any`. The declaring module writes the contract once on the type's `TypeName`, `jl_declare_contract(T, ops, cands)`: its operations, the module's methods at `::T`, each an entry with the result `Any` (§4.1), and its candidates (§7.2), as `svec(ops, cands)`. Images keep it with the `TypeName`. A contract is declared in the image that defines the type; one written on a type another image holds is refused, since the writer's image would not keep it (Base's build declares Core's `IO`'s). Inference reads it (`jl_contract_operations(T)`) where it reads a set's methods with declared results.
- The call is compiled as a split (§7.2), with the result asserted to the declared type, never converted ([traits §7.9](traits.md#79-operations-on-a-value-the-code-knows-only-by-its-trait)). Where no split applies, the dynamic call's result is asserted.
- **A const result outside the call's type is not taken.** A declared result makes inference non-monotone: at the set the call's result is the declared result, and constant propagation that sees the member's type reaches the member's own method (through a box made where its operation is called, or a value read from a place typed by the set). Where the constant-propagated result's type is not within the call's, its code is not taken, for its effects or its exception type either: the call's code is the code inferred at the call's types, which asserts the declared result. So the member's result is asserted, never joined into the call's type, and compiled code never returns a type its call's type excludes. The same at `invoke` and at an opaque closure's call.
- **A declared result holds for the call at the set, not for a member's own instance.** A member's check reaches its own instance only at the further argument types it infers, and only in the worlds it was checked for: a member of a pattern is checked at its first use, and a method below a serving method's body is not judged by the check ([traits T-129](traits.md#19-deviations)). So a call that passes such a value on to code compiled for the member is checked as in §7.4, for every operation's result and every declared field read at a set. A result `Any` is not marked.
- A declared field read at such a value works the same way, and so does `getproperty` at a constant name `N` where the set is a subtype of a `HasProperty{N, R}`: its result is `R`.
- Under the facts mode, each branch of the split is a fact; the fallback is a run-time site.

- **An opaque stand-in is a value known by its set** ([traits §14.1](traits.md#141-the-opaque-stand-in)): the library marks its type (`jl_set_standin`, a bit of its TypeName), and a call whose argument type holds a stand-in at any depth reads the declarations as at a set's value.
- **A stand-in declared under a set is read as a member of it:** an operation's call at the stand-in, or at its type (`zero(T)`), takes the entries of the set on its supertype chain and of its supertraits, with no membership declared and no member hook asked (§10.4).
- **The `Self` marks** (§4.1) are read wherever a marked argument is a stand-in or a value known only by its set. An entry that marks two or more arguments applies only where they hold one type, a stand-in or a concrete member: two values known only by the set may be two members (`x::IntegerLike + y::IntegerLike`), and so may a stand-in and another value of the set ([traits §10.6](traits.md#106-the-surfaces-traits)). A `Self` result at a stand-in is the stand-in; at a set's value, the set. An operation at the type applies at a stand-in's type or a member's, not at a set's.
- **A variable bounded by a set with a same-type operation is never bound at a kept form:** under the closed rules (a program's check and its build, §2.7, §7.6) a method match that binds such a variable at `Dynamic{…}` or `Compiled{…}` is no match, so the caller's check meets a "no method" at its own call, which names why; no declaration settles such a call. Plain code binds it, as Julia does.
- **A call of a declared function** (§6.8) is inferred as the declared result where the frame's method is in a fully typed mode (§2.7), in a session, and an argument's type leaves the call unsettled (a value known by its set, not a concrete member).
  - The result is that of the entries the call's types fall under; where several apply, their intersection. A call with keywords falls under an entry where its positional types do and each keyword is declared, its type within the declared one.
  - The call is the dynamic call, then `Core._declared_result(r, RT, f, args…)`; its `TypeError` (`func` is `:declared`) names the call, the method that ran and the declaration. A declared `Nothing` is not used: the call is made, and its value is `nothing`.
  - The result is trusted as an operation's (§7.4).
  - None of these reads a declaration: plain code, code compiled by facts outside the modes, a call at concrete types, a closed build (which branches over the members and asserts nothing, §7.6). The frame's mode is asked only where the function's TypeName holds a declaration: plain code pays one `isdefined` per call.
  - What the rule lets the compiler do less: such a call needs no inference of the callee's methods at the set.

- **A declared function's call in a package's check** is flagged as resolved (§2.7), its result asserted.

**Status:** Implemented (a const result outside the call's type not taken: gate `n132_const_result_asserted`); a declared function's call: Implemented, but for C-172.

### 7.2 The split

```julia
Compiler.split_call(K, ::Type{RT}, f, x, args...)            # f(x, args...)::RT
Compiler.dynamic_candidates(K)::Vector{Any}                   # the first MAX_FACT_SPLITS, in order
```

- **The candidates of a set** are its concrete members, from an index per set that the runtime keeps: by their declarers' packages, by name, and within a package in the order of declaration, so no load order changes them. A membership's method records its declaration's file and line (the top-level statement that declared it), shown by `methods(Core.implements)`. A concrete type joins the index at its membership, a member of a pattern at its first use (§10.4). The index is read without an edge.
- **The candidates of a closed abstract type with a contract** are the concrete subtypes its declaring module registers (`jl_register_candidate(T, C)`), in that order.
- **At an intersection** `All{X, Y}`, the candidates are those of `X`'s index that are members of every component.
- **Inference:** where `x`'s type is not concrete and the set has candidates, `f` is inferred at `x`'s type intersected with the union of the first four candidates; each split is a fact with its edge.
- **In each branch the value's type is the candidate:** the argument is `Compiled` there, so a branch that a method at the set serves runs that method's instance for the candidate, and the branch's case is the candidate, never the set.
- **The split:** the inliner splits the call over them. The last branch, the fallback, calls through the table of the call's targets (§7.3), or is the dynamic call where no table applies. The split is never fully covered.
- **A branch is inlined only where its body is a leaf:** with what it inlines itself, it calls only builtins and intrinsics (`flush(::IOBuffer)` returns `nothing`). Every other branch calls its candidate's target through a `:caller_world` pointer (§8.1), made when the caller is compiled, as the table's miss makes one (§7.3). Such a branch records no edge, since the call dispatches in the caller's world. An inlined leaf records its edge, and brings no edge of a callee. So an invalidation below a candidate's operation stops at the candidate: an instance compiled once, which every caller of the operation shares, does not carry it to them.
- **The result:** an inlined branch whose result is not known to be an `RT` is asserted to `RT`; its candidate is a checked member ([traits §5.10](traits.md#510-checks)) or one of Base's (§7.5). A branch through a pointer and the fallback assert `RT` too: the target compiled for its type asserts its result (`Base._SplitTarget`), the dynamic call is asserted where it returns. Nothing is converted. The join is `RT`.
- **Which candidates a caller splits over is fixed when it is compiled.** A member registered later reaches the fallback, and invalidates nothing.
- **No method at the set is needed.** A branch is the call at its candidate's type, which dispatches to the member's own method, or to a default's method at the set. The fallback's target is the call at the value's type (§7.3). The split reads the set for its candidates and the contract's declared result only (§7.1).
- Registration is lock-free for readers: the table is replaced on each registration.

**Status:** Implemented (gates `n19_io_trait`, `n68_candidate_order`, `n117_inlined_branch_checked`).

### 7.3 The table of a call's targets

```c
void *jl_split_table_ptr(jl_value_t *tbl, jl_value_t *T);
```

- A value of a type outside a split's candidates is called through a table of the call's targets, keyed by its type:

  ```julia
  T  = Core.typeof(x)
  fp = foreigncall(:jl_split_table_ptr, Ptr{Cvoid}, (Any, Any), table, T)
  r  = foreigncall(fp, R, (Any, Any, A...), f, x, args...)
  ```

- **The table** belongs to the call's signature: the function's type, the other arguments' types, the result type, and the caller's policy. Sites with that signature share it.
- **A miss** makes the pointer and adds it. The pointer is a `:caller_world` `cfunction` (§8.1) of a target whose method asserts each argument and the result (§7.2). The target is the call at the value's concrete type, `f(x::T, args…)`: it reaches the member's own method, or a default's method at the set, and needs no method at the set for an operation without a default. It dispatches in its caller's world at each call, so the miss runs in the latest world, and Base defines the target before any code that can split: a caller may run in any world of Base's build (a generated function's generator runs in the world it was defined in). A type with no method for the call gets a pointer that raises the `MethodError` the call would.
- **Arguments and result** pass by value where the type is an isbits type of nonzero size, else boxed.
- **The fallback stays a run-time site:** it dispatches in the caller's world and records no edge. The table needs no invalidation.
- **Sessions:** pointers are valid in their session; a table saved in an image counts as empty in another.
- **Threads:** a table's state is replaced on each addition, never mutated; readers take no lock.
- **Applies to** a split whose function's type is concrete and not a kind, with at most six arguments after the value. Elsewhere the fallback is the dynamic call. In a trimmed program the fallback is the dynamic call. In a session without the compiler the table's miss makes no pointer, and the fallback takes the dynamic call.
- **Ahead of time:** for each member declared in a package, its targets and their thunks are compiled into that package's image, at each call signature whose other arguments are concrete. A target whose call has abstract further arguments is made at its first call.

**Status:** Implemented (the targets ahead: the library's compiling ahead, [lowering §12](lowering.md#12-compiling-ahead); E-557).

### 7.4 `Callable`'s call

**Memberships.**
- `Core.Callable{A, S}` is a set with two input parameters. Its members are declared, as any set's: Core's build declares `Function` a member of every instance, one entry whose pattern leaves both inputs free; a callable type that is no `Function` joins the same way, by `@implement Callable T` ([traits §9](traits.md#9-functions-callable)). The kept forms are members by the library's entries, as for any set ([lowering §9](lowering.md#9-callable)).
- **Subtyping reads no method:** `F <: Callable{A, S}` is answered from entries alone, for every `A` and `S`. Positives fold through the entry and negatives fold with their edge, as at any set (§4.8). A method definition begins or ends no membership.
- **Neither input selects a method:** two methods at `Callable` instances that differ only in `A` or `S` meet at every function: a tie, which Julia reports as any (`detect_ambiguities`, a call's `MethodError`).
- `Callable` alone is every member: every function, and every type declared callable.

**The check at the box.**
- **`Core.Dynamic{Callable{A, S}}(f)`** tests that `f` has a method at `A` (`hasmethod`, in the world it runs in) and raises the `MethodError` a call at `A` would where it has none. Where the compiler knows `f`'s type, the test is a fact (`hasmethod` at a declared signature, [facts §3](facts.md#3-fact-signatures)) and folds, with its edge to `f`'s dispatch at `A`.
- **A wrapper at a `Callable{A, S}` argument** is tested the same way where it enters the method as written, and its result inferred at `A` must meet `S` (else the `TypeError` a call's result would raise): the method definition puts the test there (§6.3). The method is compiled for the wrapper's type, so the test folds with its edge.
- **A call of a box** asserts each argument to `A` (`MethodError`) and the result to `S` (`TypeError`), in the box's call method, however the box is called. It dispatches on the held function when it runs, as Julia's dynamic call does, with Julia's caches (§8).
- **A call of a function the code knows only as `Callable{A, S}`,** no kept form (an element of a container typed by the signature), is checked as a box's call is: each argument is asserted to `A` (`MethodError`), the result to `S` (`TypeError`), and a call that inference proves outside `A` never returns. The code is compiled once for every member, so only the contract reaches the function.
- **A call that passes such a function on** is inferred from the callee's instance at the signature, where the function's call is checked against `S`. The code that runs may be another instance, compiled for the function's own type, where the call is the function's own.
  - A result that rests on such a declared result carries a mark. The mark goes to each caller through a call whose argument types are not concrete; at concrete types the instance inferred is the one that runs.
  - At a marked call the result is its type alone: never a constant, a field's type or a condition read from the instance at the signature. So at a call, at `Core.invoke` (which specializes at the values' types) and at a splat.
  - Where the code that runs may be another instance, the result is checked against that type: a call left to dispatch, the rest of a split, a split's case at an instance of wider types, a builtin's call that stays one (a splat, `Core.invoke`), an invoke of an instance of wider types (a method that does not specialize).
  - An inlined body, and an invoke of the instance at the call's types, run the code inferred and are not checked.
  - The check of a `Callable`'s result raises the box's `TypeError`, at a direct call as after a call that passes the function on.
  - So compiled code never takes a value that its call's type excludes. Plain code declares no such result and is not marked.
- **The same holds for every declared result read at a set** (§7.1): an operation's result, a declared field's type. Its check is `typeassert`'s.
- **A closed build marks nothing.** No call is left to dispatch (§7.6), so every call runs the instance inferred. The branches of a `Callable`'s split check with the box's `TypeError`.
- **A call of a wrapper** is the function's own, compiled for its type.

**What the rule lets the compiler do less:** subtyping at `Callable` reads entries, as at any set, with no walk over a function's methods and no fixed point; a method definition invalidates through a membership only as any method does.

This is `Callable`'s own handling, as Rust's `Fn` traits are the compiler's own.

**Status:** Implemented, but for C-146.

### 7.5 `IO`

- **`Core.IO` is a closed abstract type with a contract** (§7.1). Its members are its subtypes, as in Julia. It has no entry, and code typed `io::IO` is compiled per stream type, as in Julia.
- **Base declares the contract** in `base/iotrait.jl`, kept in the system image (§9): `jl_declare_contract(IO, ops, cands)`, the operations Base's methods at `::IO`, each result `Any` ([traits §9b](traits.md#9b-streams-io)), and the candidates `IOBuffer`, `IOStream`, `TTY`, `PipeEndpoint`, in that order (§7.2), fixed with the contract: no module adds one later. A stream past them (an `IOContext`, the REPL's `LimitIO`) takes the table (§7.3).
- **At a receiver typed `IO`,** an operation's call splits as at a set (§7.2), the firewall included. The places that ask for a set ask for a set or a type with a contract: the declared result's lookup and the split's type in inference, and `jl_candidates_of` in the runtime; `jl_register_candidate` refuses a type with a contract.
- **Each operation has a declared signature** (Base's, [traits §10.4](traits.md#104-bases-declared-signatures)): every method is checked against it where it is defined. At a receiver typed `IO` the declaration bounds the call's result where declarations are read, in a frame in fully typed mode and in the package check (§2.7), and in a closed build, which forgets the split's branches' results at it and refuses a member whose method's result is disjoint from it (§7.6); a fully typed caller asserts it (§7.1). Plain code reads none: the contract's result is `Any` there, and the split neither converts nor asserts. The results are those Base's streams return: `write(io::IO, ::UInt8)::Int`, `read(io::IO, ::Type{UInt8})::UInt8`, `unsafe_write(io::IO, p::Ptr{UInt8}, n::UInt)::Union{Int, UInt}` (Core's streams and `Filesystem.File` count in a `UInt`), `unsafe_read(io::IO, p::Ptr{UInt8}, n::UInt)::Nothing`. So `print(stdout, x)` of a struct, which sums `write`'s results, is typed. What relates the operations waits for `IO` as a trait.
- **The eraser `IOContext{IO}`** holds its stream in a field typed `IO`, so its forwarders' calls of the operations split. Base defines `IOContext{IO}(io)` and `IOContext{IO}(io, key => value, …)`; for an `IOContext`, the new context merges its properties, as `IOContext(io, …)` does.
- **In a closed build `IO` is a set** whose members are its members by use (§7.6): a call at a receiver typed `IO` branches over the streams the program can hold there, with no table past them.

**Status:** Implemented (gates `n19_io_trait`, `n23_contract_image`, `n89_declared_disjoint`; `print(stdout, x)` of a struct trimmed, `experiments/implementation/ft6/prog/show_default.jl`); the targets at a stream past the candidates: Open ([open issue 170](../open-issues.md#4-design)).

---

### 7.6 A closed build

A build under `--trim` is closed: **what is final** there is every set's members, those the build has, and every function's methods ([facts §3](facts.md#3-fact-signatures), "What is final"). That, and Base's declared signatures read in plain code (below), are the two inputs in which a closed build differs from a session. Nothing joins later, so nothing can be invalidated, and every call whose targets the build can list is settled. The rules below follow from it; they are no policy of their own. A closed build does what Rust and Mojo do with a trait bound ([traits §16](traits.md#16-compiling-ahead-closed-programs)).

What follows from it, beside the members and the split below:
- **A call at an abstract type with one method resolves** to that method, as plain inference resolves it: the methods are final.
- **An operation on a set with no member is a "no method" fact.** The list of members is final and empty, so the call raises `MethodError`, as any call no method takes. So a library's code that calls a trait's operations builds in a program that has no member of the trait. The build asks it in its last rounds, when no round adds a member: a call that raises hides the code below it, which the rounds read for the types it forgets.
  No value reaches such a call, so the verifier lists it as no "no method" (§2.7). A package's check does not take the fact: its sets gain members in the programs that use it.
- **Base's declared signatures are read in plain code too.** At a value typed by a closed type with a contract, an operation's result is the declared one (§7.5), where a session's plain code reads no declaration. Rule 10 holds every method to the declarations where it is defined ([traits §6.8](traits.md#68-who-may-add-a-method)). So a build differs from a session where a method breaks its declaration:
  - **a member by use whose method's result is disjoint from an operation's declared result is refused** by the build and named, as a "no method" is: its branch could only raise. The verifier names the branch's call, its result and the declaration ("`write(::U, ::UInt8)` returns `UInt64`, outside `Int64`, the declared result of `write(::IO, ::UInt8)::Int64`"); the branch is `Core._declared_disjoint(r, T, call)`, which raises the assertion's `TypeError`. Refused where the program asks (`trim_program!`, the build's check in a session); a plain build reports it;
  - **a wider one is asserted where it returns** (a stream whose `write` the build cannot type): right at every stream that keeps the declaration. In the binary, a stream that returns outside the declaration raises `TypeError` where the session returns its value. The branch is `Core._declared_wider(r, T, call)`, which returns `r` or raises the assertion's `TypeError`;
  - **so a build names every member by use whose method's result it cannot show within an operation's declared result,** with the method and the declaration, whether it refuses it (disjoint) or asserts it (wider): the asserted ones under their own heading ("Trim verify asserted …"), each counted as a warning in the summary line ("0 errors, 2 warnings (2 asserted results)"), by every build, a program's or a plain one; with `JULIA_CLOSED_BUILD_REPORT` each with its stack. The build's check in a session lists them (`fully_typed`'s `asserted`), and its record flags each such split (§3.4). So a binary never differs from its session unannounced.
- **A call in the latest world is the call.** Nothing is defined later, so `invokelatest(f, args…)` is inferred as `f(args…)`, and a call after `:latestworld` as any call.
- **An answer about a set that rests on memberships is final** (§4.8): `hasmethod`'s "no method" at types that name a set folds, and a choice among methods at a set is evaluated at compile time. No membership joins later. So the box's signature check at a member that fails it, `hasmethod(f, A)` where `A` holds a box of a set, folds at the member's branch, which raises the `MethodError` (§7.4).

- **The closed rules apply** under `--trim` (`closed_build()`), and in the build's check run in a session (§2.7), which asks them of its interpreter (`closed_build(interp)`). Every rule below reads that one answer.
- **They apply to what the build compiles for its output,** from the start of its output's compile. Code the build runs while it loads its program (a package's precompile workload, the library's `__init__`, a constant's initializer) is compiled as in a session, with the library's hooks.
- **The build's process has the library's hooks however it loads the library,** from its source or its image (§10.1, the library's module). So it loads its program as a session does, and its member hook's queue (§10.4) checks the members the output's code rests on before that code is compiled for the output.
- **A member whose check fails refuses the build** where the output's code needs its membership: called at the member through a method at the set or its forwarder, boxed (`Dynamic{X}(x)`), stored at a place typed by the set, or passed on behind a branch. Its use is left to dispatch (§10.4), which a closed build cannot leave: the verifier refuses the call, and names the member, its set and its check's failure with it ("unresolved call: the member FW{Int64} of Grow failed its check (ImplementError: …)", with the call's statement and stack). A program built without asking is refused there too: no call is left to dispatch when the program runs. A member whose check fails where the output's code does not need it refuses nothing.
  - **Not a store that no call makes:** a member stored by `new` in a field typed by the set (an inner constructor that takes any value), into a mutable field or an element notes no member there; where the code then reads the field back and knows the member's type, the call takes the member's result ([open issue 331](../open-issues.md#5-implementation-and-measurements)).
- **A build infers its whole output by the closed rules.** It reuses no code inferred by a session's rules: neither a package image's nor the code compiled while it loaded its program. Such code ends in the build's worlds where the build looks it up, and the build infers the instance again. A session's joins, its widening of a `@nospecializeinfer` method and its calls left to dispatch would otherwise reach the output through every callee the build did not infer itself. The build's check in a session does the same with a cache of its own (§2.7).
- **A build compiles what is written,** as a session does: a plain member at a method of a set that erases by default is boxed by the forwarder (§6.3); code for a box is compiled once per set instance, for a wrapper per object type. A box is a concrete type, so code that passes it on, keeps it or returns a value made from it is typed in a build as in a session.
- **A closed abstract type with a contract is a set in a build** (`IO`, §7.5). Its members are its members by use: the types under it that reach a place typed by it, as an entry at an abstract type has them. Every rule below for a set applies at it; its candidates and the table past them are a session's.
- **The split is over every member** (§7.2), where the set's members can be listed: all of them that are of the receiver's type, not the first four. With them the box `Dynamic{X}`, which its own forwarding method opens ([lowering §2](lowering.md#2-trait)), where the build forgets a box at a place typed by the set: a kept form is a member by use, as a family's member is. The object a box holds is never a box (the box's constructors unwrap one): a split at it has no box branch.
- **The members of a set in a closed build** (`closed_candidates(X)`), from its membership entries in force:
  - an entry at a concrete type: that type. Where the entry's instance leaves an input of the set free (`@implement Callable T`), the type is a member of every instance at that input, and a member by use at each, as a family's member is;
  - an entry at a type value, `Type{S}` with `S` fully given (`@implement CellType Type{Int64}`, §4.10): that type value, one value as a concrete type's entry is one type;
  - an entry at a subset: the subset's members;
  - an entry at a family, `S{T} where T`, or at an abstract type: its **members by use**.
- **Members by use.** A family has as many members as its type has instantiations, and a program uses few of them as members. The build reads its own compiled code for the types it *forgets*: a value of a concrete type passed to a place whose type does not keep it.
  - **The places:** a field or an array's element; a global variable; an argument of an instance compiled at such a type; a result; a variable that joins branches; an assertion (`x::Shape`); what a constant built while the program loaded holds in such fields and elements; the result of an operation's call, typed by its declared result (§7.1): the members' results are forgotten there, also where a lone branch is inlined; and a constant the code holds, wherever it is an operand, through its fields and elements (a field that keeps its values' types is read through: the value in it may forget a type in its own field).
  - **A place typed by an abstract type that is no set is its site,** not its type: an instance's argument, an instance's result, a struct type's field, a memory's elements. A value passed on comes from its own sites, followed through the variables that join branches and the narrowings to such a type, which are no places of their own. So a flow from a place typed `AbstractVector` into a `Column` counts the vectors that reach that argument, not every vector the program keeps anywhere at a place of that type. A place typed by a set, a record's family or a concrete type is its type, as before. Each site's values flow to its type's place too: a value whose site the build cannot follow (the result of a builtin the code does not name) counts every value of its type.
  - **A place typed by an abstract type that is no set is a set by use where it is closed:** every value stored at its sites comes from a flow the build follows. A call at a value read from it branches over the types counted at its sites, each branch the call at the type; past them it raises `MethodError`; the result is the join of the branches'. So `showerror(io, e)` at a caught exception branches over the exceptions the program throws.
    - A site that receives a value the build does not follow (a builtin's result it does not name, a foreign call's, a value the runtime made) is not closed: a call at its values stays dynamic, and the verifier lists it.
    - The same holds for a set: a place typed by a set that receives a value the build does not follow is not closed, and a call at it is refused, not counted as having no member.
    - A site saturates past 1024 types, or where a counted type is more complex than one counted there before it: the call stays dynamic, and the verifier names the site.
  - **A global variable is a place,** its binding, typed by its declared type. Its values are those the output's code stores there, and the value the image holds where no code run at the program's start assigns it. Code run at the program's start is each module's `__init__` in the output and the code it invokes: a global it assigns is made again when the program starts, so the build's own value of it never reaches the program and is no evidence of its type. A read of the global passes its place on, as a field's read does.
  - **A member by use** of a family or an abstract type, at a set instance `X`, is a type under it that reaches a place typed by `X`: a place whose type is a set that shares a value with `X` (the instance, a subset, an intersection with one). It reaches one in two ways:
    - the build forgets it at such a place;
    - the build forgets it at a place typed by an abstract type or a family `T` that is no set, and passes a value typed `T` on to a place typed by `X`, or narrows one to `X` (`x::X`, `x isa X`, a method at `X` that takes it). The rule repeats: what is forgotten at a type that is passed on to `T` counts too.
  - **For a set with inputs, a place's members by use are what flows to it.** Two instances that differ only in an input share every member (every function is a member of every `Callable{A, S}`, §7.4), so sharing a value pools no places there: a place typed `Callable{Tuple{}, Any}` counts the functions stored at it, not every `Callable` of the program.
  - **A place typed by a type that merely is a member makes no member by itself.** Every function is a member of every `Callable{A, S}`, and so are `Function` and each callable family. A field `f::Function`, or a join `PartialFn{F, P} where F`, counts for a signature only once the code passes its value on to a place typed by that signature. So a set instance's members are the types the program hands to it, not every member the program has.
  - A value reaches code typed by `X` only through a place typed by `X`: an instance compiled at a set type, a field, an element, a result, a test.
  - It is what Rust does with `impl<T> Column for Vec<T>`: a `dyn Column` has a table for each `Vec<T>` the program coerces, not for every `Vec`. Rapid type analysis lists a class hierarchy's receivers by the types a program instantiates; this rule lists them by the types that flow to the receiver's type.
- **A build refuses only what its program asked for.** A driver asks with `Compiler.trim_program!(m)` (the library's `make_executable` and `make_library` do): its verifier then refuses the program's own "no method"s, as the session's check does. A plain build reports them as warnings, as Julia without the design does. The counted ones are one line, by package ("counted N calls … by owner: CSV 282, Base 160"), each raising the `MethodError` a session raises; `JULIA_CLOSED_BUILD_REPORT` lists them.
- **The program makes its standard streams when it starts,** as Julia does: Base's `__init__` sets `stdin`, `stdout` and `stderr` from the process's descriptors, a `TTY`, an `IOStream` or a `PipeEndpoint` by whether each is a terminal, a file or a pipe, and an `IOContext` of one where colour is asked for. Those stores are the places' values, so `println(x)` branches over the streams the program can hold. A socket at a standard stream is a stream on its descriptor: Base cannot name Sockets' `TCPSocket` in a program whose types are final and may not hold Sockets.
- **The program ends as Julia ends one:** when `main` returns or throws, the `atexit` hooks run (the driver's `_main` calls `Base._atexit`: a trimmed image keeps no binding by which the runtime's exit hook finds it), the standard streams flush, and `exit` runs the finalizers. The build's Base keeps the hooks as `Core.Callable`s, each run at its own type, so the build branches over the hooks the program registers; a hook's error prints through `showerror_nostdio`. A trimmed program has no session store and no `julia` to start, so the build's Base turns both off.
- **The build's Base** compiles the default `show` per type, each field read with its declared type, so a struct with no `show` of its own prints in a build as in a session. A caught exception and an error's message do not yet print in a build (C-177).
- **The build warns where its script assigned a global that the program assigns again when it starts** (`redirect_stdout` in the script that builds the program): the program sees what its start makes, not the script's value. The build compares each global's value right before and right after its script runs, for the modules loaded before the script.
- **The build compiles in rounds.** Each round's code is read for the types it forgets; a set that has more members than a split was inferred with has the noted instances, and those that invoke them or hold their code inlined, inferred again. At most 16 rounds: a set or site still growing after the last round is saturated, the calls at it stay dynamic, and the verifier names it.
- **A value of a type the build did not count raises** the `MethodError` at the branch: the answer is Julia's or an error (G1).
- **The build's report** (`JULIA_CLOSED_BUILD_REPORT` in the environment): the rounds, each set's members, and where each was forgotten.
- **Each branch is a direct call** of the member's method, or its body inlined. No pointer, no table (§7.3).
- **An invoke that names its method instance is compiled as any target.** An invoke names its target by its instance, not by its code, where inference has no code for it: a body inlined from an image, a call that inference limited, a call at the call's own types where inference inferred a wider instance (below), a split's branch at a member's type. The build's queue compiles the instance. The verifier takes an invoke as resolved where the build compiles the code it names, or the instance's code of the policy the call through `jl_invoke` asks (§2.4); else the program would stop with `MissingCodeError`.
  - **The queue follows such an instance as inference follows a recursion.** It keeps, for each instance it reaches, the instance whose code reached it first: a chain, as inference's stack is one. Where the call's edge, from the method of the code that names the instance to the instance's method, stands on that chain already, the instance is followed only where its signature is no more complex than the signature inference compares a recursion's call with: the caller's in a direct recursion, else that of the instance the edge reached before (`type_more_complex`, as `abstract_call_method` limits a recursion's signature).
  - **So the queue ends at every recursion over growing types:** a tuple's length, a type's nesting, a union, an integer parameter, through one method or several. Each step names an instance more complex than that, so the queue stops a step after inference limited the recursion, and the invoke past it stays unresolved: the verifier names it, as Julia names it. A program that reaches such a recursion is not compiled ahead, even where the recursion ends when it runs ([open issue 303](../open-issues.md#5-implementation-and-measurements)).
  - A split's branches are named by one caller and repeat no edge: all are compiled.
- **Past the branches the call raises** the `MethodError`, so no split is taken as a call that cannot throw. No call is left to dispatch when the program runs.
- **A call whose method's static parameter a value known only by its trait binds branches over the members** (`Core.Compiled(x)` with `x::X`, the wrapper's constructor that `compiled_for(x)` calls): the call is inferred at the union of the set's members and split as an operation's call is, each branch the call at the member's type. A session leaves such a call to dispatch when it runs.
- **A call that takes such a wrapper branches over the members too.** The wrapper of a value known only by its trait `X` is typed by its members' wrappers: a union of them, or `Compiled{<:X}` where they are more than a union keeps. A call at it is split as the constructor's is, each branch the call at `Compiled{M}`; past the branches it raises `MethodError`. So a loop that hands a member over as `compiled_for(x)` runs each member's own code in a build, as it does in a session.
  - The split has no branch for the wrapper of a box or of a wrapper: `Compiled(x)` makes neither.
- **A call where the member's type chooses the method branches over the members.** At a value known only by its trait, where a method that takes the call is at a type that is no set: a struct, a family, a kept form, or a union with such a component (`f(x::ODEFunction)` beside `f(x)`, at the object a box of `Callable{…}` holds; a method at `Compiled{<:X}`). Each branch is the call at the member's type; past the branches it raises `MethodError`. With several such arguments the call branches over each: the branches are the product of their members, taken in order while it stays within the bound of 64 branches. Where the product is past the bound and the method the members reach is a forwarder (§6.3), marked as one, every other method the call takes being at kept forms where the forwarder's type names a set, the call is the forwarder at the call's types met with its signature: each argument is tested against the forwarder's type, else `MethodError`; in the forwarder each argument's box is a branch over its own members, and the method as written is called at the boxes: the sum of their members, not the product. Where an argument's members hold a wrapper beside its box, the call at the boxes branches over each combination of their kept forms, within the bound of 64 branches. A value the build did not count raises `MethodError` at its branch. A closed build lists every method a call at a value known only by its trait takes, up to that bound. Where more methods take the call at the set than a match lists (a function outside the contract with many methods, `getindex` at a `Column`), the call branches over the members too, each branch the call at the member's type. These are the instances a session's dispatch on the object compiles ([traits §7.4](traits.md#74-the-two-kept-forms-the-box-and-the-wrapper): a function outside the contract is reached by one dispatch for a box).
- **The call of a function known only as `Callable`,** with no signature (an element of a `Vector{Callable}`), branches over `Callable`'s members by use; its result is the join of the branches'.
- **The call of a function known only as `Callable{A, S}` branches over the signature's members,** as an operation's call does: the object a box holds, called by the box's call method (§7.4). The box's test, `hasmethod(f, A)`, is in the forwarder, which a call at such a value takes per member: beside it the method as written at the kept forms takes some members, so the member's type chooses, and at each member the test is a fact and folds. Where the arguments are not known to be of `A`, the call is the checked dynamic call of §7.4.
- **A record known only by its family branches over the record types counted there.** A struct with a parameter bounded by a set records each value's form ([traits §8.2](traits.md#82-a-struct-parameter-bounded-by-a-trait)); a join of records of different forms is its family. A value typed by such a family is a place: its record types are counted as a set's members by use are, those forgotten at a place typed by the family or at a place whose values flow there. A call at it branches over them, each branch the code for that record type, as a session compiles it; past the branches it raises `MethodError`. Plain code bounds no parameter by a set.
- **Where every method that takes the call is at a set** (a subtrait, an intersection), the call branches over the methods: a type test per method, as Julia splits a call with several matched methods, each branch that method's instance at the set, once.
- **Any other call that does not know its argument's member,** one that a single method takes, runs the method's instance at the call's types: the set instance the value is known by, every static parameter bound. A session leaves such a call to dispatch unless the argument is `@nospecialize`. The instance's operations branch over the members.
- **One argument's split takes every member the program uses; the product of several arguments' is bounded.** The branches of one argument grow linearly with the members by use, and the build takes them all, up to a guard of 1024 against a pathological program (`MAX_CLOSED_MEMBERS`). The product of several arguments' members grows combinatorially: an argument past the bound of 64 (`MAX_CLOSED_SPLITS`) is left as it is, as above. Past either, the call stays dynamic, and the build's verifier refuses it.
- **Every signature is a fact in a build.** Code compiled by facts leaves a call at a signature that is no fact to dispatch (§1.2), since a later method could take it. A build's methods are final, so it infers every call, at any signature, as plain code does.
- **A join keeps its union within the bound of the splits.** Julia widens a join of more than three types, to keep a session's compiled code small. A build's world is closed and a call at a union branches over its components up to 64 (`MAX_CLOSED_SPLITS`): a join keeps its union within that bound. So a value read from a column the data types (a split's result) keeps its cell types where the program passes it on, as Rust's monomorphized code does. The build's check in a session joins so while it runs.
- **A tuple's element read at an index the code does not know** (a loop over a tuple, as `print(io, xs...)`'s) is a place: each element's type is forgotten at the result's type. So a member that reaches a place typed by a set only through such a read is counted.
- **The code an invoke names is the code the build compiles,** also where a package image keeps that code instance without its source: the build infers it again under the policy it was compiled in (§2.4). Compiled only under the policy of its method's own module, an invoke from code compiled by facts would name code the build does not have.
- **A build compiles each call at its own argument types.** Julia widens an argument that a method only passes on (a function, a type, a varargs tail) to keep a session's compiled specializations few; a build invokes the instance at the call's types, as Rust monomorphizes a generic function, so the call it passes the argument to is resolved. So at an abstract argument too (`dest::Any` at a method that specializes on it): Julia leaves such a call to dispatch to the instance at the value's own type, which a trimmed program cannot compile, and a build invokes the instance at the call's types, where its static parameters are bound. A `Base.@nospecializeinfer` method is a session's economy (one instance for many callers): a build infers it at its widened signature first, as a session does, and keeps that instance where its code leaves no call to dispatch (its effects' `nodyncall`: `UnionAll`'s constructor, a `ccall`); where the widened code would leave a call to dispatch, the build infers the method at the call's types. Constant propagation takes the instance the call chose.
- **A call read at its constant's frame is inlined.** Where the record reads a call at the frame constant propagation made, because that frame is settled and the call's instance is not (§2.7), the build inlines the call: its code is the frame's, not the instance's. A callee that cannot be inlined (declared `@noinline`, a generated function, static parameters unknown, a member of a recursion cycle) is read at its instance. Where neither the frame nor the instance is settled, the record reads both. A check and fully typed code in a session do the same.
- **A call at arguments of union types is split within the product bound.** A union is a closed set: a build splits a call over the combinations of its arguments' union members as over a set's members, up to 64, where a session splits over Julia's four.
- **The build's report** (`JULIA_CLOSED_BUILD_REPORT=1`) lists each set's members, where each was forgotten, and each flow between places, each with the instance whose code first made it (also for what inference notes at an operation's declared result): where a value typed by an abstract type that is no set passes on to a place typed by a set, every type forgotten at the abstract type's places counts as a member, and the flow names the code that does it.
- **Memberships are asked in the world the build compiles for.** The build's driver runs in the compiler's own world, where no membership of the program exists; it sets the membership query world as `jl_type_infer` does for a session.
- **Code inferred with fewer members is inferred again.** An instance whose inference met an operation's call at a set, or a call left to dispatch on a trait argument, is noted. Where a round adds a member to such a set, each noted instance ends, with its callers, and is inferred with every member. A method at a set checked at its definition ([§6.7](#67-the-definition-time-check)) was inferred with no member; the build infers it again as all code a session inferred.

**Status:** Implemented (Base's declarations in plain code: gates `n89_declared_disjoint`, `n99_closed_build_names_members`; at a branch inlined with more than one return: `n118_build_inlined_branch`; named by the record: `n116_declared_results_named`; the queue of named instances bounded as a recursion: `n119_named_recursion_ends`, `n120_named_recursion_image`, `n121_named_recursion_trim`; the members checked in the build's process, a failed one refused and named: `n123_build_checks_members`, at an explicit box `n131_box_member_build`; not at a store no call makes: [open issue 331](../open-issues.md#5-implementation-and-measurements); at a signature's `Union`, `Tuple` or type parameter: `n138_member_composite_build`; Base's own pattern members of `Equatable` refused by the library's check: [open issue 314](../open-issues.md#5-implementation-and-measurements)), but for C-86, C-87, C-156, C-176, C-177, C-180, C-182 and C-184; a call read at its constant's frame inlined: Planned.

---

## 8. World-checked caches at dynamic boundaries

**The principle.** Every cache that skips a dispatch at run time holds world ranges and is checked against the caller's world. A cache never decides which method runs; it remembers what dispatch decided, for the worlds where that holds.

### 8.1 The `cfunction` calling convention `:caller_world`

```julia
Expr(:cfunction, Ptr{Cvoid}, QuoteNode(f), rettype, :(Core.svec(argtypes...)), QuoteNode(:caller_world))
```

- A call through the pointer runs in the caller's world (the task's world age), as a direct call does.
- The pointer's thunk is a world-checked cache:
  - each target is an entry: a function pointer, its CodeInstance, and a range of worlds where both the dispatch of the signature and the CodeInstance hold;
  - a call in the current entry's range calls it directly; any other looks up its world and adds an entry.
- A thread with no world (a C callback) uses the latest world. A signature one method covers only in part dispatches dynamically, in the caller's world.
- An entry stays valid until invalidation lowers what it copies: its range ends at the copied method-cache entry's and CodeInstance's `max_world`.

**Status:** Implemented.

### 8.2 The per-call-site dispatch cache

- Julia's `call_cache` holds method-cache entries per call site. Two kinds are added:
  - **wildcard entries:** a method-cache entry with no `Vararg`, no type variables and no guard signatures, whose parameters are concrete or `Any`, matched where every non-`Any` position has the argument's exact type;
  - **exact-type entries:** for any other entry, an entry at the call's exact argument types, kept in the method cache's leaf cache, so later misses reuse it; for a varargs method only up to as many arguments as Julia's compilation signatures spell out for it.
- A dynamic call is Julia's (§6.2), so entries are keyed as Julia's are.
- Each entry's range is the copied entry's; a call outside it looks up again.

**Status:** Implemented; exact-type entries: Optional.

### 8.3 Further work

Optional, each only if a measurement asks for it:
- a runtime table of compiled entry points with their world ranges;
- a witness carried in the value;
- recompiling in the background with the observed types;
- a cache emitted by codegen with direct calls.

**Status:** Optional.

---

## 9. Images and the machine-code cache

- **Memberships in package images.** An image writes every entry in force that its modules declared in a list of its own (a membership taken back is not written), as it writes its methods for other modules' functions; an entry on one of its own types is also on that type's list. At load the list is activated before the image's code is validated: each entry in force is in its set's index and in the session's list of activated entries (`jl_activated_memberships`, never written into an image), from which the library makes the records of the membership's check again ([lowering §11](lowering.md#11-checks-errors-and-what-images-keep)), the entries get the loading session's worlds, the world of the image's methods. The dispatch caches' lowering (§5.5) and the ambiguity report (§5.4) run for each as at a declaration. Each membership's method is activated with the image's methods, which invalidates the session's code that relied on the pair's absence (§5.6); an entry refused at activation takes its method out of force, and an entry whose method the library's image hook left inactive (§10.1) is refused. Under strict mode in a session the report's findings at an activated membership are kept as messages for the library (`jl_take_activation_ambiguities`), which reports them after the load ([traits §12.3](traits.md#123-strict-mode)); the warning is not printed. While an image is built the warning stays. The image's folded memberships are validated as its edges to methods are.
- **Machine code only for code that runs:** CodeInstances of either policy; never `return_type`'s answers.
- **An image compiles the instances its code names by invoke,** as a closed build does ([§7.6](#76-a-closed-build)), within the same bound: every native output runs the build's queue. An invoke names its instance where inference has no code for it (a call it limited, a body inlined from another image); the call runs that code, so the image keeps it, where Julia leaves it to the session's compiler at the call's first run. An invoke past the bound of a recursion over growing types is left so, as in Julia.
- **Code reached only by a dynamic call is kept** where it is deep G2, by its bit (§3.2), of either policy: plain code in the class that facts code reaches is then cached as facts code is. Code outside the class could be ended by an unrelated load.
- **An image holds the code a facts run-time site reaches whatever the values.** While an image is built, a run-time site in facts code whose argument types match exactly one method, which specializes on none of the site's abstract arguments, has that method's instance compiled into the image, at its compileable signature and the facts policy. *Specializes on none* means: at each abstract argument the method is `@nospecialize`, the argument is no trait argument, and its declared type has no free variables and is no kind. Code that needs an instance per value's type at such a site (a closure capturing untyped values) is not covered; it is written as a loop.
- **An image keeps no external code specialized at a signature type without a hash** (a value-specific instance). Its insertion at load would scan its method's specializations.
- **An incremental image keeps no method instance at a stand-in** (`jl_has_standin_type`, [traits §14.1](traits.md#141-the-opaque-stand-in)): a package's check leaves nothing in its image.
- **The member checks' instances** made while the image was built are kept in a list of its own, after its memberships, whatever image the serving method's code lives in; they are validated with its code, and at the load each valid one joins its serving instance's cache under its owner, where the library finds it ([traits §5.10](traits.md#510-checks); §6.7; gate `n72_check_instances`).
- **The system image keeps the indices of sets** as it keeps its method tables: its methods at sets and each function's, the sets' candidates, entries and absence signatures, the contracts of closed types (§7.1) and their candidates, and the split tables' miss (§7.3). So `IO`'s contract holds from the start, and a membership invalidates the image's code that folded its absence.
- **Compiling ahead:** for each membership a package declares, the set-to-methods index (§5.1) gives the methods at the set and its supersets to compile at the member's type ([traits §16](traits.md#16-compiling-ahead-closed-programs)).
- **A machine-code cache across sessions is the goal of the record.** The record of §3.1 is kept complete, naming its targets by identities stable across sessions:
  - a method by module path, name, signature and a digest of its lowered code;
  - a type by path and layout;
  - a membership by member, set and declarer.

  So a cache of machine code later adds a loader, not a mechanism.
- **The store across sessions** ([facts §12](facts.md#12-package-images); F-27):
  - *Recording.* The runtime appends each CodeInstance it compiles at run time (a root) to an array Base owns (`jl_set_session_roots`), where it traces a compile. At exit a root is recorded where it is valid, deep G2, in no image, of the policy `precompile` gives it, named back by `precompile`'s lookup (`jl_get_compile_hint_specialization`), and its signature names no `Main` or anonymous module, no free variable, no value with identity; otherwise its *frontier* is: the first instances below it, through its edges, for which that holds.
  - *The list* of a key holds one `precompile` statement per recorded root, with its compile time. The key is the packages its signature, its method and the methods of its record at any depth name (an extension as its parent and triggers), without Julia's own and without a package another package of the key requires; no build id. Sessions append files of their own; a writer folds them, most costly first within a budget.
  - *The key's argument.* The stakeholders of every fact below a deep-G2 root are in the closure of the packages its signature and method name (facts §2.2); a pirate or an extension its code selected is the module of a method among its edges. So a writer that loads the key's packages compiles what any session would.
  - *The image* of a list is named by the list and the builds of its packages, the system image and the CPU target. A detached writer (one per depot, under pidfiles) writes it by `compilecache`'s sequence from a module of the list's statements, with the key's packages as concrete dependencies and `--compiled-modules=strict`, and a sidecar: the list's digest and the requirements of the image's header.
  - *Loading.* After each package load, and never where an image is written, the image of every list whose packages and sidecar requirements are loaded at their builds is restored (`jl_restore_package_image_from_file`) and its CodeInstances handed to the validation of loaded code (`insert_backedges`); its module enters no list of loaded modules. A list with no image for the session's builds, or with a changed list, is behind, and written again at exit.
  - *Where.* The setting's cache directory's `sessionstore` (§2.5). `JULIA_SESSION_STORE=1` or `0`; on by default under the setting `all`; off in Julia's build.
- No part of this design stores a world, a session object or an address where a stable identity serves.

**Status:** Implemented, but for C-52 and C-183; compiling ahead: Planned; the store across sessions: Implemented, but for facts F-27 (gates `n12_image_instances`, `n17_rtsite_targets`, `n19_io_trait`, `n61_store_roundtrip` to `n64_store_off`).

---

## 10. Hooks for the library

### 10.1 Definition and image hooks

```c
void jl_set_method_definition_hook(jl_value_t *hook);   // hook(m::Method, after::Bool)
void jl_set_image_methods_hook(jl_value_t *hook);       // hook(ms::Vector{Any}, pkg::String) -> methods to leave inactive
void jl_set_module_end_hook(jl_value_t *hook);          // hook(m::Module)
void jl_set_method_expansion_hook(jl_value_t *hook);    // hook(argdata, code, m::Module) -> nothing, or (argdata, code) pairs
void jl_set_library_module(jl_module_t *m);             // in the library's definition: its `__init__` runs wherever a process loads it
jl_value_t *jl_library_hooks(void);                     // the hooks and settings installed in this process, for a check
```

- **The library's module.** The library installs its hooks in its `__init__`, and declares its module in its definition (`jl_set_library_module`). The mark travels with the module into its image.
  - Julia runs that module's `__init__` wherever a process loads it, from its source or its image, as a session does. This includes a process that writes an output that is not incremental (a trimmed build, a system image), where Julia defers every other module's `__init__` to the output's start.
  - **Not a process that starts from a system image that holds the library** and writes an output: it loads no library, and no `__init__` of the image's modules runs there, so it has no hook ([open issue 312](../open-issues.md#5-implementation-and-measurements)).
  - So the code such a process loads and compiles after the library has the library's hooks: a program's definitions are judged and expanded as in a session, its members are checked (§10.4), and the library's records are made up to the memberships images activated (§9).
  - The output runs the library's `__init__` again when it starts. `__init__` installs: run twice, it leaves each hook, load callback and error hint once.
  - **The output keeps the library's state of the writing process:** its records, its kept answers of the member checks, its callbacks and hints. That is sound: the answers are those of the process's world, and a later definition that would change one ends its check instances as at any session's (traits §5.10).
  - **The library's `__init__` may not depend on another module's `__init__`:** in such a process it runs where its dependencies' have not run.
  - `jl_library_hooks()` lists the hooks installed in the process (`nothing` where none is), and the settings the library turns on.

- **The definition hook** runs twice per method definition: before the method enters the table, where it may refuse it (no world is allocated), and once it is visible.
- **A refusal is an error the hook returns.** The runtime raises it at the definition, so the first frame of its backtrace is the method's definition, not the library ([traits §11.3](traits.md#113-errors-and-their-messages)). An error the hook throws is raised too, with the library's frames.
- **The module-end hook runs the package check** of a module in a fully typed mode ([traits §14.3](traits.md#143-the-package-check)), through a run-time site, with `newly_inferred` off.
- **The image hook** runs once per package image, with its methods for other modules' functions, before any is activated. Methods it returns stay inactive.
- Both run in the latest world, outside the world-counter lock, not for a definition a hook makes, and not while the system image is built.
- **The expansion hook** runs at a method's definition where its evaluated signature names a set, before a method is made: it answers nothing, or the list of (argdata, code) pairs the one definition makes in its place (the method at the kept forms and its forwarder, §6.3). Each is defined in order, without expansion, with the definition hook run for each.
- **The module-end hook** runs when a module's definition ends (`jl_eval_module_expr`), and for a package also while its image is written. The library checks there the methods that waited for later definitions (§6.7), judges the results of the methods of declared functions the module defined ([traits §6.8](traits.md#68-who-may-add-a-method)), and refuses a `struct S <: X` without its `@implement`.
- **Whether a module is still being defined** is the runtime's own table of the modules being evaluated (`jl_module_being_defined(m)`, read under its lock): true from `module` to the end of the module-end hook, false after, and false for a module loaded from an image, `Main` and an anonymous `Module()`.
- Strict mode, the override rule, a member's check kept while it is a member ([traits §5.10](traits.md#510-checks)), the `no_pirates` and `bounded` options use them.
- In the image hook a method about to be activated is inferred as it is: a call it makes to another inactive method of the same image infers `Union{}` there.
- Both hooks first bring the library's records up to the memberships images have activated (§9). The image hook runs before its image's own memberships are in force, which its build checked with its methods.

- **A declared function's method** (§6.8) is checked in the definition hook, before it enters the table, by the cheap rules against the entries it overlaps; its result at its module's end, or, where the module has ended or never ends, once it is visible ([traits §6.8](traits.md#68-who-may-add-a-method)). Once visible, a public method written with its result, in a module in a fully typed mode, declares its signature; the module-end hook declares the methods whose function became public after their definition.

**Status:** Implemented (the library's module: gate `n124_build_has_library_hooks`), but for a process that starts from a system image holding the library ([open issue 312](../open-issues.md#5-implementation-and-measurements)) and the library's reading of a process that writes an output as an image's build ([open issue 315](../open-issues.md#5-implementation-and-measurements)).

### 10.2 Hooks for strict mode

- **A deletion hook,** called at method deletion; it may refuse.
- **A report per image:** the edges that failed validation, with the winning method.
- **What a membership would replay,** read before a pirate's membership is declared: `jl_membership_replay_sigs(member, set)` lists each method at the set, or at a set it joins, with its signature at the member in the set's place (§5.5); `jl_membership_method_sig(member, set)` is the signature of the membership's method (§5.6). Both change nothing.
- **Strict mode's check at a membership** (§4.3): `jl_set_strict_memberships(on)`, set by the library's strict mode. With it on, the ambiguities at an image's activated memberships are taken with `jl_take_activation_ambiguities` (§9).
- **What ended a member's check instance:** the runtime keeps each check instance (§6.7) that ends, with the kind and cause of what ended it, in a list of its own (`jl_take_check_endings()`, `[kind, cause, code, …]`; the kind `nothing` for a binding's change), on while the library is loaded (`jl_set_check_endings(on)`), apart from the pirates' report; validation at a load notes a check instance that fails it (`jl_note_check_ending`). After a definition and after a deletion, outside every lock and in the latest world, it calls the library's hook (`jl_set_check_ended_hook`) where the list is not empty; a hook's own change is taken at the next call. The library reads the list itself after a membership and after a load.
- **What a definition ended, by class:** for each method definition, deletion, membership, and image whose activation or validation ends code compiled by facts in the deep class (§3.2), the runtime keeps the cause with the instances it ended, in a list the library takes after the definition or the load (`jl_take_deep_endings()`, `[kind, cause, code, …]`): the kind `:definition`, `:deletion`, `:membership` (the cause the membership's method, §5.6) or `:validation` (the cause the edge that failed at the load, which validation notes with `jl_note_deep_ending(edge, code)`). The list is filled only where such code ends, from the invalidation and validation that end it, so a definition that ends none costs nothing; it is kept only while the library asks for it (`jl_set_deep_endings(on)`). The library judges ownership and reports a pirate ([traits §12.2](traits.md#122-pirates)).

**Status:** Implemented.

### 10.3 Field-offset intrinsics

An optional extension, with keys: [extensions §1.6](extensions.md#16-field-offset-intrinsics).

### 10.4 The member hook

```c
void jl_set_member_hook(jl_value_t *hook);   // hook(T::Type, X::Type) -> nothing, or throws
```

- **The hook checks a member of a pattern** (a family, a closed abstract type, a set) that no declaration checked.
- **The runtime calls it at the member's first use,** where no answer is kept for (member type, set):
  - at dispatch, before the instance lookup; at a split's table miss; and at `invoke`'s miss, at the method it names: for each (member type, set) the call's match rests on (below); at each of these where the call is the box's constructor, `Dynamic{X}(x)`, for the argument's membership in each set of `X` (an intersection's components), which the box uses ([traits §7.7](traits.md#77-dynamicx));
  - in the compile queue: inference notes each (member type, set) that a call it resolves to a method at the set rests on (below), an `invoke` of such a method among them, and each that a call of the box's constructor it resolves at a member's type uses, with the code that rests on it: the CodeInstance being inferred, cached or not, or the nearest enclosing frame's where the frame has no code of its own: a frame cached locally (constant propagation), and the IR interpreter's, which infers a callee's code again at constant arguments and can resolve a call at a member that the frame's own inference saw only at an abstract type. When inference returns, before the code runs, the runtime asks the hook for each. A failing check leaves that use to dispatch, which raises the `ImplementError` there; a use in a branch not taken raises nothing; in the IR interpreter a failed answer leaves the call unrefined. The queue is drained wherever an outermost inference returns, outside its lock; in a finalizer, and where the task holds a runtime lock, the notes stay for the next drain.
  - **The members a call's match rests on** are found at any depth of the method's signature: each place where a set types what the call's argument type holds there, the argument itself, a member of a `Union`, a parameter of a `Tuple` or of another type (read at the call's type's supertype of that name), a type variable's upper bound, a vararg's element, a component of an intersection. The member is the call's type at that place, where it holds membership entries. Below a `Union` the match chooses: where the call's type falls under a member of the `Union` that holds no set, the match uses no membership; a set's member is the call's type only where it is in the set. A member at a place the signature does not type by a set is not asked.
  - **The queue is bounded as inference bounds a recursion.** A check infers the member's operations at the member, and its code notes the members it reaches; each check is an inference of its own, so inference's limit on a recursion, a limit on one inference's stack, does not join them.
    - The queue keeps, per (member type, set) it queues, the member whose check noted it first, by its type and set; none where code inferred inside no check noted it. A path of the queue's tree, as inference's stack is a path of its calls.
    - A node's family is its member type's name at its set: a family's members are its instances, as a method's are.
    - A member noted inside a check, with no answer and not queued yet, is compared where the edge from its noter's family to its own family stands on the chain already (a member of its family at its set, whose own noter is of the noter's family at the noter's set). It is compared with the noter where the noter is of its family at its set (a direct recursion, as inference compares with the frame that calls), else with that member.
    - It is queued unless it is more complex than the member it is compared with, by inference's measure of a recursion (`type_more_complex`, the two members as its sources, inference's tuple depth). A recursion over growing members (a type's nesting, a tuple's length, directly or through other families) notes at each step a member more complex than that, so where inference notes the members the queue ends where the edge first repeats; a member no more complex (of finitely many types) is queued. Code that runs inside a check is not bounded so: a member it reaches by dispatch (a constant's evaluation of a function declared foldable) is checked there as a root of the chain, and such a queue need not end ([open issue 310](../open-issues.md#5-implementation-and-measurements)).
    - **A member past the bound is checked at its first use by dispatch.** The call that noted it is inferred, typed as inferred, and left to dispatch: no inlining, no invoke, no evaluation at compile time, and it may raise. Dispatch asks the hook there, as at any first use, and raises the member's failure at its use. A member a run reaches is checked before its operation runs, ahead or at dispatch, but where inference runs code: a constant's evaluation of code whose call is resolved within the bound, and a call under a runtime lock (below), run the member's method before its check. One that no run reaches is not checked. Code with such a call holds a dynamic call, as code with a call inference limits does, and keeps it after the member gets an answer ([open issue 311](../open-issues.md#5-implementation-and-measurements)).
    - A member a call reaches while the task holds a runtime lock (a generated function's expansion, a constant's evaluation) runs, and is queued whatever the bound, noted by the check the task is in.
  - **Code compiled while a check is in progress on another thread waits for it:** before it runs (at each point where inferred code becomes callable: the end of its inference, the first run of code the JIT emits lazily, and the entry of an instance that returns a constant), the thread drains the queue itself and waits until no check is in progress elsewhere, then looks the code up again, or dispatches the call again where the check ended the code. The wait is for every check in progress, not for one instance: code rests on a member through any instance inferred with it, an inlined caller among them. It waits only where it holds no runtime lock and is not inside inference, a finalizer or a pure callback, and runs other tasks while it waits, so that a check that waits itself (a sleep, I/O) resumes.
- **It is not called for a stand-in of the library's check** ([traits §14.1](traits.md#141-the-opaque-stand-in)): a stand-in under a set is a member by the check's assumption, and no answer is kept for it.
- It is called for an argument whose chain carries an entry, or has a set as a declared supertype: a member by its definition (`abstract type A <: X end`) is reached through its `@implement`'s entry, and a type under a set by its definition with no entry yet is refused by the library ([traits §5.2](traits.md#52-with-the-types-definition)). That refusal is not kept as an answer: the declaration ends it.
- **Inference never calls it itself;** the use is noted in the calling frame first, so a failure ends the code that holds a folded result.
- **The hook runs where the task holds no runtime lock,** outside a pure callback's restriction on reflection, in the latest world.
  - Where the task holds one (inside inference: a generated function's expansion, a constant's evaluation), dispatch at a member treats it as inference does. A kept answer is read: a pass passes, a failure raises its error. A member with no answer is noted for the queue with the code that rests on it: the instance whose expansion runs, or none for a constant's evaluation, whose calling frame noted the use. The call runs; the member's method may run once inside the expansion before its check.
  - The queue is drained when the outermost inference returns, outside its lock, before the code runs. A failure there ends the code the expansion fed; its next expansion reads the kept failure and raises.
  - Elsewhere, a generated function's expansion included, the hook runs in place, and its answer is kept per (member type, set), independent of the generator's world.
  - **A task switch is refused while the task holds a runtime lock** (the lock's record is the thread's, and its waiters spin). A hook reached under a lock by a path not listed here raises there, and does not hang the process or corrupt a thread's list of locks.
  - It is not asked in a finalizer. A check does not fail for where it ran. Inference reads the kept answer: none, it notes the member for the queue; a failure, it leaves the call to dispatch. A per-(member type, set) state marks a check in progress; a check that reaches its own member again raises, and code compiled inside a check uses its member without waiting for it. Inside a check is the task's state, not the thread's: a check may yield and resume on another thread.
- **A package image keeps the answers that passed while it was built** ([lowering §11](lowering.md#11-checks-errors-and-what-images-keep)): the pairs (member type, set) travel with the image's memberships. At load they count as passed, so the hook is not asked again, and the library reads the list (`jl_activated_member_checks`) to make the checks' records again.
- **A failure is no change of the world.** The code compiled with the failed use resolved, and the cache entries the check's own matching made, end in every world, not from the latest one: a task that runs in an older world compiles the use again, left to dispatch. The code ended is the code noted with the use, whether or not a cache holds it (code inferred on another thread while the check ran may have lost the cache's insertion and still be called), and before or after it is filled (code another task is still inferring has no worlds yet: the ending is kept on the code and applied when its worlds are set, at its fill and at its update), with its callers through their backedges, and the instance's cached code. The ending is an invalidation under the world counter's lock: code inferred meanwhile that rests on code ended in every world is ended, not opened to later worlds, when its worlds are promoted.
- **A check that failed can pass later** (a member by its definition, once declared). The code compiled while it failed is then compiled again, with the use resolved.
- **The runtime keeps the answer per (member type, set),** in a table that inference and the compile queue read. A passed answer stays. A failure stays for inference, which leaves the use to dispatch; dispatch asks the hook again at its next miss, since a later declaration or method can make the check pass, and the cache entries the failure left are dropped: the check's own (every entry whose signature names the member in an argument, at any depth), and every entry that would serve the call it leaves: an entry whose signature the call's types are a subtype of, whatever its shape. That is the entry inference's own method matching made at the call's types (a constructor's call, whose types hold a `Type{T}`, among them), and an entry Julia's cache keeps wider than the call's types (at a vararg's tail, at a `@nospecialize` argument). Checks at a first use are for members no image checked.
- What a kept answer rests on is its check instances, which an image keeps as code and validates at load ([traits §5.10](traits.md#510-checks); §6.7).

**Status:** Implemented, but for C-31, C-190, C-196 and C-197, and for [open issue 338](../open-issues.md#5-implementation-and-measurements) (a failed check that a later method does not end) and [open issue 342](../open-issues.md#5-implementation-and-measurements) (a cache entry that reflection's method matching made at a member serves a call that dispatch never asks the hook for) (gates `n24_hook_compile_queue`, `n70_member_threads`, `n84_package_composes`, `n90_member_irinterp`, `n91_member_unfilled`, `n92_member_generator`, `n92b_member_generator_yield`, `n122_member_queue_ends`; the box's constructor and a constructor's call left to dispatch: `n130_box_member_session`; a member at any depth of a signature: `n136_member_composite_session`; a cache entry wider than the call left to dispatch: `n137_member_wide_entry_session`).

---

## 11. Changes useful without traits

Each applies to all code.
- **An invoke keeps the exact specialization over a widened varargs tail,** where the compileable signature only widens a `Vararg` tail and the exact specialization has code.
- **An inference cycle's members inline each other:** when a cycle finishes, each optimized member is offered to the inliner of the members optimized after it.
- **The run-time `return_type` entry in the system image:** `_return_type(::NativeInterpreter, ::DataType)` is a compiler bootstrap entry; with the facts policy, so is the entry of `return_type`'s own interpreter (§1.4).
- **Reflection in the compiler's world** with an explicit `NativeInterpreter`.
- **The dispatch profiler:** `JULIA_DISPATCH_PROFILE=1` counts dynamic calls per callee method, per lookup path and per call site.
- **Base's type introspection on builtins and `invoke`:** the helpers that assert their effects (`padding`, `CyclePadding`, `array_subpadding`, `packedsize`, `fieldcount`, `fieldcount_noerror`, `datatype_fieldcount`, `isabstracttype`, `unwrap_unionall`, `isvatuple`, `unwrapva`, `datatype_alignment`, `datatype_npointers`) and the type joins (`typejoin`, `typesplit`, `tailjoin`, `full_va_len`, `promote_typejoin`, `_promote_typesubtract`, `rewrap_unionall`, `unwrapva`, `supertype` of a `DataType`) read a type's fields with `getfield`, take sizes, offsets and field types from builtins or the runtime, and call each other through `invoke` at the callee's own signature. A package's methods for its own types cannot make their assertions false, nor reach the code compiled over them. The same rule where Base stores a value of any type: `IOContext`'s property list through `ImmutableDict`'s own constructor, and `Val(x)` built with `new`. A package's methods for its own types do not reach the helpers' own code; code that calls such a function itself (`eltype` calling `unwrap_unionall`) is reached as any caller is.
- **Error paths build their exception at a concrete signature:** a helper that raises takes what it reports by its type (`Core.throw_inexacterror`'s type as `::Type{T}`, `DomainError`'s message, `string_index_err`'s string), and an exception's convenience constructor builds with `new` (`TypeError`'s three-argument form). A package's method for its own type reaches no caller of an error path.
- **The scheduler writes a task's fields with `setfield!`:** `yieldto` sets the result as `schedule` does. The task code passes an exception and a payload at the callee's own signature: `close` stores with `setfield!`, `notify_error` and `notify` call through `invoke`, and `schedule`'s body with a payload is one function inferred once.
- **The type predicates and layout readers read a type's fields with `getfield`** (`isbitstype`, `isconcretetype`, `ismutabletype` and the readers of a type's layout), as do the joins under `promote_typejoin_union`, a tuple's `eltype` and `CyclePadding`'s iteration.
- **`TypeVar` and `UnionAll` are inferred once** (`Base.@nospecializeinfer`) and matched at the call's own signature; `_promote_typesubtract` and `fieldname`'s error path are inferred once, at the instance that runs.
- **A dispatch edge keeps the call's own signature** where the call reaches an instance wider than its match (§3.1; in plain Julia a `Base.@nospecializeinfer` method, and `!==`, inferred once at `(Any, Any)`): a method defined later invalidates the caller only where it replaces the matched method over the call's signature.
- **`issorted`'s keyword body is specialized on `lt` and `by`,** so the order resolves there, and a trimmed program that calls `unique!` builds.
- **`Base.Experimental.entrypoint` takes a `MethodInstance`,** the specialization itself, where it is not the one its signature would name: a build compiles the instance as given.
- **`Base.infer_return_type`'s inference** (`typeinf_type` at a `NativeInterpreter` and a method match) is compiled into the system image.
- **`applicable` at argument types that meet in `Union{}`** is `Union{}` only where an argument's type is `Union{}`, else `Bool`.
- **`Val(x)` is built with `new`,** and `IOContext(io, k => v)` stores through `invoke`: a package's method for its own type does not end their callers.
- **A closure captures an argument marked `@specialize` with its type.** Only `@nospecialize` leaves a capture untyped; lowering had read both alike, so a closure over a kernel's `@specialize` argument dispatched on every use.
- **`show(io, ::Symbol)` is a function at `Symbol`** (`show_quoted_sym`): showing a symbol, as `repr(:x)` in an error's message, does not reach the printer of expressions.
- **A branch's refinement is a transfer function of the interpreter:** `conditional_change(interp, 𝕃ᵢ, currstate, condt, then_or_else)`, the change a branch on a `Conditional` makes to its slot's type. Its default is the lattice's rule, unchanged. An external `AbstractInterpreter` overloads it for its own type, as it overloads a builtin's or a call's transfer function, to keep a refinement the default drops (the library's bounds check, behind its switch, keeps a stand-in's refinement to a type under its bound, traits §14.1).
- The world-checked caches of §8.1 and §8.2, and an image's rule for a signature type without a hash (§9).

**Status:** Implemented, but for a branch's refinement as a transfer function of the interpreter: Planned (built, and merged with the bounds check).

---

## 12. Status index

| Interface | Status | Section |
|---|---|---|
| the facts inference, fact signatures, run-time sites, `return_type`, effects | Implemented, but for C-47; revalidating `return_type`'s cached answers: Optional | §1 |
| the policy per method; one CodeInstance per MethodInstance and policy; calls between policies; the setting `all`; `--trim` | Implemented, but for C-50 | §2 |
| fully typed mode | Implemented; reading the record of the code as written: Planned | §2.7 |
| the dependency record; G2 as a predicate, the deep class | Implemented, but for C-51 and C-52 | §3.1, §3.2 |
| one compiled code per result | Implemented | §3.3 |
| the record of each inferred call | Planned: written; read by `fully_typed`'s session sites and root causes, by no check (E-598, E-600), but for C-187 | §3.4 |
| sets and their contracts, memberships, worlds, transitivity, subtyping in the walk | Implemented | §4.1–§4.5 |
| one instance per member | Implemented | §4.6 |
| three layers; negatives fold with an edge; positives through entries | Implemented, but for C-51, C-77 and C-79 | §4.7, §4.8 |
| intersections `All{X, Y, Z, …}` | Implemented | §4.9 |
| type values as members | Implemented | §4.10 |
| methods at sets in the table; specificity; match ranges | Implemented | §5.1–§5.3 |
| the ambiguity report at a membership | Implemented | §5.4 |
| a membership invalidates as a method does | Implemented | §4.3, §5.5 |
| the membership's method and the edges | Implemented; what the method leaves: Open ([open issue 180](../open-issues.md#4-design)) | §5.6 |
| an argument compiled as Julia compiles it | Implemented | §6.2 |
| keys: `TraitKey`, calls from code per key, the calling convention, the adapter, field offsets | Optional: [extensions §1](extensions.md#1-keys-code-shared-among-members-the-contract-sees-alike) | §6.1, §6.4–§6.6, §10.3 |
| the forwarders, made where a method at a set that erases by default is defined | Implemented, but for C-111 and C-146 | §6.3 |
| the definition-time check: the instance at the box | Implemented, but for C-115 and [traits T-129](traits.md#19-deviations) | §6.7 |
| a declared result on `Method`; lowering's record of `f(…)::RT` | Implemented | §4.1, §6.8 |
| the kept forms in `Core`: `Dynamic{X}`, `Compiled{T}` | Implemented | §6.9 |
| operations on a value typed by its trait; the split; the table | Implemented | §7.1–§7.3 |
| `Callable`: every function a member, the signature checked at the box and at a wrapper's entry, the result on return | Implemented, but for C-146 | §7.4 |
| A closed abstract type with a contract; `IO`'s contract, its candidates, the eraser `IOContext{IO}` | Implemented; the targets at a stream past the candidates: Open ([open issue 170](../open-issues.md#4-design)) | §7.1, §7.5 |
| a closed build | Implemented, but for C-86, C-87, C-156, C-176, C-177, C-180, C-182 and C-184 | §7.6 |
| world-checked caches: `:caller_world`, the per-call-site cache | Implemented; exact-type entries: Optional | §8.1, §8.2 |
| further caches at dynamic boundaries | Optional | §8.3 |
| memberships in images; the record toward a machine-code cache; the store across sessions | Implemented, but for C-52 and facts F-27; compiling ahead: Planned | §9 |
| hooks, the module-end hook included; the member hook | Implemented, but for C-31 | §10 |
| changes useful without traits | Implemented; a branch's refinement as the interpreter's transfer function Planned | §11 |

---

## Deviations

The rows below are where the implementation falls short of this page; the heads are in [the state](../state.md). IDs are shared with the record's other references and never reused.

| ID | Section | The reference says | The implementation does | Where |
|---|---|---|---|---|
| C-187 | [§2.7](#27-fully-typed-mode), [§3.4](#34-the-record-of-each-inferred-call) | A lookup's one covering match with unknown static parameters, where the code can compile it, is no match that leaves the rest to dispatch. | The record leaves to dispatch every lookup with a match whose static parameters are unknown, the one covering match the inliner compiles included (`compileable_specialization` is not asked), and reaches nothing through a lone such match. As E-597's probe read it. | `Compiler/src/callrecord.jl` (`lookup_kind`, `row_targets!`) |
| C-189 | [§2.7](#27-fully-typed-mode) | An operation's call on a value known by its trait, and a declared function's call, are no fault of the modes. | `nodyncall` counts the dynamic call the inliner leaves past an operation's split's cases or for a declared call (`handle_declared_result!`, the split's last branch: a call with no information, which `note_dynamic_calls!` counts): fully typed session code with such a call starts with the check, which asks the build's check, so that a member's fault behind the call is refused (GT-16); the record reads the call settled ([open issue 288](../open-issues.md#5-implementation-and-measurements)). | `Compiler/src/facts.jl` (`note_dynamic_calls!`), `Compiler/src/ssair/inlining.jl`; gate `n115_ambiguous_lookup` (3), an expected failure |
| C-191 | [§4.4](#44-transitivity) | Subtyping is transitive, whichever link is a declared supertype and which a membership: a type under a closed supertype that is a member of a set is under the set. | Not at a `never_member` type (§4.1): `obvious_subtype` answers no for one without reading the memberships on its declared supertypes. `Core.IntrinsicFunction <: Function` and `Function <: Callable` hold; `Core.IntrinsicFunction <: Callable` does not. Code compiled at `::Function` selects `Callable`'s method and folds `isa Callable` to `true` for an intrinsic, where run-time dispatch and `isa` say no: 2 disagreements, under the could-join mode and without it (`experiments/implementation/fta1-review/probes/q5b.jl`, case `callable`, its expected failure). Could join agrees with subtyping there, so the bound of §5.5 holds. Proposal: `never_member` means no membership of its own; subtyping reads the memberships on the type's declared chain as for any type, and `jl_could_join` answers through its declared supertypes. | `obvious_subtype` in `src/subtype.c` |
| C-31 | [§10.4](#104-the-member-hook) | Code that rests on a member whose check is pending or in progress runs on no thread before the check ends. | Every point where inferred code becomes callable waits (the end of inference, the JIT's lazy entry, a constant return), but only where the task holds no runtime lock and is not inside inference, a finalizer or a pure callback: code that such a context runs (concrete evaluation of a user's function, a finalizer) runs without waiting. Gates `n24_hook_compile_queue`, `n70_member_threads`. | `src/gf.c` (`member_wait_queue`, `member_may_wait`, `jl_fptr_const_return`, `jl_fptr_wait_for_compiled`) |
| C-47 | [§1.4](#14-return_type) | In code compiled by facts, plain inference's answer is folded where it rests on facts (at most four concrete signatures, one covering method each, every edge at a fact). | Such an answer is asked at run time too: only a constant, a concrete type that is not a kind, or `Union{}` from the facts answer is folded. | `Compiler/src/tfuncs.jl` (`return_type_tfunc`) |
| C-50 | [§2.4](#24-calls-between-policies) | The operation of `modifyfield!`, `modifyglobal!` and `memoryrefmodify!`, and a builtin that calls a function, reached by a dynamic call, dispatch with the policy of the code that calls them. | They reach with the setting's default; so does an ABI converter's generic call. | `src/builtins.c` (`jl_apply_reach`), `src/datatype.c`, `src/codegen.cpp` (`emit_abi_dispatcher`) |
| C-51 | [§4.8](#48-negatives-fold-with-an-edge-positives-through-entries), [§3.1](#31-the-record) | A positive answer through an entry folds, with the code's worlds from the entry's and the entry in its record. | It folds at `isa`, `<:`, a dispatch match, `new`'s field tests and a store's or a `typeassert`'s type test (the statement's flag) in the frame being inferred. `typeassert`'s nothrow, `typesubtract` and the semi-concrete pass leave such an answer unfolded; the optimizer's effect query at `new` proves no such test. The optimizer's other queries by `⊑` answer through an entry without recording it: the inliner's match coverage, the deletion of a `typeassert` whose argument is under its type (`adce_pass!`). Their code rests on the membership with no edge of its own; where the statement came from an inlined callee, the callee's edges carry it. | `Compiler/src/typeutils.jl` (`positive_fold_blocked`), `Compiler/src/tfuncs.jl`, `Compiler/src/ssair/passes.jl` (`adce_pass!`), `Compiler/src/ssair/inlining.jl` |
| C-52 | [§3.1](#31-the-record), [§9](#9-images-and-the-machine-code-cache) | The record tells result edges from dispatch edges, gives a code edge the digest of its callee's lowered code, records the layouts of the types whose fields the code reads, and names its targets by identities stable across sessions. | An edge to a callee names its CodeInstance, result edge or code edge alike; no layout is recorded; targets are objects of the session or its images. In a session a method's identity and the binding edges serve. The rest comes with the machine-code cache, which is not built (§9). | `Compiler/src/stmtinfo.jl` (`add_edges_impl`), `Compiler/src/typeinfer.jl` |
| C-77 | [§4.8](#48-negatives-fold-with-an-edge-positives-through-entries) | Inference folds a pair's negative at every site that consults `has_open_set`. | It folds at `isa` and `<:` (`isa_tfunc`, `subtype_tfunc`), in a frame that records the edge. `tmeet`, `isa_condition`, `typesubtract` and the constants' and conditionals' meets refuse it. | `Compiler/src/typeutils.jl` (`negative_fold_blocked`), `tfuncs.jl` |
| C-79 | [§4.8](#48-negatives-fold-with-an-edge-positives-through-entries) | Where an intersection no type is in, inference relies on it as on any negative. | It folds at `isa` (`isa_tfunc`) and at dispatch's lookup (`drop_unmet_matches`, `src/gf.c`). `<:` (`subtype_tfunc`), `tmeet`, `typeassert`, a conditional's narrowing and a declared argument type meet a set `X` with `AbstractString` as `All{AbstractString, X}`. An intersection of more than two components, or a component with free variables that is neither an abstract type nor a set, is not asked. | `Compiler/src/tfuncs.jl`, `abstractinterpretation.jl` (`drop_unmet_final_matches`), `src/datatype.c` (`jl_unmet_final_cells`); gate `n20_unmet_lookup` (4) |
| C-86 | [§7.6](#76-a-closed-build) | A family's and an abstract type's members in a closed build are the types the program uses as members. | The build counts the types its optimized code forgets at a place, the flows between places, and an operation's branches' results at its declared result. Not counted: a value whose type no compiled code forgets (made by a foreign call or by reflection, or held in a constant (any operand of the code, read through its fields and elements) deeper than three levels or past 4,096 elements); a narrowing by a call the build did not inline into a test. These gaps reach a concrete type that one entry makes a member of every instance (`@implement Callable T`) as they reach a function. No test says whether a value in a field of a struct forgotten whole, read at the wider type, is counted. A value not counted raises `MethodError` at the branch (`experiments/implementation/w158/apps/f-gap.jl`, `f-gapfn.jl`). Not counted either: a member stored through a struct's constructor into a field typed by the set (`experiments/implementation/w197-review/prog/splitgood.jl`: two members that hold, stored in `g::Grow`; the build reports `split with 0 candidates`, and its binary raises `MethodError` where the session prints `2` and `3`; E-638). | `closed_note_used!`, `note_closed_flow!`, `closed_note_result!` in `Compiler/src/typeinfer.jl` and `abstractinterpretation.jl`, `closed_candidates`, `closed_entry_free` |
| C-87 | [§7.6](#76-a-closed-build) | The split over a set's members costs what a session's does: a branch among a few, a table past them (§7.3). | In a closed build every member is a branch, an `isa` test in the entries' order; a set of more than 1024 members is not split. | `MAX_CLOSED_SPLITS` |
| C-111 | [§6.3](#63-the-forwarders) | The forwarder records the method it forwards to, so that reflection shows one definition, and redefining or deleting the method takes its forwarders with it. | The two are ordinary methods of the table, entered in order by the expansion hook: `methods(f)` lists the method at the kept forms and its forwarder, both at the definition's line. A forwarder is found by a mark in its code (`Expr(:meta, :erasing_forwarder)`, TraitWorld's `_is_forwarder`), not by a record of its method. A redefinition makes both again at the same signatures and replaces them; a deletion of the method at the kept forms takes its forwarders, found by the mark, the definition's file and line and the arity (TraitWorld's deletion hook, `_forwarders_of`). | `src/method.c` (`method_def`), `src/gf.c` (`jl_call_expansion_hook`); TraitWorld `src/erasing.jl` (`_expand_definition`, `_is_forwarder`) |
| C-115 | [§6.7](#67-the-definition-time-check) | The check reads the method's instance at the box, the instance a box's call runs: inferred by the native interpreter, cached with its edges, kept by an image; nothing else infers for the check. | Where a box's call runs an instance at another signature (for a method of a trait without the default), or Julia's cache keeps no code, the library infers the instance apart (`check_at_box`: `Base.code_typed_by_type` with a `NativeInterpreter(world; facts = true)` of its own), as it infers each callee below a call that only throws. A later definition of a function it called does not check the method again; only a name not yet defined and the module's end do (`_check_pending_bounded`, `_end_pending_bounded`). Beside it the classification is built: `Compiler.DefinitionCheckInterpreter` (an ephemeral cache, the library's hook at each known call) and the library's `classify`. | TraitWorld `src/atbox.jl` (`check_at_box`, `_box_instance`, `box_signature`, `_stand_in`), `src/classify.jl` (`classify`, `check_definitions`, `_decide_bounded`, the pending lists); `Compiler/src/types.jl` (`DefinitionCheckInterpreter`) |
| C-146 | [§6.3](#63-the-forwarders), [§7.4](#74-callables-call) | A wrapper at a `Callable{A, S}` argument is tested where it enters every method as written. | The library's hook answers the entry only where exactly one positional argument has a `Callable` component, written in the signature (not through a `where` variable's bound), the set's parameters given (not lifted), outside a keyword body; elsewhere a wrapper of a function with no method at `A` enters untested, and the error is the call's own `MethodError` where the method calls it. | TraitWorld `src/erasing.jl` (`_wrapper_entry`) |
| C-149 | [§4.9](#49-intersections) | Two instances of one set that may differ in an input meet as `All{X{A}, X{B}}`, also where both leave parameters free. | Where the two instances' variables unify, the answer is the unified instance alone: `Callable{Tuple{T}, T} where T` against `Callable{Tuple{Int}, S} where S` gives `Callable{Tuple{Int}, Int}`, without the members of both at other input values. The answer is exact where one side has no free variable. | `src/subtype.c` (`intersect`, the branch for two instances of one set) |
| C-156 | [§7.6](#76-a-closed-build) | Past the product's bound, a call that a forwarder serves is the forwarder's, called once. | A forwarder whose source an image strips is not recognised: the product's rule applies, and past the bound the verifier refuses the call. | `closed_is_forwarder` in `Compiler/src/abstractinterpretation.jl` |
| C-177 | [§7.6](#76-a-closed-build) | A caught exception and an error's message print in a build. | Base's exceptions keep values in fields typed `Any` or `AbstractString`, and their hints in a `Vector{Any}`, so `showerror` of them is refused (E-572: 94 sites at stand-ins; a caught `DomainError` 116 errors; an error message 80). | `base/errorshow.jl`, `base/experimental.jl` |
| C-190 | [§10.4](#104-the-member-hook) | Inference notes each (member type, set) that a call it resolves rests on. | A call at a family's type that is not concrete (`W70`), resolved to a method at the set, is folded with no member noted, so no check runs (gate `experiments/implementation/ft6b/gates/n88_member_family_check.jl` fails, on a build at f1552a5d90). The same at a value typed `Any`: the inliner splits the call by `isa` at the set and invokes the set's instance, so nothing dispatches at the member (`experiments/implementation/ft6c/diag/n92dbg4.jl`). Proposal: leave such a call to dispatch. | `Compiler/src/abstractinterpretation.jl` |
| C-196 | [§10.4](#104-the-member-hook), [traits §7.7](traits.md#77-dynamicx) | Making a box of a member is a use of its membership: the hook is asked where the box is made. | A box made where inference resolves Core's constructor at a type that is not concrete and no set (`mkabs(x::Thing) = Dynamic{Grow}(x)` at a member under the abstract `Thing`; `invoke(Dynamic{Grow}, Tuple{Any}, x)` at a value not known) asks no hook: the constructor's `new` is inlined, its field test passes through the membership, and the call at the box raises the assertion's `TypeError` where the member's `ImplementError` is the rule. No wrong value. Proposal: where the argument's type is not concrete, leave the box's constructor to dispatch, as a call at a value typed `Any` already is. Expected failures: `absbox` (`variants2`) and `invkany` (`variants`), `experiments/implementation/w316-review/prog/` (E-680). | `box_constructor_set` in `src/gf.c`; `Compiler/src/abstractinterpretation.jl` |
| C-197 | [§10.4](#104-the-member-hook) | Below a `Union` in a method's signature, where the call's type falls under a member of the `Union` that holds no set, the match uses no membership, and none is asked. | A member of the `Union` that holds a type variable of the signature (`Union{AbstractVector{T}, Grow} where T`) cannot be tested alone, since subtyping at a free variable does not answer. There the match itself is asked whether it holds with no membership at all, and if it does nothing is asked (`uv(x::Union{AbstractVector{T}, Grow}) where T` at a vector type that is also a member returns its value). Where the match needs a membership at another place (`uv2(x::Union{AbstractVector{T}, Grow}, y::Grow) where T`), the call's type at the `Union` is asked for the set too, and a member whose check fails raises its `ImplementError` at a call that does not use its membership. No wrong value. Proposal: test the call's type against that member of the `Union` with the type variables the match binds (its static parameters). Expected failure: `uv2`, `experiments/implementation/w336/prog/c197.jl` (E-687)
| C-180 | [§7.6](#76-a-closed-build) | A place typed by an abstract type that is no set is a set by use where it is closed; one that is not closed is refused, for a set too. | Not built: such a place's call stays dynamic and is refused; a set's place reached by a value the build does not follow counts that value as every value of its type (W-191's runaway). So rule 19 ([traits §14.4](traits.md#144-packages-loaded-together)) reports, at a closed site of such a type, a composing failure the intended design does not have (gate `n95_abstract_residual`, its `bump` case: C-180's interim). | `closed_note_used!`, `note_closed_flow!` in `Compiler/src/typeinfer.jl` |
| C-184 | [§7.6](#76-a-closed-build) | A method that breaks one of Base's declarations is refused by the build where its result is disjoint (traits §6.8; the design's rule 18, its exception). | Only at an operation's member by use (`Core._declared_disjoint`). A call the build resolves by concrete types reads no declaration: a plain module's pirate `==(::Int, ::String) = missing`, reported where it is defined, reaches a package bounded by `Equatable` at `Union{Int, String}`, whose program's check passes and whose run raises `TypeError` in the package's code. | `Compiler/src/ssair/inlining.jl` (the disjoint branch only in an operation's split); the must-refuse corpus, row Y6 (an expected failure) |
| C-182 | [§7.6](#76-a-closed-build) | A set or site still growing after the last round, or past 1024 types, is saturated and named. | Built for a build (`closed_report_saturated`), not shown by a program: no program of the suite saturates. The session's check (`fully_typed`) does not name a saturated set. | `Compiler/src/typeinfer.jl` |
| C-183 | [§9](#9-images-and-the-machine-code-cache) | An incremental image keeps no method instance at a stand-in. | An image written with the check still holds 8: TableCore's box methods `nrows` and `cell` at `Dynamic{Column{Opaque{2}}}` and their `_SplitTarget`s. The image writer prunes them only from the methods' own specialization lists (`experiments/implementation/ft4/logs/probe-image-tables-with-r4.log`). | `src/staticdata.c` |

| C-172 | [§7.1](#71-the-rule) | A declared result's check names the declaration wherever it fails. | Where a value is passed on to a method at the set (the §7.4 marks), the check is `typeassert`'s: a bare `TypeError`. | `handle_declared_result!` in `Compiler/src/ssair/inlining.jl` |

| C-175 | [§2.7](#27-fully-typed-mode) | A statement is lifted wherever a call can only raise because of it. | Through an invoke, lifting needs the callee's cached result to be `Union{}`: a call that raises only at a constant passed into a callee not inlined is not lifted. | `verify_lift` in `Compiler/src/verifytrim.jl` |
| C-176 | [§7.6](#76-a-closed-build) | A build counts and lists calls, each once. | It counts statements: one call inlined into several code instances counts once per instance (`csvdf`: 442 statements, 124 calls); the session's report counts calls. | `Compiler/src/verifytrim.jl` |

**Retired IDs** (their rows are in [the ledger](../../attic/writeup/record/deviations-retired.md)): C-192, C-193; C-188; C-185, C-186; C-178, C-179, C-181; C-171, C-173, C-174; C-1 to C-30, C-32 to C-46, C-48, C-49, C-53 to C-76, C-78, C-80 to C-85, C-88 to C-93, C-100 to C-106, C-110, C-112 to C-114, C-116, C-130, C-147, C-148, C-150 to C-155, C-157 to C-170.
