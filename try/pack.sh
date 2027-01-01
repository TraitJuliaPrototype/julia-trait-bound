#!/bin/bash
# Makes the archive that try/one-session.sh unpacks: Julia with the design's changes, the trait packages at their
# heads, the registered packages they use, and every package's compiled image. It runs wherever it is unpacked.
#     try/pack.sh <installed Julia> <workspace> <output folder>
# - <installed Julia>: what `make install` of julia `next` wrote, built with a Make.user that holds the release's
#   CPU targets: JULIA_CPU_TARGET=generic;sandybridge,-xsaveopt,clone_all;haswell,-rdrnd,base(1);x86-64-v4,-rdrnd,base(1)
#   A build writes its path into the images: build at a neutral one (`bwrap --dev-bind / / --bind <tree> /mnt`).
# - <workspace>: the folder that holds the clones of the trait packages (writeup/setup.md).
# Steps: fetch (needs the network, for packages and their artifacts), images (needs cores), archive; all, if STEP is empty.
# It publishes nothing. The last line is the archive's size and SHA-256.
set -euo pipefail
H=$(cd "$(dirname "$0")" && pwd); JULIA=$(cd "$1" && pwd); ROOT=$(cd "$2" && pwd); mkdir -p "$3"; OUT=$(cd "$3" && pwd)
STEP=${STEP:-fetch images archive}
PACKAGES="TraitWorld TraitTables TraitCSV TraitMakie TraitDifferentialEquations"
TARGETS='generic;sandybridge,-xsaveopt,clone_all;haswell,-rdrnd,base(1);x86-64-v4,-rdrnd,base(1)'
T=$OUT/trait-julia; E=$T/depot/environments/v1.13
unset JULIA_LOAD_PATH JULIA_PROJECT JULIA_PKG_OFFLINE
export JULIA_DEPOT_PATH=$T/depot: JULIA_PKG_PRECOMPILE_AUTO=0
J="$T/julia/bin/julia --startup-file=no"

if [[ $STEP == *fetch* ]]; then
    [ -f "$JULIA/LICENSE.md" ] || { echo "no LICENSE.md in $JULIA (make binary-dist copies it there)"; exit 1; }
    rm -rf "$T"; mkdir -p "$T/depot/dev" "$E"
    cp -a "$JULIA" "$T/julia"
    rm -rf "$T/julia/share/doc/julia/html"                       # the manual is online
    # `make install` leaves out the script that `make_executable` builds with, and TraitWorld's image reads it when it is
    # made: without it the packages' check refuses what a build would take, and no program can be made
    # A copy of it stands in the depot: an image whose files lie in two depots (this one, and Julia's own) is never taken
    for d in "$T/julia/share/julia/juliac" "$T/depot/juliac"; do
        mkdir -p "$d"; (cd "$JULIA/share/julia/test/trimming" && cp juliac-*.jl abi_export.jl "$d/")
    done
    {   echo "julia next $("$T/julia/bin/julia" --startup-file=no -e 'print(Base.GIT_VERSION_INFO.commit)')"
        for p in $PACKAGES; do
            echo "$p $(git -C "$ROOT/$p" rev-parse --abbrev-ref HEAD) $(git -C "$ROOT/$p" rev-parse HEAD)"
            mkdir "$T/depot/dev/$p"; git -C "$ROOT/$p" archive HEAD | tar -x -C "$T/depot/dev/$p"
        done
    } > "$T/VERSIONS"
    # the packages are in the default environment, so a prompt in any folder has them
    cp "$H/env/Project.toml" "$H/env/Manifest.toml" "$E/"
    $J -e 'using Pkg; Pkg.instantiate()'
    rm -rf "$T/depot/registries" "$T/depot/logs" "$T/depot/clones" "$T/depot/scratchspaces"
fi
if [[ $STEP == *images* ]]; then
    rm -rf "$T/depot/compiled"
    # at a neutral path: an image names the folder of its sources
    JULIA_DEPOT_PATH=/mnt/trait-julia/depot: JULIA_PKG_OFFLINE=true JULIA_CPU_TARGET=$TARGETS bwrap --dev-bind / / --bind "$OUT" /mnt --chdir /mnt \
        /mnt/trait-julia/julia/bin/julia --startup-file=no -e 'using Pkg; Pkg.precompile(; timing = true)'
    # (`Pkg.precompile` ends with 0 where a package failed: loading them shows it)
    JULIA_DEPOT_PATH=/mnt/trait-julia/depot: bwrap --dev-bind / / --bind "$OUT" /mnt --chdir /mnt \
        /mnt/trait-julia/julia/bin/julia --startup-file=no --compiled-modules=strict -e "using ${PACKAGES// /, }, Statistics"
    rm -rf "$T/depot/logs"; find "$T/depot/compiled" -name '*.pidfile' -delete
    ! grep -rlF "$OUT" "$T/depot" "$T/julia/lib/julia" || { echo "these files name $OUT"; exit 1; }
fi
if [[ $STEP == *archive* ]]; then
    A=trait-julia-$(sed -n 's/^julia next \(..........\).*/\1/p' "$T/VERSIONS")-linux-x86_64.tar.gz
    (cd "$OUT" && tar --owner=0 --group=0 --numeric-owner -cf - trait-julia | $(command -v pigz || echo gzip) > "$A" && ls -l "$A" | awk '{print $5, "bytes"}' && sha256sum "$A" | tee "$A.sha256")
fi
