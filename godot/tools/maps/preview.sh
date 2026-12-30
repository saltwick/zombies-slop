#!/bin/bash
# Pictures of maps for people: tools/maps/preview.sh [map ...] [--ascii] [--seed=N]  ->  docs/maps/<id>.png
source "$(dirname "$0")/../_env.sh"; import
ids=(); opt=(); for a in "$@"; do case "$a" in --*) opt+=("$a");; *) ids+=("$a");; esac; done
[ ${#ids[@]} -eq 0 ] && ids=($(basename -s .json data/maps/*.json))
for m in "${ids[@]}"; do timeout 120 godot --headless --path . -s tools/maps/preview.gd -- "$m" "${opt[@]}" 2>&1 | grep -vE "^Godot Engine|^$" & done; wait
