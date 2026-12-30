#!/bin/bash
# Exports the kit with four Blender processes side by side. tools/blender/kit.sh [theme|common|outside|sets ...]
cd "$(dirname "$0")" || exit 1
all=(tavern library archive court docks pier wheel clock industrial powerhouse boiler ward kitchen laundry fish pool crypt chapel tunnel arcade ticket casino ball lobby funfair tent common outside sets landmarks letters)
[ $# -gt 0 ] && all=("$@")
for i in 0 1 2 3; do
	part=(); for j in "${!all[@]}"; do [ $((j % 4)) = $i ] && part+=("${all[$j]}"); done
	[ ${#part[@]} -gt 0 ] && blender -b --factory-startup -P kit.py -- "${part[@]}" 2>&1 | grep -E "KIT|Error|EMPTY|MISSING|File" &
done; wait
# plain meshes: no lods, no shadow copies, no tangents, no uv unwrap
sed -i 's/generate_lods=true/generate_lods=false/;s/create_shadow_meshes=true/create_shadow_meshes=false/;s/ensure_tangents=true/ensure_tangents=false/;s/light_baking=1/light_baking=0/;s/animation\/import=true/animation\/import=false/' ../../assets/models/kit/*.import 2>/dev/null; true
