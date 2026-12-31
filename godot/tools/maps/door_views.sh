#!/bin/bash
# Walk all doors of one map in several games in one process. Fail with pictures in .shots/door_views/.
set -eo pipefail
source "$(dirname "$0")/../_env.sh"
map=${1:-classic}
shift || true
NOIMPORT=1 T=${T:-120} tools/run.sh --dev --scenario=door_views --map="$map" --look=dark --quality=low --res=960x540 --port=${PORT:-8370} "$@" 2>&1 |
	awk '{ print; fflush() } /SCRIPT ERROR/ { bad=1 } /^\[doors\]/ { ran=1 } END { exit bad || !ran }'
