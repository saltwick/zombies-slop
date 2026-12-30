#!/bin/bash
# tools/fight.sh [classic|big|resort|all] [high] [200] [--picture=classic]
source "$(dirname "$0")/_env.sh"
export DISPLAY="${DISPLAY:-:0}"
if [[ -z ${NOIMPORT:-} ]]; then import; fi
set -eo pipefail
map="${1:-classic}"
quality="${2:-high}"
actors="${3:-200}"
shift "$(( $# < 3 ? $# : 3 ))"
if [[ $map = all ]]; then
  for arena in classic big resort; do
    NOIMPORT=1 tools/fight.sh "$arena" "$quality" "$actors" "$@"
  done
  exit
fi
if command -v nvidia-smi >/dev/null; then
  echo "CPU load $(cut -d' ' -f1 /proc/loadavg) GPU busy $(nvidia-smi --query-gpu=utilization.gpu --format=csv,noheader | head -1)"
fi
# The viewport timer is a whole-frame number. Keep the engine's per-pass
# profiler and average its periodic reports between the two sample markers.
godot --path . --disable-vsync --resolution 1920x1080 --gpu-profile -- --scenario=bench_fight --map="$map" --quality="$quality" --zombies="$actors" --res=1920x1080 --uncapped --seed=5 --port=8783 "$@" | awk '
  /^\[fight\] sampling/ {active=1}
  /^\[fight\] map=/ {active=0}
  /^GPU PROFILE/ {if (active) reports++; next}
  /^[[:space:]]+-.*: [0-9.]+ms$/ {
    if (active) {
      split($0, row, ": ")
      sub(/^[[:space:]]+-/, "", row[1])
      ms[row[1]] += row[2]+0
    }
    next
  }
  {print; fflush()}
  END {
    if (reports) for (pass in ms)
      printf "[fight] GPU %-42s %.3f ms\n", pass, ms[pass]/reports
  }'
