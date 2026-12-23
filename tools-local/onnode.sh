#!/bin/bash
# Run a command on a compute node, not on the login node (the user, 2026-12-05: "Can you move compute intensive
# stuff to the compute nodes and off the login node that you work on right now please? This could include compiles.").
# The command runs from the workspace root with env.sh sourced; it blocks until the command ends and streams its output.
#     tools-local/onnode.sh [-c cores] [-t time] [-m mem] -- command [args...]
# Defaults: 8 cores, 1 hour, 5.4 GB per core (the cluster's default).
# - Partition `priority`, QoS `standby` (preemptable, up to 7 days; a preempted job ends and is run again; the user, 2026-12-07: all jobs run on standby), account condynet.
# - Jobs must tolerate preemption: logs and results go to files, runs are restartable.
# - The compute nodes (EPYC 9554) and the login node (EPYC 9354) are both Zen 4: images built with `-C native` on one
#   run on the other, and the depot's package images serve both.
# - Builds: tools-local/onnode.sh -c 32 -t 1:00:00 -- tools-local/build.sh julia-next   (make -j32, no load rule)
set -u
R=$(cd "$(dirname "$0")/.." && pwd)
C=8; T=01:00:00; M=""
while [ $# -gt 0 ]; do
  case $1 in
    -c) C=$2; shift 2 ;; -t) T=$2; shift 2 ;; -m) M="--mem=$2"; shift 2 ;;
    --) shift; break ;; *) break ;;
  esac
done
Q=${QOS:-standby}
# srun takes no --requeue (sbatch does): a preempted job ends, and the caller runs it again
# csp14c08 is left out: it has no /home and finds no user (2026-12-23); EXCLUDE= (empty) takes it back in
X=${EXCLUDE-csp14c08}; EXTRA=${X:+--exclude=$X}
exec srun --partition=priority --qos="$Q" --account=${SLURM_ACCOUNT_TW:-condynet} --nodes=1 --ntasks=1 \
  --cpus-per-task="$C" --time="$T" $M $EXTRA --job-name=tw-$(basename "${1:-job}") --chdir="$R" \
  bash -c 'source ./env.sh > /dev/null 2>&1; exec "$@"' _ "$@"
