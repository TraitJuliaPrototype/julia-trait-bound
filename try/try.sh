#!/bin/bash
# Try trait-bound Julia: one interactive data session, four ways, each in fresh processes.
#   py          Python with pandas
#   up-stock    plain Julia 1.13.2 with upstream CSV.jl and DataFrames.jl
#   up-all      Julia with the design's changes, with the same upstream packages as they are, under
#               --compile-by-facts=all: everything but the compiler compiled by facts
#   fk-patched  Julia with the design's changes, with the trait forks of CSV.jl, DataFrames.jl and Tables.jl:
#               the same packages and the same API, ported to traits
# The session (forks/scripts/session.jl) is typed into a REPL one input at a time: read CSV files, show,
# describe, filter, sort, group and combine, a user function, a join, add a column, write; then a second file.
#
#     try/try.sh [dir]           # default ./trait-julia
#
# Settings (environment variables):
#   RUNS     fresh sessions per setting (3)
#   JOBS     parallel jobs for building Julia (half the cores)
#   PATCHED  an already built Julia with the design's changes: skips cloning and building it
#   PLAIN    a Julia 1.13.2 binary: else juliaup's 1.13.2 (installed with `juliaup add 1.13.2`)
#   PYENV    a Python virtual environment with pandas and matplotlib: else one is made with uv, if uv exists
#   GH       where the repositories are (https://github.com/TraitJuliaPrototype)
# Needs: Linux on x86-64, git, make and Julia's build tools (see writeup/setup.md), `script` and `flock`
# (util-linux).
set -euo pipefail
DIR=${1:-$PWD/trait-julia}
RUNS=${RUNS:-3}
JOBS=${JOBS:-$(( $(getconf _NPROCESSORS_ONLN) / 2 ))}
GH=${GH:-https://github.com/TraitJuliaPrototype}
for t in git make script flock; do command -v $t >/dev/null || { echo "try.sh needs $t"; exit 1; }; done
mkdir -p "$DIR"; cd "$DIR"; DIR=$PWD
step() { echo; echo "== $*"; }

step "1. the sources, side by side in $DIR (the packages find each other by relative path)"
[ -n "${PATCHED:-}" ] || [ -d julia ] || git clone --filter=blob:none -b next "$GH/julia" julia
[ -d TraitWorld ] || git clone -b unified "$GH/TraitWorld"
[ -d forks ] || git clone -b unified "$GH/forks"

step "2. Julia with the design's changes"
if [ -z "${PATCHED:-}" ]; then
    if [ ! -x julia/julia ]; then
        echo "building with $JOBS jobs: about half an hour to an hour the first time; the log is $DIR/julia-build.log"
        make -C julia -j"$JOBS" > julia-build.log 2>&1 || { tail -30 julia-build.log; exit 1; }
    fi
    PATCHED=$DIR/julia/julia
fi
"$PATCHED" --version

step "3. plain Julia 1.13.2"
if [ -z "${PLAIN:-}" ]; then
    command -v juliaup >/dev/null || { echo "install juliaup (https://julialang.org/install/) or set PLAIN to a Julia 1.13.2"; exit 1; }
    juliaup add 1.13.2 >/dev/null 2>&1 || true
    PLAIN=$(julia +1.13.2 --startup-file=no -e 'print(joinpath(Sys.BINDIR, "julia"))')
fi
"$PLAIN" --version

step "4. Python with pandas (optional)"
if [ -z "${PYENV:-}" ] && command -v uv >/dev/null; then
    [ -x pyenv/bin/python ] || { uv venv -q pyenv && VIRTUAL_ENV=$DIR/pyenv uv pip install -q pandas matplotlib; }
    PYENV=$DIR/pyenv
fi
CONFIGS="up-stock up-all fk-patched"
if [ -n "${PYENV:-}" ]; then CONFIGS="py $CONFIGS"; "$PYENV/bin/python" --version; else echo "no Python: install uv, or set PYENV"; fi

step "5. the environments, precompiled by the Julia that runs each, and the data"
cd forks
"$PATCHED" --startup-file=no --project=env_forks -e 'using Pkg; Pkg.instantiate(); Pkg.precompile()'
"$PLAIN" --startup-file=no --project=env_upstream -e 'using Pkg; Pkg.instantiate(); Pkg.precompile()'
"$PATCHED" --startup-file=no --compile-by-facts=all --project=env_upstream -e 'using Pkg; Pkg.precompile()'
[ -f data/people.csv ] || "$PLAIN" --startup-file=no scripts/gendata.jl

step "6. the session: one warm-up run per setting (not counted: it fills the file cache), then $RUNS fresh runs"
mkdir -p "$DIR/.locks"
JULIA_LOCK=$DIR/.locks/run.lock JULIA_GATE=$DIR/.locks/gate.lock STOCK=$PLAIN PATCHED=$PATCHED PYENV=${PYENV:-} \
    bash scripts/measure_session.sh 1 "$CONFIGS" > /dev/null
JULIA_LOCK=$DIR/.locks/run.lock JULIA_GATE=$DIR/.locks/gate.lock STOCK=$PLAIN PATCHED=$PATCHED PYENV=${PYENV:-} \
    bash scripts/measure_session.sh "$RUNS" "$CONFIGS" | tee "$DIR/session-times.txt"

step "7. the result: seconds per step, minimum and median ($DIR/session-times.txt)"
echo "settings: py = pandas; up-stock = plain Julia 1.13.2 with upstream CSV and DataFrames;"
echo "          up-all = the same packages as they are, on Julia with the design's changes, --compile-by-facts=all;"
echo "          fk-patched = Julia with the design's changes and the trait forks (the same session)"
MAXLOAD=${MAXLOAD:-1000} python3 scripts/summarize.py < "$DIR/session-times.txt"
