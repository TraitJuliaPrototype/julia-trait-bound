# One session, step by step

This page walks through one session at the prompt: from a CSV file to a plot, a simulation, and a program that does the same for other files. It is for Julia users who know nothing of traits yet. To run it yourself: [`TRY.md`](../../TRY.md), one command. The whole session as a file: [`try/session/session.jl`](../../try/session/session.jl).

Each step shows what you type, what comes back, and the one idea behind it. Two terms are enough:
- **A trait** is an abstract type that other types may join later, with a list of the operations each of them must have.
- **Trait code** is library code written against a trait. It may use only what the trait lists. So it is checked where it is written, and it can be compiled before anybody knows which types will join.

The times are of one run: the packed Julia (`next` ad32c3a416) on 8 cores of an AMD EPYC 9554, shared with other work, 2027-01-01. The output is shortened where a line says `…`, and the lines that only name a new function are left out.

## 1. The packages

```julia
julia> using TraitCSV, TraitTables, TraitMakie, TraitDifferentialEquations, TraitWorld, Statistics
```

0.9 s. TraitWorld is the library behind the others: it has the macros for traits, `Option`, and `make_executable`.

**The idea: what a package compiled once stays compiled.** In plain Julia, loading one package can discard compiled code of another, because a new method might have changed what that code does. Trait code rests only on what the trait says and on what its own package defines. Loading something else cannot change that, so its code is used as it is.

## 2. A file

```julia
julia> t = TraitCSV.read("visit1.csv")
1000×3 Table
group   hour  conc           
String  Int   Option{Float64}
low     18    0.4672         
medium  24    0.1943         
high    12    missing        
medium  13    0.9111         
…
```

The reader finds each column's type. The column `conc` has empty cells, so its cells are `Option{Float64}`: a number, or nothing there.

**The idea: an optional value says so in its type, and is no number.** You cannot compute with it by accident:

```julia
julia> t.conc[1] + 1
ERROR: MethodError: no method matching +(::Option{Float64}, ::Int64)
The function `+` exists, but no method is defined for this combination of argument types.
An `Option` may be missing, so only `==`, `<`, `<=`, `>` and `>=` take one as they take its value. Take the value out: `x[]`, `coalesce(x, d)`, `skipmissing(v)`; or `map(f, x)`.
…
```

You say what a gap means: `skipmissing(t.conc)`, `coalesce(x, 0.0)`, or leave the rows out, as step 4 does.

## 3. The schema is a struct

```julia
julia> schema(t)
struct Row
    group::String
    hour::Int
    conc::Option{Float64}
end
```

Copy it, give it a name, and read the file with it:

```julia
julia> struct Visit
           group::String
           hour::Int
           conc::Option{Float64}
       end

julia> t = TraitCSV.read("visit1.csv", Visit)
1000×3 Table{Visit}
```

`@schema Visit t` does both steps at the prompt: it defines the struct and shows it.

**The idea: the types of a file are written down once, as an ordinary struct.** From here on the table's type says what its columns are. A file with other columns is an error when it is read, not a surprise later. This is also what lets step 9 know the types of a whole program, without a file at hand.

## 4. The rows without gaps, and a histogram

```julia
julia> describe(t)
3-element Vector{ColSummary}:
 group: 1000 of String, 3 distinct
 hour: 1000 of Int64, mean 11.84, std 7.194, min 0.0, max 24.0
 conc: 953 of Option{Float64}, 47 missing, mean 1.744, std 1.959, min 0.1342, max 11.9311

julia> d = dropmissing(t, :conc)
953×3 Table
group   hour  conc   
String  Int   Float64
low     18    0.4672 
medium  24    0.1943 
medium  13    0.9111 
…

julia> histogram(d; bins) = hist(d.conc; bins, xlabel = "concentration (mg/L)")

julia> save("hist.png", histogram(d; bins = 30))
```

![The histogram: most concentrations are below 2 mg/L](one-session/hist.png)

After `dropmissing` the cells of `conc` are plain `Float64`, and the table's type says so.

**The idea: the plotting library does not know tables, and the table library does not know plots.** `hist` takes any type that belongs to its trait `Sample`, and a vector of `Float64` does. The code that draws was compiled with the package: the first histogram of the session takes 0.04 s.

## 5. A fit, in ordinary Julia

```julia
julia> function fitdecay(d)
           k = -cov(d.hour, log.(d.conc)) / var(d.hour)
           c0 = exp(mean(log.(d.conc)) + k * mean(d.hour))
           return (; c0, k)
       end

julia> fits = [fitdecay(d[d.group .== g, :]) for g in unique(d.group)]
3-element Vector{@NamedTuple{c0::Float64, k::Float64}}:
 (c0 = 2.1629163496223156, k = 0.09190327011982005)
 (c0 = 5.2088614660508785, k = 0.13033300013303672)
 (c0 = 9.812687375907682, k = 0.17054899266293005)
```

**The idea: your own code needs no traits.** `d.conc` is a `Vector{Float64}`, and `cov`, `mean` and the broadcasts are Julia's own. They are compiled when you first call them, as in any Julia session. That is the slowest step here: 0.49 s.

## 6. A simulation

```julia
julia> function decay!(du, u, p, t)
           @. du = -p * u
       end

julia> simulate(fits) = solve(ODEProblem(decay!, [f.c0 for f in fits], (0.0, 24.0), [f.k for f in fits]), Tsit5(); saveat = 1.0)

julia> sol = simulate(fits)
ODESolution: Success, 25 saved times from 0.0 to 24.0, 3 state variables
  10 steps, 62 calls of the right-hand side
  at the end: [0.238301, 0.22818, 0.163746]
```

**The idea: a library can take your function without being compiled again for it.** In plain Julia each function has a type of its own, and a solver written the usual way is compiled again for each right-hand side. Here the solver states what it needs from the function: which arguments it takes and what it returns. The solver's code is compiled once, with the package. Only `simulate`, `decay!` with a thin wrapper around it, and one small helper are compiled now: 3 functions, 0.12 s.

The price is a call through a pointer at each step of the solver, some 25 ns. Where that matters, `ODEProblem(compiled_for(decay!), …)` compiles the solver for your function, as plain Julia does.

Then both in one figure:

```julia
julia> save("fit.png", fitplot(d, sol))
```

![The data of three groups as points, and the simulated decay as lines](one-session/fit.png)

## 7. Another model

```julia
julia> function decay!(du, u, p, t)
           @. du = -p * u / (1 + u / 20)
       end

julia> sol = simulate(fits)
ODESolution: Success, 25 saved times from 0.0 to 24.0, 3 state variables
  8 steps, 50 calls of the right-hand side
  at the end: [0.262061, 0.291777, 0.263948]

julia> save("fit.png", fitplot(d, sol))
```

**The idea: an edit costs what it changes.** `decay!` is new, so it is compiled with what calls it directly and two helpers of the new formula: 4 functions. The plot does not depend on it, and compiles nothing: 0.02 s.

## 8. The steps as one function

```julia
julia> function analyze(path)
           d = dropmissing(TraitCSV.read(path, Visit), :conc)
           fits = [fitdecay(d[d.group .== g, :]) for g in unique(d.group)]
           sol = simulate(fits)
           save("hist.png", histogram(d; bins = 60))
           save("fit.png", fitplot(d, sol))
           for (g, f, c) in zip(unique(d.group), fits, sol.u[end])
               println(g, ": c0 = ", round(f.c0; digits = 3), ", k = ", round(f.k; digits = 4), ", after a day ", round(c; digits = 3))
           end
       end

julia> analyze("visit1.csv")
low: c0 = 2.163, k = 0.0919, after a day 0.262
medium: c0 = 5.209, k = 0.1303, after a day 0.292
high: c0 = 9.813, k = 0.1705, after a day 0.264
```

It uses the functions you wrote above, as they stand now.

## 9. The program

```julia
julia> main(args::Vector{String}) = analyze(args[1])

julia> make_executable(main, "decay")
[ Info: main(::Vector{String}) is fully typed, given 3 calls read from Julia's code (`fully_typed` lists them)
[ Info: make_executable: the build replays the 9 definitions of the session that main depends on; 14 other statements are not replayed
[ Info: decay runs only with this Julia, /home/visitor/trait-julia/julia and the depot /home/visitor/trait-julia/depot; `bundle = true` writes a directory that runs without them
"/home/visitor/trait-julia/session/decay"
```

47 s. Two things happen:
- **The program is checked.** Starting at `main`, every call in it must have a method at types that are known. If one does not, nothing is built, and you are told which line of yours it is.
- **The program is compiled,** with all it calls in the packages and in Julia, and nothing else. What you typed is taken from the prompt: the definitions that `main` needs, in their last form.

A refusal looks like this. It is a program that picks the rows of each group from a file read without the struct:

```
ERROR: BuildError: main(::Vector{String}) is not fully typed: a build refuses 8 calls it cannot resolve, for 3 causes

  REPL[3]:3  `d.group` is a `Column`, known only by its trait
      → write `d.group::T`, with `T` the type it must have
      5 calls are refused because of it, as `Core.kwcall(::@NamedTuple{digits::Int64}, ::typeof(round), ::Any)`
…
```

**The idea: library code that was checked against its traits needs no compiler when the program runs.** Trait code names what it relies on, so the check has an answer. Plain Julia 1.13.2 has the same kind of build, but it refuses a call whose types are not known, and most packages have many: the same task with CSV, DataFrames, CairoMakie and OrdinaryDiffEq is refused with 1,082 errors.

What `decay` is:
- a file of 10 MB with no compiler in it, which starts in less than a tenth of a second;
- bound to this folder: it uses Julia's runtime library and the drawing library from there. `make_executable(main, "decay-app"; bundle = true)` writes a folder that holds all of it, 92 MB, and runs on another Linux machine without Julia.

## 10. Other files

```julia
julia> run(`./decay visit2.csv`)
low: c0 = 2.314, k = 0.078, after a day 0.392
high: c0 = 10.9, k = 0.1392, after a day 0.644
medium: c0 = 4.639, k = 0.1492, after a day 0.162
Process(`./decay visit2.csv`, ProcessExited(0))

julia> run(ignorestatus(`./decay wrong-column.csv`))
ERROR: wrong-column.csv: no column conc; the columns are group, hour, concentration
Process(`./decay wrong-column.csv`, ProcessExited(1))

julia> run(ignorestatus(`./decay wrong-type.csv`))
ERROR: wrong-type.csv, line 2, column hour: "9h" is no Int
Process(`./decay wrong-type.csv`, ProcessExited(1))
```

The session gives the same numbers for `visit2.csv`. **The idea: an error is written for the person who meets it.** The struct says what the file must hold, so the message can name the file, the line, the column and the cell. An error that nobody handles ends the program with one line and the exit code 1.

## What is compiled, and when

| When | What | Here |
|---|---|---|
| Once, when the packages are installed | the packages' trait code, and what their authors ran ahead | about two minutes |
| At the first call | your functions, Julia's own functions at your types, and thin layers of the packages at your types | 91 functions up to the first `fit.png` |
| After an edit | what you changed, and what calls it directly | 4 functions |
| `make_executable` | the whole program, once more, for the program alone | 47 s |

## What does not work yet

- **Making the program takes the better part of a minute,** each time. `make_executable(main, "decay"; quick = true)` takes seconds and needs no C compiler. Its program starts Julia, so it is larger and slower.
- **A program that works on a column's values must state the schema.** Without the struct, a column's type is known only when the file has been read. The mean of a column still builds; picking the rows of a group does not, as step 9 shows. The message says to write `d.group::T`, and not yet what is meant: `TraitCSV.read(path, Visit)`.
- **A column with gaps does not join one without.** `vcat(d.conc, t.conc)` is a `Vector{Any}`.
- **The packages are small.** A call they lack is a `MethodError`, as in step 2, with Julia's list of candidates after the useful lines.
- **Some lines are for the library's developers:** "given 3 calls read from Julia's code", and a warning about internal bindings that `?TraitCSV.read` prints.

## Where to go next

- **The same ideas with the library's side shown:** [Traits for Julia](traits-for-julia.md).
- **How to write a trait:** [Traits by example](traits-by-example.md).
- **What was measured, against plain Julia and Python:** [Results](results.md).
