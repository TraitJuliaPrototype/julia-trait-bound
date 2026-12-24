# The check's results are kept across sessions (stage `keep`)

**Status:** adopted, 2026-12-24; the main session's design. It starts when one of the running stages ends, and is merged after stage `rec`, whose rule it rests on (§5). The user, the same day: "Caching checks seems the more important high value target." It closes findings 796 to 798, and is a step of [the plan of one session](2026-12-24-one-session.md).

## 1. What was measured

The first binary of a session takes 8.1 s, 5.7 s of it the check of `main`. Of the check's inference, 90 % depends on nothing of the program: neither on its members nor on a type of the session. 4.3 of 5.1 s is Base's own code. The typed code of all of it is 4.2 MB and is read back in 50 ms; a check with everything kept takes 0.25 s (E-982, `experiments/implementation/keep/README.md`).

## 2. The rule

**What the check finds of code that reads nothing of the program is the same in every program. So it is kept as Julia keeps compiled code: in an image, ended by a change to what it rests on.**

- **Two owners.** Code that read the program's members, or rests on such code, belongs to the one check, as today. All other code belongs to a constant owner: a value that names the build's Base (the replacements, by their content) and the check's mode. Julia's images already hold code of other owners than Julia's own, and compare owners by value.
- **What decides is noted, not guessed.** Inference already notes each frame that reads a member, a split or the errors a program can raise. The note goes up to every caller, and through a cycle to each of its frames. There is no list of functions.
- **The build's Base is in the library's image.** Today a session reads the replacements from the build's files (0.25 s). Kept code rests on them, so they are defined where the library is precompiled, once.
- **Validity is the edges'.** Kept code ends as any code in an image does: a method defined since, a membership it rests on, another build of a package. A replacement of Base's that a call would now find is such a change as well.

## 3. Where it is made

In this order; each is measured before the next is built:
1. **In the library's image:** what every program reaches (its start, printing, errors, the end).
2. **In each package's image,** for what its precompilation already runs. Its cost there is to be stated: a package's precompilation must not become much slower.
3. **By the session's writer:** what a session's check made and no image holds is written in the background, for the list of packages, by [the store across sessions](../reference/facts.md#12-package-images). The next session has it.

The small build infers the same code again: 15 % of its 25 to 33 s (E-977). Whether it can take the kept results is a question for afterwards; most of its time is machine code.

## 4. What decides

| | The criterion |
|---|---|
| The first check of the target program in a new session | at most 1.5 s (now 5.7 s) |
| The first quick binary of a session | at most 5 s (now 8.1 s) |
| The verdict | equal to a check that starts from nothing: over the ports' and `comp`'s entries, the must-refuse corpus, and random edits between two sessions |
| Precompilation of the packages on the path | at most 10 % longer |
| Loading the packages | no slower than the noise |

## 5. What could show it wrong

- **A "yes" that is out of date.** This is the one that matters: a kept result that a fresh check would not give. So the gate edits a package, a method, a membership and the build's Base between two sessions, and compares each verdict with a fresh one.
- **An answer that depends on the order of the questions** (759). Kept results fix one order for ever. So stage `rec` is merged first.
- **A frame that reads the program and does not say so.** The test: the same entry checked in two programs with other members, with and without kept results.

## 6. The others

- **Rust** checks a crate once and reads its metadata afterwards; within a crate, [incremental compilation](https://rustc-dev-guide.rust-lang.org/queries/incremental-compilation.html) keeps each query's result with what it read, and asks again only where that changed. The rule above is the same one, with Julia's edges as the record of what was read.
- **The difference:** in Rust the packages below never depend on the program. Here a call at a trait in a closed build does, by the program's members. That is the 9 % which is not kept.
