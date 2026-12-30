#!/bin/bash
# What killed the game? Lists runs that ended without a goodbye, newest first: tools/crashes.sh [how many=3] [lines of the end=25]
# Adds what the Linux kernel said about that process, which is there even when the engine could not report anything. docs/CRASHES.md
D="${RUNS:-$HOME/.local/share/godot/app_userdata/Dead Silly/runs}"
for f in "$D"/*.open.log; do # not sorted out by a new start yet
	[ -e "$f" ] || continue; p="${f##*_}"; p="${p%%.*}"; [ -d "/proc/$p" ] || mv "$f" "${f/.open.log/.crash.log}"
done
ls -t "$D"/*.crash.log 2>/dev/null | head -"${1:-3}" | while read -r f; do
	p="${f##*_}"; p="${p%%.*}"; echo "=== $f"
	k=$(journalctl -k --no-pager --since "$(date -d "@$(($(stat -c %Y "$f") - 5))" '+%F %T')" --until "$(date -d "@$(($(stat -c %Y "$f") + 90))" '+%F %T')" 2>/dev/null | grep -E "\[$p\]|segfault|traps:|Killed process $p ")
	echo "kernel: ${k:-nothing. Killed from outside (timeout, kill), or the engine ended it itself after its own report}"
	grep -nE "CRASH|HANG|ERROR" "$f" | tail -12; echo "--- the end"; tail -"${2:-25}" "$f"
done
