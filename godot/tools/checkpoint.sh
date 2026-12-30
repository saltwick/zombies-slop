#!/bin/bash
# LEAD ONLY. Safety copy of godot/ into a private side repository (.tmp/checkpoints.git). Does not touch the project's own git.
cd "$(dirname "$0")/../.." || exit 1; D="$PWD/.tmp/checkpoints.git"
[ -f "$D/HEAD" ] || env -u GIT_DIR git init -q --bare "$D" || exit 1
g() { git --git-dir="$D" --work-tree="$PWD" -c core.bare=false -c user.name=lead -c user.email=lead@local "$@"; }
g add -f -A -- godot ':!godot/.godot' ':!godot/.shots' ':!godot/.builds' && g commit -qm "${1:-checkpoint}"; g log --oneline | head -3
