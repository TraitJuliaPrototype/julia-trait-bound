# Try it

One script builds Julia with the design's changes and runs the same interactive data session three ways, each in fresh processes:

| Setting | What runs |
|---|---|
| `py` | Python with pandas |
| `up-stock` | plain Julia 1.13.2 with upstream CSV.jl and DataFrames.jl |
| `fk-patched` | Julia with the design's changes, with the trait forks of CSV.jl, DataFrames.jl and Tables.jl |

The forks keep the packages' API, so the session is the same file in both Julia settings. It is typed into a REPL one input at a time, as a person would type it ([`forks/scripts/session.jl`](https://github.com/TraitJuliaPrototype/forks/blob/unified/scripts/session.jl)):
- read a CSV file of 10,000 rows, show it, describe it;
- filter, sort, group and combine;
- apply a user function, join a second file, add a column, write;
- then the same steps on other files.

Python runs the same steps ([`forks/scripts/session.py`](https://github.com/TraitJuliaPrototype/forks/blob/unified/scripts/session.py)).

## Run it

You need Linux on x86-64 with Julia's build tools (on Ubuntu: `sudo apt install build-essential gfortran python3 perl curl m4 gawk patch cmake pkg-config`), plus [juliaup](https://julialang.org/install/) for plain Julia 1.13.2. [uv](https://github.com/astral-sh/uv) is optional, for the Python baseline.

```sh
git clone https://github.com/TraitJuliaPrototype/julia-trait-bound
julia-trait-bound/try/try.sh ~/trait-julia
```

The script:
1. clones Julia (branch `next`), the library TraitWorld and the forks side by side;
2. builds Julia: about half an hour to an hour the first time;
3. installs plain Julia 1.13.2 with juliaup, and pandas with uv;
4. precompiles each environment with the Julia that runs it;
5. runs the session once per setting to warm the file cache, then three times per setting, and prints the minimum and median seconds of each step.

These environment variables adjust it:

| Variable | Effect |
|---|---|
| `RUNS` | runs per setting |
| `JOBS` | parallel jobs for the build |
| `PATCHED` | an already built Julia with the changes: no clone, no build |
| `PLAIN` | a Julia 1.13.2 binary |
| `PYENV` | a Python environment with pandas and matplotlib |

## What to look for

- `wall`: the whole session, from the process's start to its exit.
- `session (no imports)`: the steps after `using`. This is where plain Julia compiles each operation the first time it meets it, and where the forks' code, compiled by facts and kept in their package images, is used as it is.

One run on a shared machine, as a sample:

| Setting | Wall | Session (no imports) |
|---|---|---|
| pandas | 1.19 s | 0.32 s |
| trait forks | 3.11 s | 0.75 s |
| plain Julia | 13.9 s | 12.4 s |

The build was `next` 7fdfa7e0f8 (2026-12-05). The current numbers, with the runs and the machine's load, are in [the evidence](writeup/design/evidence.md).

## Further

- **Why it is faster:** [the introduction](writeup/intro/traits-for-julia.md) and [the design](writeup/design.md).
- **Writing trait code:** [traits by example](writeup/intro/traits-by-example.md), whose examples run in `experiments/docs-examples/`.
- **The other demonstrators:** the ODE solver (TraitDifferentialEquations), the plotting library (TraitMakie), and the CSV-to-report task (TraitReport). Each has a README with the commands; the full setup is [`writeup/setup.md`](writeup/setup.md).
