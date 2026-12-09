# Review: the five places where FT-2 found the design not working as written (2026-12-09)

**Asked by the main session (2026-12-09),** under the user's standing word: "Do not consider the decisions documented in the design as absolutely unmutable, if something comes up that causes you to alter them, have an Opus agent review that suggestion and make decisions yourself." The suggestions reviewed: the five choices stage FT-2 made, marked mine, where [the design](../plans/2026-12-09-fully-typed-packages.md) (rules 7 and 15 as amended on 2026-12-09) does not work as written. The decision row: [the decision log](../record/decisions.md), the row "The opaque stand-in and the surface report (FT-2)".

**How it was done.** By one Opus agent. No further agent.
- Read: `CLAUDE.md`; the design, rules 5 to 8, 15, 16, 18 and §3; [the review of rule 15's scope](2026-12-09-rule15-scope.md) (its findings 1, 2, 8, 9 and Part 2, items 10 to 14); [the review of G-6's composing claim](2026-12-09-aot-composing-goal.md), finding 1; [traits](../reference/traits.md) §7.3, §7.9, §14, §14.1, rows T-172 to T-175; [compiler](../reference/compiler.md) §4.1, §4.8, §7.1; `experiments/implementation/ft2/README.md`, `probe_fields.jl`, `debug_mix.jl`, `logs/debug-mix.log`, `logs/report-{tables,odecore}-r4.txt`.
- Read the code: julia `ft2` 579db69f00 (`has_standin`, `jl_set_standin`; `Compiler/src/abstractinterpretation.jl` 2498-2549, `concrete_eval_eligible` and `names_open_set_const`; 150-185 and 355-410, `declared_operation_result` and `declared_field_type`; `src/toplevel.c:780`, `src/module.c:934`, `src/builtins.c:2169`); TraitWorld `ft2` 01be0c8 (`src/standin.jl`, `src/dynamic.jl`, `src/atbox.jl:36-50, 315-382`).
- Ran two small probes on a compute node (csp14c01, 4 cores, the build of FT-2's README: julia 579db69f00, TraitWorld 01be0c8 at `wt/ft3-tw`, environment `ft2/env-tables`; one run each, under a minute). The scripts and their output are in §5: this review is their only home.
- Each finding says **verified** (a probe's output, a code line) or **reasoned**.

**Status.** Findings for the main session. Nothing here is in force.

## 1. Verdict

**Accept items 1, 4 and 5 as recorded, with changes to what the design's text says and to what each fix is. Amend item 2's criterion. Turn item 3 around: its "cost" is the right rule, not a deviation.**

| | Item | FT-2's choice | Verdict |
|---|---|---|---|
| 1 | `_declared_fields` cannot be ordinary foldable code | keep the generator, listed as "rests on" (T-173) | **Accept the interim.** Rule 7's sentence was wrong: the review of rule 15's scope (item 14) claimed a fold it had not probed. The fix: the compiler answers a question about a set's declaration itself, as `fieldtype` answers one about a struct's fields. Not the generic guard narrowed. |
| 2 | Rule 7's example passes: Base's `no_op_err` is a raise, not a "no method" | in the module's own code, a call at an open value that only raises is a fault | **Accept the fault class; change the criterion.** "Only raises at the stand-in, and not at the variable's bound." The list of raises FT-2 excludes by name misses deliberate raises of Base (verified: two false faults). One criterion then serves branches, raises and the bounded check. |
| 3 | The existential is not opened per value | an operation's call outside its declared signatures is a fault; `put3!(c, get3(c, 1))` reported too (T-174) | **Make the cost the rule.** Each use of a value read from a place opens it anew, as Java's capture conversion does. A method at `Col3{T}`, Julia's function barrier, opens it once. Per-value opening is not the end state: the build's split loses the same correlation, and the stand-in clause would refuse what the check passed. Retire T-174 as a deviation. Generalize the fault to every declared function's call. |
| 4 | The bounded check still samples at `Float64`, `Int`, `Symbol`, `String` | keep until FT-4 (T-172) | **Accept.** Add: §7.3's "only throws" refuses a raise on purpose at the box (verified), against §14's rule; both take item 2's criterion when FT-4 merges them. A small count before FT-4 of what the switch refuses. |
| 5 | Fresh stand-ins by `Core.eval` fail while another package precompiles | a runtime call that makes a fresh type (T-175) | **Accept, and widen.** The check's entries are evaluated methods too (`_make_entry`), the larger problem. The principle: the check leaves nothing in the world. A gate: a package's image holds no stand-in. |

**A pattern runs through items 1, 2 and 4: what the check decides because of the stand-in's type.** Rule 7 already reads a branch so ("folds at the stand-in and not at the generalized signature", FT-2's decision row). A raise is the same question (item 2). The bounded check's raise at a box is the same question at the box (item 4). One sentence in rule 7 states it once, as the review of rule 15's scope asked for disguised tests (its item 13).

**A second pattern runs through items 3 and 5: the check models the members, it does not make them.** FT-2 builds the place's members as code (an entry method that stores them) and the stand-ins as evaluated types. The check should take both as its own assumptions (item 5). And it should model what the build compiles, no more precisely (item 3).

## 2. Findings

### 1. `_declared_fields` as ordinary foldable code (Minor)

**What FT-2 found (verified,** `abstractinterpretation.jl:2508-2513`, FT-2's `probe_fields.jl` and `logs/libtests-each-r1.log`):
- `concrete_eval_eligible` returns `:none` where a constant argument names an open set, outside a closed build: "Concrete eval disabled for a set given as a constant". Line 1703 makes such a call's effects not consistent too.
- So a `:foldable` `_declared_fields(::Type{X})` at a box's trait is not evaluated. The scan of the field table does not fold, and a box's field read is typed at run time. Bounded methods that read a declared field were refused.
- The library's own `_dynamic_field_type` (`dynamic.jl:64-65`), the "ordinary form" the review of rule 15's scope cited as proof (its item 14, marked verified), meets the same guard. That review's claim rested on reading the code, not on a probe. It was wrong.

**Why the guard is right, and too wide for this one question (reasoned).**
- [Compiler §4.8](../reference/compiler.md#48-negatives-fold-with-an-edge-positives-through-entries), first bullet: "code run by the compiler records nothing for the questions it asks". A function evaluated at a constant set may ask about the set's members (`isa`, a lookup, `applicable`), and no edge would record the answer. So the guard must stay for arbitrary code.
- `_declared_fields` asks only about the set's declaration. [Compiler §4.1](../reference/compiler.md#41-sets): the contract "never changes after the declaration"; "the compiler reads it without an edge". The declared fields are part of the contract.
- The compiler cannot tell the two kinds of code apart. Narrowing the guard to code marked `:foldable` trusts a mark (`@assume_effects`), the trust the design avoids elsewhere. The same objection the review of rule 15's scope raised against exempting a generator by its property.
- **So the compiler answers the declaration's question itself.** It already does, at a value typed by a set: `declared_field_type` (`abstractinterpretation.jl:365`), read by `declared_operation_result` for `getproperty` at a constant name. What is missing is a form the box's methods can call.

**Proposal.**
- **A builtin, the set's `fieldtype`:** `Core.declared_fieldtype(X, name)`, the declared type of the field at the trait instance `X` or `nothing`; and the `@const` flag, and the names. Its tfunc folds at a constant `X` and a constant name, from the `TypeName`'s declared fields and the supertraits' instances (§4.1). At a name not constant it gives the union of the declared types, as `fieldtype_tfunc` does for a struct. Consistent, effect free, no edge.
- The box's `getproperty` and `setproperty!` call it in place of `_field_type_at`. The generator goes. Plain code pays nothing: no plain call reaches the builtin.
- **What the rule lets the compiler do less:** a box's field read at a constant name costs the held object's read and its assertion, with no generator expanded per trait instance.
- **Not the same as the end state, and not in its place.** The review of rule 15's scope (finding 8) proposes a declared field's *write* as the field's operation, compiled per name (`ode_cb`'s lost constant). That changes what a build compiles. The builtin changes only how the box reads its table. Both may be built; the builtin first, since it removes a generator from the library's machinery.
- **When:** with FT-4's compiler work (C-173's hook), not before. FT-2 lists the generator as code of a package that is not the checked module's (the owner rule), and refuses nothing for it. ODECore is not blocked. The cost meanwhile: two of ODECore's 37 "rests on" lines (`report-odecore-r4.txt`).

**What the design's text should say.**
- Rule 7, last bullet but one: "A generated function at an open value is refused in the module's own code, and listed elsewhere. The library reads a trait's declared fields through the compiler (`Core.declared_fieldtype`, the set's `fieldtype`), not by a generator."
- [Compiler §4.8](../reference/compiler.md#48-negatives-fold-with-an-edge-positives-through-entries), first bullet, one sentence added: "A question about a set's declaration (its contract, its declared fields) is no question about its members: the compiler answers it at a constant set, without an edge (§4.1)."
- [Compiler §4.1](../reference/compiler.md#41-sets): the builtin, beside "the declared fields, with their types and whether read-only".
- T-173's "Specified" column: "The library reads a trait's declared fields through the compiler." Its "Implemented": as now.
- [Lessons](../design/lessons.md): a claim that the compiler folds a call needs a probe, not a reading of the code. The guard was three screens from the function cited.

### 2. Rule 7's own example passes: a raise on purpose (Major)

**What FT-2 found and built (verified,** `promotion.jl:637-638`; §5, probe 1).
- `+(x::T, y::T) where {T<:Number} = no_op_err("+", T)`. At a fresh stand-in under `Number`, `x + 1` promotes and reaches it: a call to `error`, which rule 15 lets pass as "a raise on purpose".
- FT-2 added a fault: in the module's own code, a call at an open value that only raises. The probe: `inc(x::T) where {T} = x isa Number ? x + 1 : 0` now gives the fault `+(::Opaque_100001_under_Number, ::Int64) only raises at the open value`.

**The criterion is a list, and the list misses (verified,** §5, probe 2).
- FT-2 excludes `throw`, `error`, `rethrow`, `Base.throw_boundserror`, `Base.throw_checksize_error`, `Core.throw_methoderror`, any function whose name starts with `throw`, and the module's own callees (`standin.jl:980`, `:700-712`, `:925-930`).
- A raise on purpose by another name is a fault: `onpurpose(x::T) where {T} = Base.sametype_error((x,))` and `direct(x::T) where {T} = Base.no_op_err("+", typeof(x))` each give "only raises at the open value". Both raise at every type: at `Any` their result is `Union{}` too.
- The same objection the review of rule 15's scope made to a list of disguised tests (its item 13): a list misses the next form. Every plain package has such helpers.

**The criterion that separates them (verified,** probe 1).
- `+(::SN, ::Int)` at the stand-in under `Number`: `Union{}`. At `Tuple{Number, Int}`, the variable's bound: `Any`.
- `error("bad: ", x)` at `Opaque{1}`: `Union{}`. At `Any`: `Union{}`.
- **A call raises because of the stand-in where it only raises at the stand-in and may return at the variable's bound** (the generalized signature, `_generalize`, `standin.jl:791`). That is a "no method" in disguise: Base's fallback at an abstract type is Julia's way of saying a type lacks a method. A call that raises at the bound too raises on purpose.
- It is the test FT-2 already uses for a branch ("folds at the stand-in and not at the generalized signature", the decision row). One question, two forms.

**Where it belongs (reasoned).**
- In rule 7, not rule 15. Rule 7 defines "parametric": the code "calls nothing that needs a method at" the variable. A call that reaches only a fallback that raises *needs a method* in that sense. Rule 15 then needs no exception: "a raise on purpose stays fine" stays true, with "on purpose" defined once.
- **In the module's own code only,** as FT-2 built it. Below a call that may return, a disguised raise in Base's code is not seen: Base's frames are listed, not narrowed (the owner rule). That residue is rule 14's, and ends where Base declares its functions (rule 22): then `x + 1` at a `Number` that is no member of the numeric trait is a call outside `+`'s declarations (item 3's typed call), in the module's own frame.

**What the design's text should say.**
- Rule 7, the second sub-bullet: "or parametric: the method, checked with the variable as an opaque type that has no methods, calls nothing that needs a method at it. **A call needs one where no method takes it, or where it only raises at the stand-in and may return at the variable's bound: Base's `+(::T, ::T) where {T <: Number}` raises `no_op_err` for a type that has no `+`. A call that raises at the bound too raises on purpose.**"
- Rule 7, the narrowing bullet, a closing sentence: "**What the check decides because of the stand-in's type** (a condition that folds, a call that only raises, at the stand-in and not at the bound) is the code relying on what the bound does not promise: a type test narrows; anything else is a fault in the module's own code, listed in code followed elsewhere."
- Rule 15, unchanged but for a pointer: "A path that raises an error on purpose stays fine (rule 7 says when a raise is on purpose)."
- Traits §14.1, the bullet "A variable is parametric": "in the module's own code, a call at an open value that only raises at the stand-in, and may return at the variable's bound".
- A deviation row while the built check keeps its list: "A raise is on purpose where it raises at the bound too. | The check excludes raises by name (`_RAISES`, names starting `throw`); a deliberate raise by another name at an open value is reported (`Base.sametype_error`)."

### 3. The existential is opened per use, not per value (Major)

**What FT-2 found and built (verified,** `debug-mix.log`; §5, probe 1).
- Inference types a value read from `Vector{Col3}` as `Col3`. `get3`'s declared result at `Col3` with `T` open is `Any`. `put3!(c1, get3(c2, 1))` passed: the closed check's split left the mismatched pair to `convert(::Type{A}, ::Any)`, a split's rest.
- FT-2's fault (`_outside_operation!`, `standin.jl:950`): an operation's call whose types lie in none of its declared signatures. The probe: `mix3!` and `same3!` (`c = t.cols[1]; put3!(c, get3(c, 1))`) both fail; `barrier3!`, which calls `_copy1!(c::Col3{T}) where {T} = put3!(c, get3(c, 1))`, passes.
- FT-2 calls the second a cost (T-174), and proposes that FT-4 open an existential in the compiler at each read of a place, typed per value.

**The "cost" is the rule other languages chose (reasoned; the sources are recollections, not checked against primary sources here).**
- **Java:** capture conversion (JLS §5.1.10) captures a wildcard afresh at each use of an expression. `List<?> l; l.add(l.get(0))` is refused. The documented remedy is a private generic helper, `<T> void h(List<T> l) { l.add(l.get(0)); }`: "wildcard capture and helper methods" in Java's tutorial.
- **Swift:** on `any Collection`, a member whose signature uses the associated type in an argument position is not callable (SE-0309). Passing the existential to a generic function opens it once (SE-0352). The same helper.
- **Julia:** a method at `Col3{T}` called at a value of `Col3` is the function barrier, the idiom every Julia user knows for type-unstable code. It also compiles the body per member, typed.
- **Scala and Haskell** open per value: a path-dependent type `c.T` for a stable identifier; a `case` on an existential constructor opens it for the branch. Both type the opened region as one unit.

**Why per-value opening is not the end state here (reasoned).**
- **The build compiles per call, not per value.** [Compiler §7.6](../reference/compiler.md#76-a-closed-build): a build compiles each call at its own argument types, a union split per call. In `put3!(c, get3(c, 1))` the first call's split joins its results over the members; the second splits `c` and the joined result again. The correlation between the two splits is lost: pattern B of the review of rule 15's scope (its finding 9, "lost correlations").
- So with members `Vector{Float64}` and `Vector{String}`, the build holds the arm `put3!(::Vector{Float64}, ::String)`, dead at run time, with a "no method" in Base's `convert` below it.
- **The two halves of the check would then disagree.** A check that opens per value passes `same3!`. The place's two seeds (`_place_seeds`) still meet in that arm, and rule 15's stand-in clause refuses the "no method" there (`_mismatched_standins`, `standin.jl:720`). Per-value opening needs both halves changed, and the build too.
- **Making the build keep the correlation means splitting once per value, over the region of its uses.** That is the function barrier, made by the compiler: code after each read compiled per member. It multiplies code by the members at every read of a place, at a cost to G-3 and G-4, and it is a change of what Julia compiles. The author writing the barrier gets the same code where it is wanted, and nowhere else.
- **Per-use opening needs nothing new.** Both of FT-2's mechanisms implement it already: the operation's declared signatures and the place's two seeds. The check agrees with the build (GT-16).
- **Its cost, measured:** 0 faults of this kind in TraitTables' `TableCore` (24 open variables at places) and in ODECore (`report-*-r4.txt`). The remedy is mechanical, and the message names it.

**The fault is wider than existentials (reasoned).**
- FT-2 applies it only where an argument is a trait with an open parameter (`standin.jl:956`). Its content is general: a call of a declared function is typed by its declarations. Rule 16 gives such a call its declared *result*. The same reading of its *arguments* is the other half of the modular checking of the design's §3: "a call of a declared function is typed by its declaration; inference need not enter the callee."
- So state it for every declared function (an operation, rule 5's declared functions, Base's once declared, rule 22): **each combination of the call's argument types, over its unions, lies within one of the function's declared signatures, else the call is a fault in the module's own code.** It needs no member: it holds at a trait with no member yet, as rule 16 does.
- It agrees with rule 10, which keeps every method within the declared signatures: a call outside them can find no method but the owner's undeclared ones.
- It is item 2's end state for Base's functions: once `+` is declared over a numeric trait, `x + 1` at a fresh stand-in under `Number` is a call outside the declaration, in the module's own frame.

**What the design's text should say.**
- Rule 7, the existential bullet, replaced: "**A trait's open parameter at a place** (`Table.cols::Vector{Column}` with `Column`'s cell type open) **is an existential, opened at each use:** two values read from the place, or two uses of one value, have types the code cannot know equal. So `push!(c1, cell(c2, 1))` and `push!(c, cell(c, 1))` both fail at `push!`'s declared signature. **A method at the trait with its parameter** (`f(c::Column{T}) where {T}`) **opens one value once**: Julia's function barrier, as Java's capture helper and Swift's opened existential. The check also reads the place at two members at fresh stand-ins, so that a call of an undeclared function that mixes two values meets the mismatched pair. Rules 6 and 8 ask it bounded or parametric."
- Rule 16, a second sentence: "**And its arguments are checked against its declarations:** a call whose argument types, member by member of their unions, lie in none of its declared signatures is a fault, whatever methods exist."
- Traits §14.1, the existential bullet: as rule 7, with the example of the barrier.
- **Retire T-174:** what it lists is the rule. Its row goes to the ledger with this review's reason.
- [Alternatives](../design/alternatives.md): per-value opening (Scala's, Haskell's), with the reason above: the build splits per call; keeping the correlation is the barrier made by the compiler, a cost per read; the check would disagree with itself and with the build.
- The decision row of 2026-12-09 that amended rule 7 ("fresh per opening", from the review of rule 15's scope, item 10) names this review as its replacement.

### 4. The bounded check samples free variables (Minor)

**FT-2's choice is right (reasoned).**
- `bounded` refuses (traits §7.3, §13). A sample at `Float64` passes more than the stand-in would: the probe's `addone(t::HasW, y::T) where {T} = w(t) + y + 1` passes `check_at_box` (§5, probe 1). Switching now would refuse methods in the demonstrators' `bounded` scopes before rule 16's vacuity, item 1's builtin and the remedies exist. FT-4 replaces the check: one switch, with its remedies.
- T-172 says so. §7.3's "What it certifies" ("a bounded method works, erased, for every member that will ever join") is qualified by T-172 for free variables. The review of G-6's claim found the same (its finding 1, P2).

**An inconsistency FT-2 did not list (verified,** §5, probe 1; `atbox.jl:347-361`).
- `reject(t::HasW) = error("not supported: ", t)` is a fault of the bounded check: "`error("not supported: ", t)` only throws". The check skips builtins only, and `error` is no builtin.
- [Traits §14](../reference/traits.md#14-concreteness-and-fully-typed-mode): "A raise written on purpose (`throw`, `error`) is no fault." So one call is a fault in §7.3 and none in §14.
- Item 2's criterion settles it at the box too. The generalized form of a box is a value typed by its trait: there `error(…, t)` only raises as well, and is on purpose; a call that reaches `iterate(::Dynamic{ColTable})` is a "no method", as now.

**Proposal.**
- Keep the sample until FT-4 (T-172).
- **A small count before FT-4,** minutes: the bounded check with `Opaque{k}` in place of the sample, reporting, over the demonstrators' `bounded` scopes. The methods it would newly refuse are FT-4's list of remedies, known before the switch.
- **What §7.3 should say once FT-4 lands:** the bounded check is the package check at the arguments at a trait; `bounded` is its mode there. "Where the instance is read": "a variable the signature leaves free, at an opaque stand-in (§14.1)". "A fault": "a call that only raises because of the box: where it may return at a value known by the trait. A raise written on purpose raises there too, and is no fault."
- Until then, a deviation row for the second: "A raise on purpose at the box is no fault. | `bounded` refuses `error(…, t)` at a box." Or fold it into T-172's text.

### 5. Fresh stand-ins, and the check's entries, are evaluated (Major)

**What FT-2 found (verified,** `standin.jl:51-60`, `:461-485`; `toplevel.c:780`, `module.c:934`).
- `opaque_under(S, k)` evaluates `mutable struct … <: S end` into `TraitWorld.StandIns`. While another package precompiles, `StandIns` is closed: "Evaluation into the closed module … breaks incremental compilation". FT-4 needs the check at the package's module end, inside its precompile.
- **FT-2 did not list the larger part:** `_make_entry` evaluates a *method* into `StandIns` for every check with a place (`entry_N`, which pushes the seeds into a global sink and calls the method). The same guard refuses it. Had it been allowed, a method defined while `P` precompiles is the kind of definition `P`'s image keeps.

**The proposal's direction is right; it is half the fix (reasoned).**
- **A fresh type needs no evaluation, and may need no new runtime call.** `struct` lowers to Core's builtins `_structtype`, `_setsuper!` and `_typebody!` (`builtins.c:2169`), then a binding. The closed-module guards sit in top-level evaluation and in creating a global, not in the builtins. So the library can make an unbound `mutable struct <: S` and set its bit. To verify with a probe; a `jl_new_standin(S)` in the runtime is the fallback.
- **The entry should not be code.** It exists so that the closed check counts the seeds as members by use. That is an assumption of the check, and belongs in its input: the members the check assumes at each place, passed to `closed_check` beside `keep`. Rust's archetypes and Swift's opened types are not items of the crate or the module.
- **The principle: the check leaves nothing in the world.** No binding, no method, no world advanced, nothing in the checked package's image. It is a judgment about code, not a definition.
- **A risk to verify (reasoned only):** the check infers the package's methods at stand-in signatures, under its own owner token (`keep`). Code instances with an owner token other than `nothing` can be saved in an image (external interpreters' caches are). If the check's are, the package's image holds code at stand-ins, and the stand-in types with it: a cost to G-3 and G-4, unseen.

**Proposal.**
- T-175's "Specified": "The check makes its stand-ins and assumes its members without a definition: nothing it makes reaches the world or the checked package's image." "Implemented": `opaque_under` and `_make_entry` evaluate into `StandIns`, which fails while another package is precompiled.
- **A gate for FT-4:** a small package that runs the package check at its module end precompiles, and its image holds no type with the stand-in bit, no method of `StandIns` and no code instance at a stand-in.
- The numbering of fresh stand-ins from a global counter (`_NEXT_STANDIN`) puts numbers into messages that depend on the order of checks. The fix-it maps them back already (`propose_declaration`); the report should too.

## 3. What to record where (the main session decides)

- **The design, rule 7:** item 2's "needs a method" and the sentence on what the check decides because of the stand-in; item 3's existential bullet; item 1's generated-function bullet.
- **The design, rule 16:** item 3's arguments against the declarations. Rule 15: the pointer of item 2.
- **Traits §14.1:** items 2 and 3. **§7.3:** item 4's two sentences, for FT-4. **§7.9:** no change; item 1's builtin is how a declared field read at a box is typed, which §7.9 already states.
- **Compiler §4.1, §4.8:** item 1's builtin and sentence.
- **Deviations:** T-173 and T-175 rewritten; T-174 retired; a row for item 2's list of raises; a row (or T-172's text) for item 4's raise at the box.
- **Alternatives:** per-value opening (item 3); narrowing §4.8's guard for `:foldable` code (item 1).
- **Lessons:** item 1's: a claim of folding needs a probe.
- **The decision log:** a row marked mine, naming this review, that replaces the "fresh per opening" amendment of rule 7.
- **FT-4's work:** the builtin (with C-173); the criterion of item 2 in `_own_raises` and the walk; the typed call for every declared function; the check without entries; the image gate; the count of item 4.

## 4. The alternatives, weighed

| Item | Alternative | Verdict |
|---|---|---|
| 1 | Narrow §4.8's guard to `:foldable` code | rejected: trusts a mark; the guard's reason holds for code that asks about members |
| 1 | Exempt the library's generators as the trusted base | rejected: the library is checked as any package; the box's home is Core |
| 1 | The compiler types a box's `x.f` by name, and nothing else | not enough alone: the box's own instance at a name not constant still scans a table typed at run time |
| 1 | A builtin, the set's `fieldtype` | **recommended** |
| 2 | A longer list of raises on purpose | rejected: misses the next helper |
| 2 | Only raises at the stand-in and may return at the bound | **recommended**; one question with rule 7's branches |
| 3 | Per-value opening in the check only | rejected: the stand-in clause refuses what it passes; the build keeps the dead arm |
| 3 | Per-value opening in the compiler and the build | rejected now: the barrier made by the compiler at every read; record it |
| 3 | Per-use opening, the barrier written by the author | **recommended**: Java's and Swift's rule, Julia's idiom, no new mechanism |
| 5 | A runtime call for a fresh type only | half: the entries are evaluated methods too |
| 5 | Types without a binding; the members as the check's input | **recommended** |

## 5. The probes

Run from the workspace root on a compute node, the script on standard input (a node's `/tmp` is its own):
`tools-local/onnode.sh -c 4 -t 0:20:00 -- bash -c "export JULIA_DEPOT_PATH=\$PWD/wt/ft3-depot:\$PWD/.julia-depot: JULIA_PKG_OFFLINE=true; wt/ft3-julia/julia --startup-file=no --project=experiments/implementation/ft2/env-tables -" < probe.jl`. Build: julia `ft2` 579db69f00, TraitWorld `ft2` 01be0c8; node csp14c01; one run each.

### 5.1 Probe 1: items 2, 3 and 4

```julia
using TraitWorld
const TW = TraitWorld
SN = TW.opaque_under(Number, 900001)
Base.return_types(+, (SN, Int))                       # at the stand-in
Base.infer_return_type(+, Tuple{Number, Int})         # at the bound
f_err(x) = error("bad: ", x)
Base.return_types(f_err, (TW.Opaque{1},)); Base.return_types(f_err, (Any,))
module R
using TraitWorld
@trait_module bounded = false
inc(x::T) where {T} = x isa Number ? x + 1 : 0
bad(x::T) where {T} = (x === nothing && error("no value"); 1)
helper(x) = throw(ArgumentError("never at any type"))
uses(x::T) where {T} = helper(x)
end
# TW.check_method(only(methods(f))) for R.inc, R.bad, R.uses
module G
using TraitWorld
@trait_module bounded = false
@trait Col3{T} begin
    T = eltype(Self)
    n3(c::Col3)::Int
    get3(c::Col3{T}, i::Int)::T
    put3!(c::Col3{T}, x::T)::Nothing
end
@implement Col3{T} Vector{T} where {T} begin
    n3(c) = length(c)
    get3(c, i) = c[i]
    put3!(c, x) = (push!(c, x); nothing)
end
struct Tab3
    cols::Vector{Col3}
end
mix3!(t::Tab3) = put3!(t.cols[1], get3(t.cols[2], 1))
same3!(t::Tab3) = (c = t.cols[1]; put3!(c, get3(c, 1)))
_copy1!(c::Col3{T}) where {T} = put3!(c, get3(c, 1))
barrier3!(t::Tab3) = _copy1!(t.cols[1])
end
# TW.check_method(only(methods(f))) for G.mix3!, G.same3!, G.barrier3!
module B
using TraitWorld
@trait HasW begin
    w(x::HasW)::Float64
end
reject(t::HasW) = error("not supported: ", t)
addone(t::HasW, y::T) where {T} = w(t) + y + 1
end
# TW.check_at_box(only(methods(f))) for B.reject, B.addone
```

Output (faults' texts cut at 160 characters):

```
stand-in under Number: TraitWorld.StandIns.Opaque_900001_under_Number
 +(::SN, ::Int) at the stand-in: Any[Union{}]
 +(::T, ::Int) where T<:Number (generalized): Any
 error(::String, ::Opaque{1}): Any[Union{}] generalized: Any[Union{}]
inc: faults [(:throws, "+(::Opaque_100001_under_Number, ::Int64) only raises at the open value, in inc (stdin:17)")] narrowed ["isa(Opaque{1}, Number) at inc (stdin:17) → Opaque_100001_under_Number: 1 fault"]
bad: faults Tuple{Symbol, String}[] narrowed ["x === nothing at bad (stdin:18) → Nothing: 0 faults"]
uses: faults Tuple{Symbol, String}[] narrowed String[]
mix3!: faults [(:existential, "put3!(::Col3, ::Any) lies in no declared signature of the operation `put3!`: its values may come from two values of a trait with an open parameter, each of a ty")]
same3!: faults [(:existential, "put3!(::Col3, ::Any) lies in no declared signature of the operation `put3!`: its values may come from two values of a trait with an open parameter, each of a ty")]
barrier3!: faults Tuple{Symbol, String}[]
reject: TraitWorld.BoxFault[TraitWorld.BoxFault(:throws, "error(\"not supported: \", t) only throws", reject(t::Main.B.HasW) @ Main.B stdin:59, 59, error)]
addone: TraitWorld.BoxFault[]
```

### 5.2 Probe 2: deliberate raises of Base by other names (item 2)

```julia
using TraitWorld
const TW = TraitWorld
module R2
using TraitWorld
@trait_module bounded = false
onpurpose(x::T) where {T} = Base.sametype_error((x,))
direct(x::T) where {T} = Base.no_op_err("+", typeof(x))
end
# TW.check_method(only(methods(f))) for R2.onpurpose, R2.direct; their results at Any
```

Output:

```
onpurpose: faults [(:throws, "sametype_error(::Tuple{Opaque{1}}) only raises at the open value, in onpurpose (stdin:6)")]
direct: faults [(:throws, "no_op_err(::String, ::Type{Opaque{1}}) only raises at the open value, in direct (stdin:7)")]
generalized: Any[Union{}] Any[Union{}]
```
