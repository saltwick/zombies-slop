#!/bin/bash
# Run from any directory. --bench-lod=0, --bench-secs=4 allow fast A/B checks.
set -e
source "$(dirname "$0")/_env.sh"
export DISPLAY=:0
mkdir -p .shots/bench
if [ -z "$NOIMPORT" ]; then import || exit 1; fi
preset="${1:-high}"
count="${2:-200}"
if [ "$#" -ge 2 ]; then shift 2; else shift "$#"; fi
export BENCH_LOAD="$(cut -d' ' -f1 /proc/loadavg)"
export BENCH_GPU_LOAD="$(nvidia-smi --query-gpu=utilization.gpu --format=csv,noheader,nounits | head -1)"
echo "Starting CPU load $BENCH_LOAD, GPU utilization $BENCH_GPU_LOAD%"
godot --path . --disable-vsync --resolution 1920x1080 -- --scenario=bench_horde --quality="$preset" --zombies="$count" --res=1920x1080 --uncapped --port=8296 "$@"
