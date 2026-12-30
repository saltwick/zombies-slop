#!/bin/bash
# Which rooms see each other -> data/sight.json. After every change of data/maps/*.json (about a minute). tests/test_sight.gd says when it is due.
cd "$(dirname "$0")/../.." && timeout 580 godot --headless --path . res://tools/maps/sight.tscn 2>&1 | grep --line-buffered -E "sight|layout|ERROR|error"
