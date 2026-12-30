#!/bin/bash
# Install our post-import hook once on each new asset, inside the shared import lock.
set -eu
source "$(dirname "$0")/../_env.sh"
exec 9>.godot/.import.lock
flock 9
if ! test -f tools/blender/props_import.gd.uid || find assets/models/props -name '*.glb' ! -exec test -f '{}.import' \; -print | grep -q .; then
    godot --headless --path . --import
fi
for meta in assets/models/props/*.glb.import; do
    if grep -q 'import_script/path=""' "$meta"; then
        sed -i 's|import_script/path=""|import_script/path="res://tools/blender/props_import.gd"|' "$meta"
        scene=$(sed -n 's/^path="res:\/\/\(.*\)\.scn"$/\1/p' "$meta")
        if [[ $scene == .godot/imported/* ]]; then rm -f "$scene.md5"; fi
    fi
done
godot --headless --path . --import
flock -u 9
godot --headless --path . --script tools/blender/props_check.gd
