# The check at the bound on ported code

**Status:** report, 2026-12-23, for the user's decision on the check.
- **Tested:** real code ported on rule 20's path (a trait package, and a plain package that keeps the old API), with the bounds check's engine asked after every round. Three pieces: containers (E-944), the TOML printer (E-945), `Statistics`' core (E-946).
- **Builds:** julia 09a15b530a, TraitWorld 0624bcd. Code, logs, criteria and all numbers: experiments, branch `arch2`, `implementation/arch2/README.md`. Logs are named from its `logs/`.
- **The two checks.** *At the bound:* the engine reads each public entry once at a hidden stand-in and promises for every member. *At members:* each entry is built and checked at each declared member.
- The criteria were committed before the first run and are unchanged. Marks: *verified* (a log), *read*, *reasoned*.

## 1. The answer

- **By the criteria: against the check at the bound,** in two pieces of three; the third is undecided.
- **Is it practical?** With the surface of Base completed, an author gets there: 25 of 25, 17 of 17 and 21 of 24 methods pass after 5 to 7 rounds. But most of what the check says beyond missing declarations is false, and the way to a pass is to write worse code. In that sense it is not practical today.
- **Without the completed surface it is not practical at all for generic code:** 12 of 34, 24 of 29 and 32 of 45 readings.
- **What speaks for it is real too:** it is the only one of the two whose verdict is a property of the package, and it costs a quarter of the present check on `ODECore`.
- **My recommendation (§6):** not the gate as it stands; a warning. The gate is a check at declared members, the box among them. Repair six causes at their rules, then repeat this test on the same sources.

## 2. Against the thresholds

| | Threshold | Containers | TOML | `Statistics` |
|---|---|---|---|---|
| P, methods that pass at the end | for: ≥ 80 %; against: < 50 % | 100 % | 100 % | 87.5 % |
| R + W: real errors, and rewrites an author would like | | 5 + 0 | 7 + 0 | 36 + 0 |
| X + F: false refusals, and rewrites only for the check | for: < R + W; against: ≥ 2 (R + W) | **66** | **16** | **51** |
| the same by causes: R; X + F | no threshold | 2; 5 | 1; 3 | 4; 7 |
| **The piece** | | **against** | **against**, by two items | **undecided** |

*Verified* for the passes (`check-*-end.log`, `check-stats-r7.log`); the classes are *read* (`<piece>/items.tsv`), by one reader.

- **"At least one real error that only this check finds":** yes, and all of them are missing bounds (`one(V)`, `Float64(x)`, `total / count`, `step`). No error at a type the piece means to take was found by it alone.
- **They are not empty.** A `FloatLike` whose `/` takes its own type only makes round 1's `mean` raise (*verified*, `member-1.log`). At `Float64` and the integers, the members a check would build, nothing is wrong.
- **The two errors at a type that was meant** are one mistake: a function that a *box* cannot take. The check at members finds both if it builds the box, and neither if it does not (*verified*). The originals' tests find neither.
- **The untouched files say it most plainly** (*verified*, `check-asis-*.log`, `members-asis2-*.log`): at the bound 16 of 104, 13 of 41 and 1 of 125 readings pass; at the members their tests use, today's closed check finds 248 of 252, 44 of 91 and 444 of 471 instances clean.
- **No rewrite made better code.** `W` is 0 in all three.

## 3. What the check made of the code

- **The speed of `mean` and `var` fell by about 18 times** in the trait layer (0.094 to 1.7 ms at 10^6 `Float64`; *verified*, `speed-stats.log`, `speed1-r1.log`). The first version, `sum(asfloat, A)`, had the original's speed. Its shape is what the check refuses: a function of the module's handed to `sum`.
- **What one gives up:** functions handed to `any`, `sum`, `findfirst`, `sort!`; pairs taken apart; own `iterate` and `copy`; a declared result that is an own struct. These are ordinary Julia.
- **The other pieces:** the counter as fast as the original, TOML faster, the heap 3 times slower with `compiled_for` and 25 times at the box (README).

## 4. The surface of Base: finite work, or an open end?

- **An open end, on this evidence.** Containers' end state needs 23 rows, TOML 1, `Statistics` 15, of which 9 are new (*verified*, `needed-*.log`). TOML is almost all concrete, so there is one test of reuse only, and it did not converge.
- **Base breaks five of the rows a port wants,** when run: `setindex!`, `push!`, `string`, `>`, `in` (*verified*, `breaks-1.log`). Three could not be stated soundly at all (`step`, `map`, `collect`), and nor can access by position.
- Each such row needs a narrower bound, or a function of the surface's own.

## 5. The two checks side by side

**Precompile, in seconds.** Bold rows are what an author would wait for. The rows at members are **estimates**: a measured plain precompile, plus measured times at the instances a program or the tests use. The ports are loaded in a session, not precompiled.

| | `ODECore` | `TableCore` | containers | TOML | `Statistics` |
|---|---|---|---|---|---|
| Plain | 6.5 | 3.0 to 3.6 | 3.4 | 3.7 | 4.7 |
| The present check | 68 | 13 | 22 | 17 | 17 |
| **At the bound (the engine)** | **17 to 18** | **4.7** | **5.5** | **6.5** | **6.4** |
| **At members: built, the engine's rules read there** *(estimate)* | **23 to 24** | **8** | **9** | **9** | **9** |
| At members: built, today's closed check as well *(estimate)* | 97 | 22 | 22 | 53 | 14 |

- **The check at members is affordable only by the engine's reading.** With today's closed check it costs more than the present check on `ODECore`, `TableCore` and TOML, about the same on containers, less on `Statistics`.
- The cost at members grows with the members built; that at the bound does not (*reasoned*).

**The code: the engine's file, 3,846 lines.**

| | lines | how known |
|---|---|---|
| Only the check at the bound needs it | 1,121 | by reading: its work is only on a type that holds a stand-in |
| Both, in one definition with branches for a stand-in | 740 | by reading |
| The check at members needs it too | 1,326 | by reading |
| Verdicts and obligations kept across images | 659 | by reading; whether the check at members needs them is not known |
| *Measured beside it:* definitions no line of which runs at members | 42 at the bound only, 250 in no run | line coverage, 87 programs; it overstates the need at members (README) |

- **So the check at members saves an estimated 1,100 to 1,800 lines,** not most of the engine. Size alone does not decide.

**What each gives.**

| | At the bound | At members |
|---|---|---|
| Another package adds a member | verdict unchanged, in ten of ten steps (*verified*, `added-on2.log`) | the new instance is unchecked until someone builds it (*reasoned*) |
| False refusals on the ports' final trait layers | none left, after the rewriting | none at 441 instances of the same code; 101 of 101 clean already at `Statistics`' first round |
| A missing bound | found | found when a member lacks it, by whoever builds that member |
| A trait with no member yet | checked | nothing to build |

## 6. Judgement and recommendation

- **"Fully typed is a property of the package" is only what a reading at the bound can promise.** A check at members says "fully typed at these members". If the gate is at members, the claim must say so. This is the choice to make; the numbers do not make it.
- **The false refusals are mostly not in that idea.** Of eleven causes, six look like small repairs at one rule (*reasoned* from reading, each cause with a control): `convert` to a declared result; an own method of Base's function; access by position; the library's box check; an own trait at a box past four members; a `Callable`'s result.
  Two need something new: a function handed to Base's code (a rule: read it at the `Callable`'s signature), and an intersection at its box (the compiler). Of two the size is open; one is the surface's.
- **The most harmful is the function handed on.** It cost the speed, and no small repair removes it.

**Recommendation:**
1. **The gate now: each entry built at each declared member and at the trait's box,** read by the engine's rules about raises and calls left to dispatch, not by today's closed check.
2. **The reading at the bound stays, as a warning.** It must not refuse a package.
3. **One stage for the six small repairs, and a design of the rule for functions handed on.** Then this test again, from the first round's sources. By arithmetic on the items, no experiment, the six repairs leave 9, 3 and 39 false items against 5, 7 and 36: one piece for, two undecided.
4. **If that repetition is "for", make it the gate;** the property the design wants is then there. If not, drop the promise at the bound and its 1,121 lines.

**The first test** (`2026-12-23-check-against-its-alternative.md`) said: a lint beside a check at members; 1 of 47 methods of `Statistics` as it stands. This one agrees on the order of the two and is milder on the check: code written to traits, with a surface, does pass.

**Rules that would change with the recommendation:** 9 (checked at its signature: a warning there, the gate at members), 15 (who answers for a "no method": the owner of the membership that brings it), 16 (a trait with no member needs one to test at, or stays a warning), 18 (the claim names the members built), 19 (the second net builds a checked package's entries at a new member). Rule 21 with the surface's rows stays.

## 7. What would show this wrong

- After the six repairs, X + F below R + W in two pieces from the first round's sources, with `mean` at the original's speed: then the check at the bound is the gate.
- A further generic piece that needs few new rows (a quarter, say, against 9 of 15 here): the surface is finite.
- Errors from packages' issue lists at a member nobody had declared, of a kind that is no missing bound: the check at the bound is worth more than I say.
- For the other side: an author flooded with faults at members inside Base, or a cost at *all* declared members far above the 24 s estimated for `ODECore`.

## 8. Not checked

- The classes are one reader's, and I wrote the ports, the surface and the classes. TOML's outcome turns on two items of 23.
- No package with state, I/O or tasks; no broadcast in the pieces; the constructor rows of `Dict` and `NamedTuple` not tested against Base.
- The check at members was read on the ports' members and two demonstrators' programs, not at all declared members, and never run as a precompile.
- The repairs are not built; their sizes are judged from the code.
- **Recommendation 1 needs a selection of the engine's rules, which is not built.** Read at members, all of them say "not yet" at 400 of the 1,214 instances that the closed check finds clean; those about raises and dispatch alone, at 48 (*verified*, `agree-1.log`). Which of the 48 are right is not checked.

## 9. Findings, as text for the list

| ID | Finding |
|---|---|
| 600 | The check at the bound on three ported pieces: against in two (X + F 66 against R + W 5; 16 against 7), undecided in one (51 against 36); P 100, 100, 87.5 % with the surface completed. This report. |
| 601 | False refusal: a declared result `W{T}` that is a struct of the module's own (or `Pair`): the lowered `convert(W{T}, x)` counts as code given to a declared function. `controls-1.log`. |
| 602 | False refusals: an own method of Base's `iterate` or `copy` at an own type with a variable (ownership is read from the function's module), and a pair or tuple taken by position. `controls-1.log`. |
| 603 | The library's own box check of a `Callable` counts as another owner's undeclared function: a function handed to a `Callable` parameter is refused, and the forwarders made for boxes are refused at the module's end (5 of 18 methods of `TraitHeaps` that `check_bounds` passes). `controls-1.log`, `said-containers-end.log`. |
| 604 | False refusal: the module's own trait at a box is refused from the fifth member on; with the trait in another module it passes. `controls2-1.log`. |
| 605 | False refusal: two arguments tied by an associated type, one in a box of `Iterable`, find no method if the trait has a supertrait. The cause is open. `controls3-1.log`. |
| 606 | False refusals: a `Callable`'s result that is a variable, and a declared result that is a trait read as each member. A function given to Base's `sum` or `any` needs a rule of its own. `controls-1.log`, `items.tsv`. |
| 607 | The surface: Base breaks declared rows of `setindex!`, `push!`, `string`, `>`, `in` (`breaks-1.log`); BaseTraits' `oftype` gives a `Float64` at a box, so `total / oftype(total, n)` raises there (`over-1.log`); the check of one row, `iterate(::AbstractDict)`, does not return; a `Union{}`-typed field raises in inference in plain code beside a row, cause unknown (`instances-toml-r*.log`). |

## Addendum, 2026-12-23, the main session

- **Checked:** the classes' counts against the three `items.tsv` (66, 16, 51 false; 5, 7, 36 real), the passes, the controls of causes 1 to 8, the speed of `mean`, the precompile times. They are as stated. The classes themselves and the split of the engine's lines were not judged again.
- **To read with it:** 28 of the 34 missing bounds of `Statistics` are one cause (`total / count`), so by items that piece looks better for the check than by causes (4 against 7).
- **Recommendation 1 is not taken as it stands.** A gate at declared members contradicts what the user said of the property: "In general fully typed should be a property of the package. It shouldn't change because another fully typed package adds a member." The main session proposes to the user: no gate is switched now; one stage for the six repairs and the rule for functions handed on; then this test again, on the first round's sources **and on one piece no repair was made for**, with the same criteria and `mean` at the original's speed. The decision is the user's and open.
- **The decision (the user, the same day):** the check at the bound stays, and its false refusals are repaired (the findings list, §3). Recommendations 1 and 2 are not taken; 3 is, without its thresholds.
