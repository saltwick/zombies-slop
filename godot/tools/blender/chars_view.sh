#!/bin/bash
# Render contact sheets: tools/blender/chars_view.sh spec.json (format: see chars_view/view.gd)
export DISPLAY="${DISPLAY:-:0}"
timeout 300 godot --path "$(dirname "$0")/chars_view" -- "$@" 2>&1 | grep -E "^sheet|SCRIPT|Parse|cannot|no clip|SHADER|   at: .*\.gd"
