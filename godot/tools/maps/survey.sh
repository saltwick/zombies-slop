#!/bin/bash
# tools/maps/survey.sh classic|big|resort|all [--seed=N]
# tools/maps/survey.sh shot MAP x,y,z,yaw,pitch [name] [--seed=N] [--closed] [--uncull]
# tools/maps/survey.sh recheck MAP OLD_FOLDER [ID,ID,...]      the old cameras again: before | after, and what got darker
source "$(dirname "$0")/../_env.sh"
[ -n "$NOIMPORT" ] || import
set -eo pipefail
export NOIMPORT=1 OPENBLAS_NUM_THREADS=1
exec uv run --script tools/maps/survey.py "$@"
