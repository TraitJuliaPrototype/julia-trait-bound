#!/bin/bash
# One session with trait-bound Julia, from a CSV file to a program, in a folder of its own.
#     try/one-session.sh [folder] [play|prompt|setup]           (folder: ./trait-julia)
#   play    types the session into a prompt for you, and shows each step with its time (the default)
#   prompt  opens the prompt, for you to type; the session to follow is <folder>/session/session.jl
#   setup   only sets up
# It downloads one archive, Julia with the design's changes and the packages, and compiles the packages once. Julia is not
# built from source. Nothing is written outside the folder, and deleting the folder removes all. Started again, it goes on
# where it stopped. ARCHIVE=<file> takes an archive that is already here.
# Needs: Linux on x86-64 with glibc 2.34 or later (Ubuntu 22.04, Debian 12, Fedora 35, RHEL 9), curl, tar, gzip, sha256sum,
# 3 GB of disk; a C compiler (`cc`) for the step that makes the program; a font for the plots' labels.
set -euo pipefail
H=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
MODE=play; case "${!#}" in play|prompt|setup) MODE=${!#}; set -- "${@:1:$#-1}" ;; esac
DIR=${1:-$PWD/trait-julia}
TAG=trait-julia-2027-01-01
NAME=trait-julia-ad32c3a416-linux-x86_64.tar.gz
SHA256=021bf5575edd308f11b46e69538d7bd590a1cf9090c59e735559f21b03fe7978
URL=${URL:-https://github.com/TraitJuliaPrototype/julia/releases/download/$TAG/$NAME}
say() { echo "== $*"; }
stop() { echo "one-session.sh: $*" >&2; exit 1; }

[ "$(uname -sm)" = "Linux x86_64" ] || stop "the archive is for Linux on x86-64, and this is $(uname -sm)"
v=$(getconf GNU_LIBC_VERSION 2>/dev/null | cut -d' ' -f2) || true
[ -n "$v" ] && [ "$(printf '2.34\n%s\n' "$v" | sort -V | head -1)" = 2.34 ] || stop "needs glibc 2.34 or later, and this system has ${v:-another C library}"
for c in tar gzip sha256sum; do command -v $c > /dev/null || stop "needs $c"; done
mkdir -p "$DIR"; DIR=$(cd "$DIR" && pwd); cd "$DIR"

if [ ! -e depot/.unpacked ]; then
    [ "$(df -Pk . | awk 'NR == 2 {print $4}')" -gt 3000000 ] || stop "needs 3 GB of free disk in $DIR"
    if [ -z "${ARCHIVE:-}" ]; then
        ARCHIVE=$DIR/$NAME
        if [ ! -f "$ARCHIVE" ]; then
            command -v curl > /dev/null || stop "needs curl"
            say "downloading $NAME"
            curl -fL --progress-bar --retry 3 -C - -o "$NAME.part" "$URL" || stop "no download from $URL"
            mv "$NAME.part" "$NAME"
        fi
    fi
    say "checking and unpacking into $DIR"
    echo "$SHA256  $ARCHIVE" | sha256sum -c --quiet - || { [ "$ARCHIVE" != "$DIR/$NAME" ] || rm "$ARCHIVE"; stop "the archive is not the one this script was written for; start again"; }
    tar -xzf "$ARCHIVE" --strip-components=1
    touch depot/.unpacked
    [ "$ARCHIVE" != "$DIR/$NAME" ] || rm "$ARCHIVE"
fi
mkdir -p session tmp cache/fontconfig          # (without its folder the font library writes one cache to the home folder)
for f in "$H"/session/*; do [ -e "session/${f##*/}" ] || cp "$f" session/; done
# `start` opens this Julia with its own packages, caches and temporary files, from any folder. It compiles packages for every
# processor this Julia runs on, not for this machine's alone: `bundle = true` makes a program for all of them, from these images
TARGETS=$(JULIA_DEPOT_PATH=$DIR/depot: julia/bin/julia --startup-file=no -e 'print(Sys.sysimage_target())') || stop "this Julia does not start here"
cat > start <<START
#!/bin/sh
D=\$(cd "\$(dirname "\$(readlink -f "\$0")")" && pwd)
unset JULIA_PROJECT JULIA_LOAD_PATH
export JULIA_DEPOT_PATH="\$D/depot:" TMPDIR="\$D/tmp" XDG_CACHE_HOME="\$D/cache" JULIA_CPU_TARGET="$TARGETS"
exec "\$D/julia/bin/julia" "\$@"
START
chmod +x start

if [ ! -e depot/.compiled ]; then
    say "compiling the packages, once: one to three minutes (setup.log)"
    JULIA_PKG_OFFLINE=true ./start --startup-file=no -e 'using Pkg; Pkg.precompile()' > setup.log 2>&1 &&
        ./start --startup-file=no --compiled-modules=strict -e 'using TraitCSV, TraitTables, TraitMakie, TraitDifferentialEquations, TraitWorld, Statistics' >> setup.log 2>&1 ||
        { tail -40 setup.log; stop "the packages did not compile; the whole log is $DIR/setup.log"; }
    touch depot/.compiled
fi

command -v "${CC:-cc}" > /dev/null || say "no C compiler (cc): the step that makes the program will fail. Install gcc, or write make_executable(main, \"decay\"; quick = true) there"
[ -n "$(ls /usr/share/fonts "$HOME/.fonts" "$HOME/.local/share/fonts" 2> /dev/null)" ] || say "no fonts found: the plots will have no readable labels"
cd session
case $MODE in
    play)   rm -f decay
            say "the session, typed for you: $DIR/session/session.jl"
            ../start --startup-file=no "$H/play.jl" session.jl ../times.tsv -- ../start --banner=no
            [ -x decay ] || stop "the session did not make the program: a step above shows an error"
            say "the plots and the program are in $DIR/session. To type it yourself: $DIR/start" ;;
    prompt) say "type or paste from $DIR/session/session.jl; Ctrl-D ends the session"; exec ../start ;;
    setup)  say "ready: cd $DIR/session, then ../start" ;;
esac
