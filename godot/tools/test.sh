#!/bin/bash
# Headless tests. tools/test.sh [part of a file or method name]
# Without a filter: everything, shared by JOBS (default 4) processes, then the timing tests (name contains _speed) alone so their numbers mean something.
source "$(dirname "$0")/_env.sh"; import
one() { timeout "${T:-600}" godot --headless --path . res://tests/run.tscn -- "$@" 2>&1 | grep -vE "^Godot Engine|^$|^WARNING: .*ObjectDB|resources still in use|at: (cleanup|clear) \(core"; return "${PIPESTATUS[0]}"; }
if [ $# -gt 0 ]; then one "$@"; exit $?; fi
D=$(mktemp -d); mkdir "$D/claims"; bad=0; pids=()
for ((i = 0; i < ${JOBS:-4}; i++)); do one --claims="$D/claims" --skip=_speed > "$D/out$i" & pids+=($!); done
for p in "${pids[@]}"; do wait "$p" || bad=1; done
one _speed > "$D/out_speed" || bad=1
cat "$D"/out*
grep -hE "^(ok|FAIL) " "$D"/out* | sed -E 's/^(ok|FAIL) +([^ ]+) ([^ ]+) \(([0-9]+) ms\)/"\2 \3":\4/' | paste -sd, | sed 's/^/{/;s/$/}/' > "$D/times" && mv "$D/times" .shots/test_times.json
awk '/ tests, .* failed$/ {t += $1; f += $3} END {printf "TOTAL %d tests, %d failed\n", t, f; exit t == 0}' "$D"/out* || bad=1; rm -r "$D"; exit $bad
