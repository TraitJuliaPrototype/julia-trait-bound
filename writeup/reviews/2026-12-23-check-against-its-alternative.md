# The check at the bound against its alternative: two tests

**The question.** Is reading each public entry once at a hidden stand-in, with a promise for every member, the right architecture? The alternative: declared signatures, and each entry built (0 dynamic calls) at each member where the membership is declared.

**Status:** a report for the main session, 2026-12-23. **Marks:** *verified* names a log, *read*, *reasoned*. Logs are in `experiments/implementation/arch/` (branch `arch`), where the README has the criteria, committed before the first run (d2d159f0), and every table.
**Builds:** julia 21a661647d, TraitWorld 014af5b; in a session; one run each. IDs E-935 to E-938.

## 1. The answer

- **Test A is against the check at the bound, by both of its thresholds.** Of the 47 public methods of `Statistics`, 1 passes as written, 1 passes with signatures alone, and 27 need another shape or would lose element types their tests use.
- **Test B is not decided by its thresholds.** The engine alone catches 18 of 80 rows (22 %; the threshold is a third). The alternative and the program together catch 55 (69 %; the threshold is nine in ten).
- **What the engine alone catches comes mostly from its rules, not from its stand-in** (added after the first run, so a hypothesis with evidence, not a test passed). The same engine, reading at members, catches 10 of the 15 rows that only the engine catches.
- **My judgement: not the gate; a lint beside a check at members.** The rule "fully typed means: holds at the bound" should not be what a package must pass. §4 says what to keep, §5 what would change this.

## 2. Test A: a package written without knowledge of the engine

| Criterion | Threshold | Result |
|---|---|---|
| A1: methods that need a change of the API or of the code's shape, the surface set aside | against if 12 or more of 47 | **27**: against |
| A2: methods that pass with signatures alone | against if 23 or fewer | **1**; with the surface set aside 13: against |
| Saturation (no threshold) | | 35 functions of Base undeclared that the two cores did not need; the cores needed 5 and 13 |

*Verified* for the counts of passes and functions (`logs/stat-asis.log`, `stat-sigs.log`, `saturation.log`); the classes are *read* (`statclasses.txt`).

- **19 of the 27 are the elements.** `mean([1, missing])`, `cor(Any[1, 2], Any[1, 2])` and `mean(v for v in x)` are in the package's tests. A bound at the element refuses each, also where `Missing` itself is a member: its result type is another,
  so `Union{Missing, Float64}` is no member at one instance (*verified*, `logs/stat-probes3.log`). An author would not accept that. This is the bound's cost, not the engine's defect, and it is what A1 rests on: without it 8 are (d).
- **8 are the code's shape,** 7 of them a broadcast. An author would accept a loop, with reluctance (*reasoned*).
- **The surface is not near its end.** `v[1]` at a `Vector{T}`, `x / 1`, `sum`, `extrema`, `sort!`, `first` at a range: each has no declaration. With the narrowest bounds an author would try (`FloatLike`, `Vector{T}`), 2 of 47 pass (*verified*, `logs/stat-narrow.log`).
- **The messages do not lead.** Of the first messages of 46 methods none says which bound or result to write; 35 name the right line, 11 another line or cause (*read*).
- **For the design:** code written to a trait passes. A mean in another shape passes at `FloatLike`, by position and by iteration, and at a trait of the author's own (*verified*, `logs/stat-probes2.log`, `stat-probes3.log`). The check suits new code written to bounds; it does not suit code that exists.
- **The other side, at the same file unchanged:** the closed check at `Float64` is clean for 43 of 47, at `Int` for 36 of 38 (*verified*, `logs/statalt-instances.log`). Three of its four faults are a real error of `Statistics`: `varm` with an array of means raises for a range and at its default `dims`.
  The engine lists the range's case too, as one fault among many that are not errors.
- **It is numeric and small.** It has no state, strings, I/O or package underneath. Its authors promise more element types than most packages do. I would expect glue code to do better (*reasoned*).

## 3. Test B: who catches an error

60 rows sampled from the 72 of the engine's corpus that a real package could hold, the 9 composing patterns, and 12 failures of a kind the ecosystem has had; one row excluded. First run / with three broken twins corrected (`logs/table-first.log`, `logs/table-twins.log`, *verified*):

| of 80 | first run | corrected | threshold |
|---|---|---|---|
| F1: the engine alone | 18 (22 %) | 15 (19 %) | for: a third |
| F2: only the engine reaches an owner at a repair line | 25 (31 %) | 22 (28 %) | for: a third |
| strict members or the program catches | 55 (69 %) | 58 (72 %) | against: 90 %, |
| of those, at a line their author can act on | 27 (49 %) | 30 (52 %) | and 90 % of these |

- **When.** Before any program exists the engine catches 49, the alternative 28 at declared members, 50 if the author also tries a battery of ordinary types. That is the engine's real lead: earlier, and at the line (43 rows, against 21 and 41).
- **Near the threshold.** F2 is over a third on the corpus alone (21 of 59), and in the sensitivity count (39 %). It is 2 of 12 on the ecosystem's rows. So F2 depends on whose rows are asked.
- **The engine refuses 25 rows as written and repaired alike.** For most of the ecosystem's rows (8 of 12) it says "no" to the wrong code and to the right code.
- **The promise did not hold where two packages compose.** In C5, C6 and O8 a second package adds a method, and a generic entry then raises or changes its result. Every entry of every module passes, also when all are read again at the end (*verified*, `logs/rows-recheck.log`). The program's build catches all three.
  - A rule outside the engine covers two: the ambiguity warning at the membership (C5), rule 5, a declared result for a function that others extend (C6, with the engine off only) (*verified*, `logs/warned-on.log`, `warned-off.log`).

**Added later, where the engine's lead comes from** (*verified*, `logs/table-twins.log`):

| what is set against the engine at stand-ins | rows only the stand-in reading catches |
|---|---|
| strict members (closed check) and the program | 15 |
| the same, the members read by the engine's own rules too | 5 |
| the same, and the library's present check (it reads at an opaque type already) | 1 |
| the same, with the battery | 0 |

- The rules that matter: one arm of a union split has no method, a field that does not exist, a keyword that does not exist. They need no stand-in.
- The present check is a stand-in reading of its own, small and known to accept wrong rows. So the idea of reading at the bound earns 4 rows here; the engine's size, against the present check, earns none that its rules at members do not.

**How the rows lean.** For the engine: three in four are its own corpus, mostly at variables without a bound, where the alternative has no declared member to build. For the program: each reaches its error by construction, so its column is an upper bound. Against the engine: two of its known misses are in the sample; and
a repaired twin mends one program, while the engine may rightly go on refusing the generic code.

## 4. Judgement

**The right architecture for a gate: no, on this evidence.** A gate must let ordinary right code pass. This one passes 1 method of 47 of a standard library, refuses 25 repaired rows of 80, and its "pass" did not survive a second package. **The value is real, but it is a lint's:** early, at the right line, for authors who write to a trait.

**What a combination keeps:**
1. **The gate: each entry built at each declared member,** its declared result compared, by the closed check with the engine's raise rules added (a split's arm, a missing field, a missing keyword). This is the largest gain per line I found: 28 rows become 38 strictly, before any program (the two checks together).
2. **A battery for variables without a trait,** run in the package's tests, not declared: 50 rows, 63 with the engine's rules. It is cheap and says plainly what it tried.
3. **The reading at a stand-in, asked for by the author at an entry** ("this holds for every member"), where the code is written to traits. A refusal is an error only there. The present check may be enough for the rest.
4. **Rule 5 kept with the engine on,** and the ambiguity report an error under enforcement: they cover composing failures that neither check sees.

**Is it decidable now?** The gate, yes, in my view: A1 and A2 are not near their thresholds. Whether the promise at a stand-in is worth the engine's size as an opt-in is not: Test B sits between its thresholds.

## 5. What would change my mind

- A second package written without knowledge of the engine, of glue code (strings, dictionaries, structs, I/O), where half pass with signatures alone.
- `Statistics` again with some 40 declarations added: if (b) with (a), 15 methods, then pass, the surface is the matter for those; the 27 stay.
- A way to bound an element that lets `Union{Missing, T}` and `Any` in at a declared result. It would take 19 methods out of (d).
- Real errors, from the issue lists of packages, that appear only at a member nobody had declared. The rows here hold few, and I wrote or sampled all of them.
- For the other side: if building at members, with the engine's rules, floods an author with faults inside Base on a real package. I ran it on small rows only.

## 6. Not checked

- The classes, of the rows and of the 47 methods, are one reader's. A second reader should do 10 of the 27.
- No precompiled package, no enforce mode in the runs, no cost in time. How large the change to the closed check for the raise rules is: not estimated.
- The union in §4 (1, 2) was counted from rows, not built as one check. Why `y === nothing` does not narrow at a stand-in was not followed.
- `Statistics`' own test suite was not run on the changed copies: a pass here says nothing about their behaviour.

## Findings

- 583. The engine passes a generic entry whose call a later package's method makes ambiguous (O8, C5) or gives another result (C6), and passes it again when read after that package. The promise "for members not yet written" does not cover methods not yet written. `logs/rows-recheck.log`
- 584. With the engine on, rule 5 (a declared result for a function others can extend) is not enforced; with it off it is. `logs/warned-on.log`, `logs/warned-off.log` (C6)
- 585. `x === nothing` and `x isa Nothing` do not narrow `Union{Nothing, T}` at a stand-in, so the idiom `y = iterate(c); y === nothing && …; v, s = y` is refused. `logs/faults-probes.log` (p1 to p3), `faults-probes2.log` (q1 to q3)
- 586. A union of more than 4 concrete types in a signature is refused where each part holds: `middle(::Union{…11})`. `logs/faults-asis.log` (788), `logs/stat-probes.log` (p7, p8)
- 587. `v[1]` at a `Vector{T}` is undeclared, and so is `a / n` with an `Int` at `FloatLike`; most numeric code needs both. `logs/faults-probes.log` (p5, p9, p13)
- 588. A type parameter only in `Callable`'s result, `f(g::Callable{Tuple{T}, R}, x::T)::R`, is accepted at the definition and raises `UndefVarError` at the call. `logs/stat-probes3.log`
- 589. The closed check reports neither a field that does not exist, nor an arm of a union split without a method, nor a condition that may be `missing`; a program that always raises there is "fully typed". `logs/table-twins.log` (k5, e7a2, y1)
- 590. `Statistics` (not ours): `varm` with an array of means raises for a range and at the default `dims`; `quantile!` of a matrix ignores `beta`. `logs/errors-vanilla.log`

## Addendum (2026-12-23, the main session)

- **O8 and C5 are reported.** The probe `warned.jl` defined every module of a row inside one enclosing module, which the library reads as one package, and rule 17 speaks of two. Defined as modules of their own, on the same build, the report names both methods and the method to write, with the engine on and off. So §3's "a rule outside the engine covers two" is three with rule 5, and finding 583 is corrected in the findings list.
- **The surface.** Rules 21 to 23 and 26 give a fully typed module `TraitBase` in place of Base. Test A ran against Base with that surface unfinished, and it counts the element types that rule 20 leaves to a plain layer. Without those 19, A1 is 8 of 47, under its threshold.
- **The user's rule** that fully typed is a property of the package rules out a build at each declared member as its definition. The findings are in the list as 583 to 590 and 609.
