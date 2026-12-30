#!/bin/bash
# Five cycles of three direct quits, with no return to menu before shutdown.
source "$(dirname "$0")/_env.sh"
if [[ -z ${NOIMPORT:-} ]]; then import; fi
set -eu
mkdir -p .shots/quit_smoke
for ((i=1; i<=${1:-5}; i++)); do
  for state in ${STATES:-menu game over}; do
    log=".shots/quit_smoke/${i}_$state.log"
    if ! timeout 55 godot --path . --resolution 1280x720 --max-fps 60 -- --scenario=quit_smoke --from="$state" --seed=5 --port=8785 --res=1280x720 --quality=high >"$log" 2>&1 ||
        ! grep -Fq "[quit] state=$state" "$log" ||
        grep -Ei 'ERROR:|leaked|resources still in use|double free|corrupted|instance dependency' "$log"; then
      echo "Failed at $log"
      tail -20 "$log"
      exit 1
    fi
    echo "quit $i $state clean"
  done
done
