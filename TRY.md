# Try it

One script downloads Julia with the design's changes and runs the same interactive data session four ways, each in fresh processes:

| Setting | What runs |
|---|---|
| `py` | Python with pandas |
| `up-stock` | plain Julia 1.13.2 with upstream CSV.jl and DataFrames.jl |
| `up-all` | Julia with the design's changes, with the same upstream packages as they are, under `--compile-by-facts=all` |
| `fk-patched` | Julia with the design's changes, with the trait forks of CSV.jl, DataFrames.jl and Tables.jl |

The forks keep the packages' API, so the session is the same file in both Julia settings. It is typed into a REPL one input at a time, as a person would type it ([`forks/scripts/session.jl`](https://github.com/TraitJuliaPrototype/forks/blob/unified/scripts/session.jl)):
- read a CSV file of 10,000 rows, show it, describe it;
- filter, sort, group and combine;
- apply a user function, join a second file, add a column, write;
- then the same steps on other files.

Python runs the same steps ([`forks/scripts/session.py`](https://github.com/TraitJuliaPrototype/forks/blob/unified/scripts/session.py)).

## Run it

You need Linux on x86-64 with git, curl and `script` (util-linux), plus [juliaup](https://julialang.org/install/) for plain Julia 1.13.2. [uv](https://github.com/astral-sh/uv) is optional, for the Python baseline. Nothing is compiled from source.

```sh
git clone https://github.com/TraitJuliaPrototype/julia-trait-bound
julia-trait-bound/try/try.sh ~/trait-julia
```

The script:
1. clones the library TraitWorld and the forks side by side;
2. downloads Julia with the design's changes, a binary of the julia repository's release `trait-julia-2026-12-06` (413 MB), checks it against its SHA-256 and unpacks it into `julia-bin`;
3. installs plain Julia 1.13.2 with juliaup, and pandas with uv;
4. precompiles each environment with the Julia that runs it;
5. runs the session once per setting to warm the file cache, then three times per setting, and prints the minimum and median seconds of each step.

These environment variables adjust it:

| Variable | Effect |
|---|---|
| `RUNS` | runs per setting |
| `PATCHED` | a Julia with the changes already at hand: no download |
| `BUILD=1` | build Julia with the changes from source (branch `next`) in place of the download: Julia's build tools, about half an hour to an hour |
| `JOBS` | parallel jobs for that build |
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

The build was `next` 7fdfa7e0f8 (2026-12-05). The setting `up-all`, the same upstream packages under `--compile-by-facts=all`, took 8.2–8.3 s and 6.6 s on `next` 6555e72160, against plain Julia's 13.8 s and 12.2 s, in another run (E-553). The current numbers, with the runs and the machine's load, are in [the evidence](writeup/design/evidence.md).

## Try it on your own packages

The setting `all` compiles everything but the compiler by facts: Base, the standard libraries, your packages and the code you type, as they are. Start the Julia the script downloaded with it:

```sh
~/trait-julia/julia-bin/bin/julia --compile-by-facts=all --project=path/to/your/env
```

(`JULIA_COMPILE_BY_FACTS=1` does the same.) What happens:
- **The session loads the system image `sysfacts`,** written under the setting and shipped beside `sys`, in its place.
- **The first `using` precompiles each package again,** the standard libraries outside the system image too. These caches are kept apart from the plain setting's: a depot's `compiled/v1.13-facts`, beside `compiled/v1.13`. Both settings can share one depot.
- **Nothing in your code changes.** Results are plain Julia's (the facts mode's guarantee G1, with one stated exception: values that inference decides, such as the element type of an empty `map`).

What to look for, against plain Julia 1.13.2 on the same code:
- **Faster:** the first calls into package code, and above all the work after loading other packages: code compiled by facts is not invalidated by a load that does not touch what it relies on.
- **Slower:** code that is not fully typed. Where a call's argument types are abstract (`Vector{Any}`, `Dict{Any,…}`, a field of an abstract type), the call is dispatched when it runs and its result is `Any`, without plain Julia's guesses over the methods that exist today.
- **Different:** tests that check what inference knows (`@inferred`, JET) see `Any` at such calls.
- **To find where:** `JULIA_DISPATCH_PROFILE=1` prints, when Julia exits, the dynamic calls by count and by call site.
- **The second session is faster than the first.** Under `all` the store across sessions is on: at exit a session lists what it compiled at run time, a background process compiles those lists into images, and the next session that loads the same packages uses them. The data session above takes 2.9–3.1 s the second time, against 8.4 s the first (E-555). `Base.SessionStore.info()` lists the store, `Base.SessionStore.clear()` empties it, `JULIA_SESSION_STORE=0` turns it off. The lists are in the depot (`compiled/v1.13-facts/sessionstore`) and hold the types your code ran at, column names among them.

The current numbers for the setting are in [the evidence](writeup/design/evidence.md); what it guarantees and what it does not: [the facts mode, §13.2 and §14](writeup/reference/facts.md#132-the-setting-all).

## Further

- **Why it is faster:** [the introduction](writeup/intro/traits-for-julia.md) and [the design](writeup/design.md).
- **Writing trait code:** [traits by example](writeup/intro/traits-by-example.md), whose examples run in `experiments/docs-examples/`.
- **The other demonstrators:** the ODE solver (TraitDifferentialEquations), the plotting library (TraitMakie), and the CSV-to-report task (TraitReport). Each has a README with the commands; the full setup is [`writeup/setup.md`](writeup/setup.md).
