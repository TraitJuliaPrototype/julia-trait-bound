# Move 2: the bounds check (FT-A2's design)

**Status:** proposal (2026-12-19). Not normative. For [the architecture moves](2026-12-13-architecture-moves.md), move 2; work item W-192. Its probe: E-645, `experiments/implementation/fta2/`.

## 1. What move 2 is

The check of one method of a fully typed package is one typing pass of its body in an environment ([the review of the architecture](../reviews/2026-12-13-architecture-fable.md) §5.3). It replaces the package half of the closed check, the boundary pass, the stand-in walk, narrowing by levels and rule 10's separate judge. The rules it enforces stay: traits §14.1, §14.3, compiler §2.7, rules 5, 7, 10, 13, 22, 23, 26 and lemma H of [the fully typed packages](2026-12-09-fully-typed-packages.md).

## 6. The stop rule

Stated before the probe runs, committed with E-645's row.

A form of the stand-in does not go ahead where any of these holds on the probe's sample:

- **K1.** A sampled must-refuse row is not refused by the typing pass alone (no walk, no second reading), once the form's three transfer functions are built for the way the row tells types apart.
- **K2.** A `TableCore` entry that passes the present check is refused, and no type under the entry's bounds makes the refused call fail. A refusal that is true for some type under the bound is porting cost: counted and explained, not a stop.
- **K3.** The pass costs more than 10 times plain inference of the same methods per entry, on probe 3's harness, warm (one run; an order of magnitude decides).

If both forms pass, move 2 takes the one with less code. If neither passes, the plan's fallback: the present engine stays, with move 3's record under it. A builder who meets K1 to K3 during the build stops and reports; it does not repair at the case.
