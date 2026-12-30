#!/bin/bash
# Import new files and compile every script. Exit code 1 when something does not parse.
source "$(dirname "$0")/_env.sh"; import
timeout 180 godot --headless --path . res://tests/check.tscn 2>&1 | grep -vE "^Godot Engine|^$|^WARNING: .*ObjectDB"; exit "${PIPESTATUS[0]}"
