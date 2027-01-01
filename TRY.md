# Try it

One session: load a CSV file with gaps, look at it, fit a model, simulate it, plot both, change the model, and make a program of it that runs on other files. You type it into a prompt, or let a script type it for you.

## What you need

- Linux on x86-64 with glibc 2.34 or later: Ubuntu 22.04, Debian 12, Fedora 35, RHEL 9, or newer.
- `git`, `curl`, `tar`, and 3 GB of free disk.
- A C compiler (`cc`, from gcc or clang) for the step that makes the program.
- Any font, for the plots' labels.

Julia is not built from source, and nothing is written outside the folder you name.

## One command

```sh
git clone --depth 1 https://github.com/TraitJuliaPrototype/julia-trait-bound
julia-trait-bound/try/one-session.sh ~/trait-julia
```

It downloads one archive of 476 MB (Julia with the design's changes, and the packages), unpacks it into `~/trait-julia`, compiles the packages once, types the session into a real prompt and shows each step with its time. After the download it takes three to four minutes. Started again, it goes on where it stopped. To remove everything, delete the folder.

## What you will see

The session is [`try/session/session.jl`](try/session/session.jl). Parts of it, with the output and the times of one run (8 cores of an AMD EPYC 9554, shared with other work; julia `next` ad32c3a416, 2027-01-01):

```
# 1. Load a CSV file. Under each column's name is its type; `conc` has gaps, so its cells are optional.
julia> t = TraitCSV.read("visit1.csv")
1000×3 Table
group   hour  conc           
String  Int   Option{Float64}
low     18    0.4672         
medium  24    0.1943         
high    12    missing        
…
  (0.11 s)

# Solve it.
julia> sol = simulate(fits)
ODESolution: Success, 25 saved times from 0.0 to 24.0, 3 state variables
  10 steps, 62 calls of the right-hand side
  at the end: [0.238301, 0.22818, 0.163746]
  (0.12 s)

# 7. Change the model: the decay saturates at high concentrations.
julia> function decay!(du, u, p, t)
           @. du = -p * u / (1 + u / 20)
       end

# Solve again. Only what depends on `decay!` is compiled again.
julia> sol = simulate(fits)
…
  (0.15 s)

# 9. Make the program, from what you typed. This takes about a minute: the whole program is checked and compiled.
julia> make_executable(main, "decay")
…
  (47.18 s)

# 10. Run the program on another file. It starts no Julia.
julia> run(`./decay visit2.csv`)
low: c0 = 2.314, k = 0.078, after a day 0.392
high: c0 = 10.9, k = 0.1392, after a day 0.644
medium: c0 = 4.639, k = 0.1492, after a day 0.162
  (0.24 s)

# A file with a column missing: one line that says which.
julia> run(ignorestatus(`./decay wrong-column.csv`))
ERROR: wrong-column.csv: no column conc; the columns are group, hour, concentration
```

The other 27 inputs take 3.3 s together, with the start of Julia.

What to look for:
- **The wait.** The packages load in about a second. No step after that takes more than half a second, but for the program.
- **The change.** After `decay!` is written again, only what depends on it is compiled again. The plot compiles nothing.
- **The program.** It is made from what you typed. There is no build script and no second version of the code. It has no compiler in it, and it starts in less than a tenth of a second.
- **The errors.** A file that does not fit gives one line that names the column, or the line and the cell.

The plots, `hist.png` and `fit.png`, and the program, `decay`, are in `~/trait-julia/session`. At the end of the session the plots show the second file, for the program writes them too. A walk through the session, with what happens at each step and why: [One session](writeup/intro/one-session.md).

## By hand

```sh
julia-trait-bound/try/one-session.sh ~/trait-julia prompt
```

This opens the prompt in `~/trait-julia/session`. Paste `session.jl` a paragraph at a time; the comment above each says what to look at. Then change things, or put a CSV file of your own there. `~/trait-julia/start` opens the same Julia from any folder, with the same packages.

## What does not work yet

- **The packages are small.** TraitTables, TraitCSV, TraitMakie and TraitDifferentialEquations show the design. They have a fraction of what DataFrames, CSV, Makie and DifferentialEquations offer, and a call they lack is a `MethodError`.
- **Making the program takes the better part of a minute,** each time. For the work in between, `make_executable(main, "decay"; quick = true)` takes seconds and gives a larger, slower program.
- **A program that works on a column's values must state the schema:** `TraitCSV.read(path, Visit)`. Without the struct it is refused, and the message does not yet say that this is what to write.
- **A column with gaps does not join one without:** `vcat` of the two is a `Vector{Any}`.
- **Some messages are for the library's developers:** "given 3 calls read from Julia's code", and the warning about internal bindings that `?TraitCSV.read` prints.
- **The program runs on this machine, with this folder.** `make_executable(main, "decay-app"; bundle = true)` writes a folder of 92 MB that runs on any x86-64 Linux with glibc 2.34 or later, without Julia. Without a `HOME` its program prints warnings about a font cache.

## The comparison with DataFrames and pandas (December 2026)

A second script, [`try/try.sh`](try/try.sh), runs one table session four ways, each in fresh processes: read a CSV file of 10,000 rows, show, describe, filter, sort, group, combine, join and write. It shows what the design gives packages that keep their API. Its build is julia `next` cb2b43514a (2026-12-06), which it downloads as a release of its own (413 MB); it also needs [juliaup](https://julialang.org/install/) and, for Python, [uv](https://github.com/astral-sh/uv).

```sh
julia-trait-bound/try/try.sh ~/trait-julia-tables
```

One run on a shared machine (julia `next` 7fdfa7e0f8, 2026-12-05), as a sample:

| Setting | What runs | The whole session | Without the imports |
|---|---|---|---|
| `py` | pandas | 1.19 s | 0.32 s |
| `fk-patched` | the ports of CSV.jl, DataFrames.jl and Tables.jl to traits | 3.11 s | 0.75 s |
| `up-all` | the packages as they are, compiled by facts (`--compile-by-facts=all`; another run, `next` 6555e72160, E-553) | 8.2–8.3 s | 6.6 s |
| `up-stock` | the packages as they are, on plain Julia 1.13.2 | 13.9 s | 12.4 s |

What the script does, and the variables that adjust it, are at its top. The numbers, with the runs and the machine's load, are in [the evidence](writeup/design/evidence.md).

## Try it on your own packages

The setting `all` compiles everything but the compiler by facts: Base, the standard libraries, your packages and the code you type, as they are. Start the Julia of either script with it:

```sh
~/trait-julia/start --compile-by-facts=all --project=path/to/your/env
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
- **The demonstrators:** the ODE solver (TraitDifferentialEquations), the plotting library (TraitMakie), and the CSV-to-report task (TraitReport). Each has a README with the commands; the full setup is [`writeup/setup.md`](writeup/setup.md).
