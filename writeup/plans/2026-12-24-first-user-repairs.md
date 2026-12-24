# What the first user's session asks of the design

**Status:** adopted, 2026-12-24 (the main session's choices; the user is away and left the priorities to it). It serves [the plan of one session](2026-12-24-one-session.md). The evidence: `experiments/implementation/ux1/README.md` (E-971).

**In one line:** the session is fast (5.0 s against 30.3 s in plain Julia), and the program that comes out of it is not good: about 20 of 77 lines are there only for the check, the build or a readable error, the build refused three times without saying what to write, and the binary refused a right file.

## 1. The schema is a type (735, 736). Stage `sch`

**The rule.** What a program reads is stated by the program, not decided by the file. A plain struct is the schema; the reader takes it, and the table's type carries it.

```julia
t = TraitCSV.read("visit1.csv")            # to look: the types are found from the cells
schema(t)                                  # prints the struct below, to paste

struct Visit
    group::String
    hour::Int
    conc::Union{Missing, Float64}
end
t = TraitCSV.read("visit1.csv", Visit)     # a table of Visits: t.conc is a Vector{Union{Missing, Float64}}, in a session and in a build
d = dropmissing(t, :conc)                  # d.conc is a Vector{Float64}
```

- **By name:** a field is the column of its name; the file's order does not matter; a column the schema does not name is not read.
- **Errors name the place:** a missing column names the file, the column and the columns there are; a cell that does not parse names the file, the row, the column and the cell.
- **A cell may be missing only where the schema says so.** A file with no missing cell is a right file.
- **Rows are values of the schema:** `t[i]` and iteration give a `Visit`.
- **What a filter establishes is in the type:** `dropmissing` changes the table's type, by a rule on the schema and not by a second struct.
- **Compiling:** a new schema compiles the access of its columns, not the reader's or the table's loops. That a schema is a type parameter must not bring back a compile per schema (porting guide, "types per schema"); it is measured.
- **The others:** Rust's `csv` reads each record into a struct, by header, with `Option<T>` where a value may be absent ([the crate](https://docs.rs/csv)); dropping and changing the type are one operation there (`flatten`, `filter_map`) and in Swift (`compactMap`). Ours follows them. It differs in that a table stays columns, since plots and fits take columns.

The stage also adds what the session looked for and did not find (746, 744): `t.conc`, rows by a mask, a solution's component over time, labels and a legend, `saveat = 1.0`, and `show` for a figure, a solution, a problem and a summary. As a user of DataFrames, Makie and SciML writes them.

## 2. A program's errors (737, 738). Stage `err`

**The rule.** An error that leaves `main` prints as one line, by its `showerror`, on stderr, and the program exits with 1. A user writes nothing for it. The frames come when asked for (`JULIA_BACKTRACE=1` or the like).
- **In a handler,** `showerror(io, e)`, `sprint(showerror, e)` and `println(io, e.msg)` build. A caught value is known by no type, but a closed build knows which exceptions its program can raise: those its code throws, and the runtime's own. So the call is resolved over that set, as an operation at a trait is over the members a build has.
- **`@error` and `@warn` print in a binary.** What a build takes away without a word is a fault of the build.
- **The others:** Rust's `main` may return a `Result`; an `Err` is printed and the exit status is 1 ([`Termination`](https://doc.rust-lang.org/std/process/trait.Termination.html)). It prints the `Debug` form, which its users regret; ours prints the message.
- **Not chosen:** `msg::String` in Base's exceptions. Base builds these messages lazily (`LazyString`), so a conversion at each `throw` would be paid by plain code. Where the build needs the text's type, the build's own replacements of Base are the place.

## 3. A refusal says one thing, at the user's line, with what to write (742). Stage `err`

- One entry per cause. A call refused because of the result of another refused call is not listed; it is counted.
- The argument named is the one that is not known, and why. A name that is not defined is called that.
- Where the rule knows the repair, the entry ends in code: `t["group"]::Vector{String}`.
- **The others:** Rust's compiler has one cause per error, the user's line, and a suggestion that is code.

## 4. A function called for its effect (740). After `chk3`

**The rule.** `Callable{A, Nothing}` says that the caller reads no result. So the result is dropped, and `f!(du, u, p, t) = @. du = -p * u` is such a function. At any other result type nothing changes: declared results are asserted.
- **The others:** Swift drops it where a closure is given (its developers have argued about it, since a result can be lost unseen); Rust refuses, with a suggestion. In Julia every function has a value, and the last line's is often an accident, so refusing costs more here than there.
- **What is lost:** the hint for someone who returns the derivative in place of writing it. An out-of-place right-hand side has another arity, which is still refused.

## 5. A binary to give away (741). Stage `bin`, after `err`

`make_executable(main, path; bundle = true)` writes a directory that runs elsewhere: the libraries the program uses with relative paths, without LLVM and the code generator. Without it, the build says that the program needs this Julia.

## 5a. A quick binary beside the small one (734). Stage `quick`, after `bin`

The user, 2026-12-24: "As part of the session work, Try to figure out the quickest way to create a binary at the price of binary size and runtime speed if need be." The answer, measured on the target program (E-977, `experiments/implementation/quick/`): the user's code as an image over one prepared image of Julia and the packages takes 1.2 s, against 25 to 30 s for the trimmed build. Results are equal; a run takes 0.3 to 0.5 s; the directory is some 650 MB.

- **`make_executable(main, path; quick = true)`** writes the launcher and the user's image, which use the prepared image and this Julia where they lie; with `bundle = true` as well, a directory with all of it. So the two keywords are independent, and work in progress copies nothing. The trimmed build stays the default, and is what one gives away; Rust's `dev` and `release` are the same pair. The name is open.
- **The prepared image** is kept per set of packages, and written in the background when a first quick build asks for it. Until it is there, the user's image goes over the packages' own images: 3 s, and a run of 1 to 2 s.
- **The check gives the image its list:** every instance `main` reaches. So nothing is compiled at the first run, and the compiler can be left out where the program is fully typed. Without the check, the compiler stays beside it, and code that is not fully typed runs too, with a line that says so.
- **What could show it wrong:** a prepared image that is out of date and used; so it is found by the build ids of the packages it holds.

**A middle way: the quick build without the compiler (808; to build).** The user, 2026-12-24: "a quick build without inbuilt compiler would be excellent as an intermediate ground. I guess this goes back to whether fully typed means no runtime sites."
- **What it asks is less than no run-time site.** A call may still be looked up when the program runs, as long as every method it can reach is known, and compiled into the image. That is "fully typed when closed", the property the trimmed build asks for, and the check already lists those methods.
- **What is missing is the proof for this program.** The check reads the trimmed build's Base, in which some of Base's methods are replaced; the quick program runs Base's own. Two ways: the quick image takes the replacements too, so that both builds run the same code; or the check is asked for Base's own methods. The first is preferred: one check, one meaning, and the two builds accept the same programs, as Rust's do.
- **What it gives:** a proof that nothing is compiled when the program runs, and LLVM's 110 MB less in a bundle (534 MB for the target program). It does not make the image of the packages smaller.
- **What could show it wrong:** a method called when the program runs that the image does not hold. Then the program must end with that method's name (`MissingCodeError`), never go on wrongly. So the four demonstrators and the target program are run with the code generator taken away.
- With the compiler stays possible, for code that is not fully typed.

## 5b. The schema is made from the file, in the session (758). Built: stage `sc2`

The user, 2026-12-24: "A minor idea: The session uses a helper that constructs the schema from the file it read interactively." Today `schema(t)` prints the struct and the user pastes it.

```julia
t = TraitCSV.read("visit1.csv")
@schema Visit t                # defines `struct Visit … end` in the session, and shows it
t = TraitCSV.read("visit1.csv", Visit)
```

- **The struct is an ordinary one from then on.** The file is asked once, when the user says so; the program, and the binary, hold the types. What is shown is what one pastes into a script or a package.
- **The build replays the struct as the session holds it, and reads no file.** Reading it again would let the file on the disk decide the binary's types, which is 735. So the replay takes the definition from the type `Visit`, not from the line that made it.
- **A sample does not show everything:** a column without a gap here may have one in the next file. So a field can be stated beside the table (`@schema Visit t hour::Union{Missing, Int}`), and several tables give the schema that fits them all (`@schema Visit t1 t2`). A file that does not fit still ends in one line that says which field to widen.
- **The others:** Rust, Swift and Mojo write the struct by hand. The nearest is F#'s `CsvProvider`, which types a program from a sample file at compile time; there the sample must stay beside the source. To be checked at its source in the stage.

## 5c. A call that can only raise is refused (752, 589). Built: stage `sc2`

`t.dose` on a table whose schema has no `dose` is "fully typed" today, and raises on every run.

**The rule.** In the program's own code, a call that raises at the types and constants it is given, and that can return at others its method takes, is refused, with the message it would raise: "no column "dose"; the columns are group, hour, conc".
- **A raise on purpose stays:** `error("…")`, `throw(e)`, and a helper that only raises. They raise at every type their method takes. It is the test the package check has at an open value (traits §14.1), used at a known one.
- Constants count, since the name of a column is one. So `sqrt(-1.0)`, written so, is refused too.
- **The others:** Rust refuses `row.dose` because a struct has no such field, and code it can evaluate and knows to panic, as an index past an array's end, is an error by default (its lint [`unconditional_panic`](https://doc.rust-lang.org/rustc/lints/listing/deny-by-default.html)).
- **What could show it wrong:** a right program refused. So the four demonstrators, the examples of `intro/` and the target session are run through it first, and each refusal is read.
- At the prompt the call raises as before; `fully_typed` and the build report it.

## 6. The typed surface of Base (739, and printing). A design of its own, after these

`map` with a declared result, `show` and `print` over a closed set, containers and strings. From what `ux1`, `comp` and `arch2` met: [the plan](2026-12-24-one-session.md), order 3.

## 7. When it is done

The session is written again by someone who has read only the pages, and the criteria's table of the plan is filled again. The aim for the code: the final session has no line that is there only for the check or the build.
