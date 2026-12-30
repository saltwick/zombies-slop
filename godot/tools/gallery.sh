#!/usr/bin/env bash
# Record the nominated effect(s) in both applicable looks, or check the gallery.
# Requirements: Godot 4.7, ffmpeg/ffprobe, Python 3 with Pillow and NumPy.
#   tools/gallery.sh gun_ak
#   tools/gallery.sh all
#   tools/gallery.sh review
#   tools/gallery.sh approve gun_ak gun_ak_dark
#   tools/gallery.sh join       # verify a late guest receives and loses the warm loaf
#   tools/gallery.sh flashes    # stage both crowd tests, fail above 3 on or 1 off
#   tools/gallery.sh check --media
set -euo pipefail
cd "$(dirname "$0")/.."
export DISPLAY="${DISPLAY:-:0}"
mkdir -p .shots/gallery/.raw
exec 9>.shots/gallery/.raw/session.lock
flock 9
if [[ ${1:-} == join ]]; then
    exec "${GODOT:-godot}" --path . -- --dev --scenario=gallery --port=8440 --res=960x540 --only=join
fi
exec python3 -B tools/gallery.py "$@"
