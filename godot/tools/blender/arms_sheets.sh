#!/usr/bin/env bash
# From a Godot project with imported models. Renders on the local GPU.
set -eu
cd "$(dirname "$0")/../.."
export DISPLAY="${DISPLAY:-:0}"
folder=.shots/arms
mkdir -p "$folder"
godot --headless --script tools/blender/arms_check.gd
sheet() {
    label=$1 mode=$2 cols=$3 width=$4
    shift 4
    if [[ ${REUSE:-0} != 1 ]]; then
        godot --position 0,0 --script tools/blender/arms_review.gd -- "$label" "$mode" "$@"
    fi
    mapfile -t captions < <(python3 - "$@" <<'PYTHON'
import sys, csv, json
names=json.load(open("data/renames.json"))
names={**names["gloves"],**names["knives"],**{k:v["name"] for k,v in names["weapons"].items()}}
counts={r["id"]:int(r["triangles"]) for r in csv.DictReader(open(".shots/arms/inventory.tsv"),delimiter="\t")}
for name in sys.argv[1:]:
    title=names.get(name, name.replace("_"," ").title())
    print(f"{title}    /    {name}    /    {counts[name]:,} tris")
PYTHON
    )
    pics=()
    local index=0
    for id; do
        pics+=(-label "${captions[index]}" "$folder/$label-$id.png")
        index=$((index+1))
    done
    montage -font assets/fonts/LondrinaSolid-Black.ttf -pointsize "$((width/24))" -fill "#ffe4ae" "${pics[@]}" -tile "${cols}x" -geometry "${width}x+2+2" -background '#16132a' "$folder/$label.jpg"
}
ids() { python3 -c "import json; print(*json.load(open('data/renames.json'))['$1'])"; }
read -ra guns <<< "$(ids weapons)"
read -ra gloves <<< "$(ids gloves)"
read -ra knives <<< "$(ids knives)"
sheet three-quarter imported_studio 5 425 "${guns[@]}"
sheet first-person import 5 480 "${guns[@]}"
sheet sights ads 5 360 "${guns[@]}"
sheet gloves gloves 3 480 "${gloves[@]}"
sheet cutlery imported_studio 3 480 "${knives[@]}"
sheet props imported_studio 5 375 shield cards proj_{goose,seeker,crossbow,grenade,voidstaff,freezer,bees,gum,hole,raygun,gust,shrink} card_back{,_rare,_pack} magazine{,_drum} shell{,_rifle,_shotgun}
