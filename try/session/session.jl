# One session, from a CSV file to a program. Paste it into the prompt a paragraph at a time.
# The comment above each paragraph says what to look at.

# Load the packages. They are compiled already: this is most of the wait before the first result.
using TraitCSV, TraitTables, TraitMakie, TraitDifferentialEquations, TraitWorld, Statistics

# 1. Load a CSV file. Under each column's name is its type; `conc` has gaps, so its cells are optional.
t = TraitCSV.read("visit1.csv")

# The schema that was found, as Julia code. Copy it.
schema(t)

# 2. State the schema. From here on it is the type of the table's rows.
struct Visit
    group::String
    hour::Int
    conc::Option{Float64}
end

# Load the file again with it. A file that does not fit is an error that names the column.
t = TraitCSV.read("visit1.csv", Visit)

# 3. Look at the data: a line for each column, and the number of gaps.
describe(t)

# Leave out the rows with a gap. The cells of `conc` are plain numbers now: see its type.
d = dropmissing(t, :conc)

# A histogram, as a function of your own.
histogram(d; bins) = hist(d.conc; bins, xlabel = "concentration (mg/L)")

# Open hist.png.
save("hist.png", histogram(d; bins = 30))

# 4. Fit c0 * exp(-k * hour) to a table: a straight line through log(conc). Ordinary Julia.
function fitdecay(d)
    k = -cov(d.hour, log.(d.conc)) / var(d.hour)
    c0 = exp(mean(log.(d.conc)) + k * mean(d.hour))
    return (; c0, k)
end

# One fit for each group.
fits = [fitdecay(d[d.group .== g, :]) for g in unique(d.group)]

# 5. Simulate: the equation's right-hand side.
function decay!(du, u, p, t)
    @. du = -p * u
end

# The parameters come from the fits.
simulate(fits) = solve(ODEProblem(decay!, [f.c0 for f in fits], (0.0, 24.0), [f.k for f in fits]), Tsit5(); saveat = 1.0)

# Solve it.
sol = simulate(fits)

# 6. The data and the solution in one figure.
function fitplot(d, sol)
    fig = Figure()
    ax = Axis(fig[1, 1]; xlabel = "hours", ylabel = "concentration (mg/L)", title = "data and model")
    for (i, g) in enumerate(unique(d.group))
        s = d[d.group .== g, :]
        scatter!(ax, s.hour, s.conc; label = g)
        lines!(ax, sol.t, sol[i, :])
    end
    axislegend(ax)
    return fig
end

# Open fit.png.
save("fit.png", fitplot(d, sol))

# 7. Change the model: the decay saturates at high concentrations.
function decay!(du, u, p, t)
    @. du = -p * u / (1 + u / 20)
end

# Solve again. Only what depends on `decay!` is compiled again.
sol = simulate(fits)

# Plot again. Nothing is compiled. Look at fit.png again.
save("fit.png", fitplot(d, sol))

# 8. The steps as one function of a path.
function analyze(path)
    d = dropmissing(TraitCSV.read(path, Visit), :conc)
    fits = [fitdecay(d[d.group .== g, :]) for g in unique(d.group)]
    sol = simulate(fits)
    save("hist.png", histogram(d; bins = 60))
    save("fit.png", fitplot(d, sol))
    for (g, f, c) in zip(unique(d.group), fits, sol.u[end])
        println(g, ": c0 = ", round(f.c0; digits = 3), ", k = ", round(f.k; digits = 4), ", after a day ", round(c; digits = 3))
    end
end

# Run it on the first file.
analyze("visit1.csv")

# A program is a function `main` of the arguments.
main(args::Vector{String}) = analyze(args[1])

# 9. Make the program, from what you typed. This takes about a minute: the whole program is checked and compiled.
make_executable(main, "decay")

# 10. Run the program on another file. It starts no Julia.
run(`./decay visit2.csv`)

# The session gives the same numbers.
analyze("visit2.csv")

# A file with a column missing: one line that says which.
run(ignorestatus(`./decay wrong-column.csv`))

# A cell of the wrong type: the line and the column.
run(ignorestatus(`./decay wrong-type.csv`))

# No such file.
run(ignorestatus(`./decay nowhere.csv`))
