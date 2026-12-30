#!/bin/bash
# Checks that maps are playable in every layout they can roll: tools/maps/validate.sh [map ...]   (default: all in data/maps)
set -o pipefail; source "$(dirname "$0")/../_env.sh"; import
[ $# -eq 0 ] && set -- $(basename -s .json data/maps/*.json)
pids=()
for m in "$@"; do timeout 600 godot --headless --path . -s tools/maps/validate.gd -- "$m" 2>&1 | grep -vE "^Godot Engine|^$" & pids+=($!); done
bad=0; for p in "${pids[@]}"; do wait "$p" || bad=1; done; exit $bad
