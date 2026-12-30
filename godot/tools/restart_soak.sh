#!/bin/bash
# One host window, one loopback NetClient. Keep even aborted runs separate from real reports.
source "$(dirname "$0")/_env.sh"
uptime
secs=${1:-75}
display=(--windowed --resolution 800x450)
if [[ "${2:-}" == "--headless" ]]; then display=(--headless); fi
[[ "$secs" =~ ^[0-9]+$ && "$secs" -le 90 ]] || exit 2
mkdir -p .builds
XDG_DATA_HOME=$(mktemp -d "$PWD/.builds/restart.XXXXXX") || exit 1
export XDG_DATA_HOME
echo "Logs in $XDG_DATA_HOME"
# Optional MALLOC_PERTURB_=165 slows world builds considerably.
timeout -k 3 115 godot --path . "${display[@]}" -- --scenario=restart_soak --dev --no-update --quality=low --res=800x450 --port=$((31000 + RANDOM % 9000)) --seconds="$secs" > "$XDG_DATA_HOME/host.log" 2>&1
status=$?
grep -E '^\[(soak|scenario)\]|SCRIPT ERROR|^ERROR:|free\(\)|malloc|corrupt|signal' "$XDG_DATA_HOME/host.log" | head -80
echo "exit $status"
(( status == 0 )) || exit "$status"
if grep -qE 'SCRIPT ERROR|^ERROR:' "$XDG_DATA_HOME/host.log"; then exit 1; fi
grep -q '^\[scenario\] restart_soak done, .* 0 failed checks' "$XDG_DATA_HOME/host.log"
