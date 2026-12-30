#!/bin/bash
# The real game on the real GPU: tools/run.sh --dev --quick --map=classic   (T=seconds limits the run, default none)
source "$(dirname "$0")/_env.sh"; [ -z "$NOIMPORT" ] && import
if [ -n "$T" ]; then exec timeout "$T" godot --path . -- "$@"; else exec godot --path . -- "$@"; fi
