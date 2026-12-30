#!/bin/bash
# Frames of tests/scenarios/spells_reel.gd -> clips. tools/spell_film.sh <dir with NNNN.jpg and times.txt> <out.mp4> [scale filter]
set -e
d="$1"; out="$2"; vf="${3:-scale=1280:-2}"
l=$(mktemp)
awk -v d="$(realpath "$d")" '{t[NR]=$1} END {for (i=1;i<=NR;i++) {printf "file \x27%s/%04d.jpg\x27\n", d, i-1; if (i<NR) printf "duration %.3f\n", t[i+1]-t[i]; else printf "duration 0.033\n"}}' "$d/times.txt" > "$l"
ffmpeg -v error -y -f concat -safe 0 -i "$l" -vf "$vf,fps=30,format=yuv420p" -c:v libx264 -crf 20 -preset fast -movflags +faststart "$out"
rm "$l"
