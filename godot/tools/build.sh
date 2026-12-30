#!/bin/bash
# Release builds for Linux and Windows in .builds/: tools/build.sh   Old browser assets, tests and tools stay out.
source "$(dirname "$0")/_env.sh"; [ -z "$NOIMPORT" ] && import
for os in Linux Windows; do (
	name=DeadSilly.x86_64; [ $os = Windows ] && name=DeadSilly.exe
	dir=.builds/${os,,}; mkdir -p "$dir"
	timeout 600 godot --headless --path . --export-release $os "$dir/$name" > .builds/$os.log 2>&1
	echo "$os: exit $?, $(grep -c 'ERROR' .builds/$os.log) error lines, $(du -sh "$dir" | cut -f1)"
) & done; wait
