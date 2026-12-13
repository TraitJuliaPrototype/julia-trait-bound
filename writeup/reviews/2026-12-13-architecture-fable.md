# Review (Fable): the architecture of the implementation (2026-12-13)

**Progress:** started. Done: §1 (how it is done, so far). Next: §2 (the readings of "what does this code call"), then §3 (library against compiler), §4 (loads and memberships), §5 (the fully typed path), §6 (the complexity budget), §7 (the performance architecture), §8 (the ranked proposals), §9 (the verdict and the top five moves).

**Asked by the user (2026-12-13):** "Send out a Fable agent that looks at the whole implementation and tries to find more principled, cleaner and more performant architectures for the work done and the overall shape of things."

**Status.** Findings for the main session. Nothing here is in force. No reference, decision row or issue was edited. Not a bug hunt: the question is the shape of the implementation, and where it forces the design.

## 1. How it is done

- By one Fable agent, in the main checkout, with no further agent.
- On julia `next` 383cadce0e and TraitWorld `unified` 4fc42fa ([the state](../state.md)).
- Each finding is marked **verified** (a line of code, a count, a probe's output) or **reasoned**.
- What was read, and what was not examined, is filled in as the sections are written.
