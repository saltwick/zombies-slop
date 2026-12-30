#!/bin/bash
# Makes everything a GitHub release needs in .builds/release/vVERSION/. Uploads nothing. See docs/UPDATES.md.
#   tools/release.sh 0.1.1           an update: one small patch against the kept full version
#   tools/release.sh --full 0.2.0    a new full version: both downloads, and the copy in .builds/base/ that later patches are made against. Never delete that one.
source "$(dirname "$0")/_env.sh"
make() { python3 tools/release/make.py "$@"; }
stop() { echo "STOP: $*"; exit 1; }
kind=patch; [ "$1" = --full ] && { kind=full; shift; }
v="$1"; [ $# = 1 ] || { sed -n '2,4p' "$0"; exit 2; }
base=$(make before $kind "$v") || { echo "$base"; exit 1; }
godot --version >/dev/null || stop "godot is not in the PATH"
T=$(mktemp -d .builds/release.XXXXXX); out=.builds/release/v$v; web=
end() { [ -n "$web" ] && kill "$web" 2>/dev/null; pkill -f "^$PWD/$T/" 2>/dev/null; rm -rf "$T"; }
trap end EXIT
tools/check.sh > "$T/check.log" || { tail -20 "$T/check.log"; stop "a script does not compile"; }
mkdir -p "$T/v$v" "$T/linux" "$T/windows" "$T/play"

# One after the other: Godot gives a converted scene random ids and keeps it in .godot/exported, so two exports at once can come out different.
for os in Linux Windows; do
	to="$T/${os,,}"; mode=(--export-patch $os "$to/DeadSilly.pck" --patches "$PWD/.builds/base/$base/DeadSilly.pck")
	[ $kind = full ] && { name=DeadSilly.x86_64; [ $os = Windows ] && name=DeadSilly.exe; mode=(--export-release $os "$to/$name"); }
	timeout 600 godot --headless --path . "${mode[@]}" > "$T/$os.log" 2>&1 && [ -s "$to/DeadSilly.pck" ] || { grep ERROR "$T/$os.log" | head; stop "the export for $os failed"; }
done
# One patch serves both systems because both packs are the same, byte for byte (the fingerprint too). Should an export setting ever change that, this is where it shows.
cmp -s "$T/linux/DeadSilly.pck" "$T/windows/DeadSilly.pck" || stop "the Linux and the Windows files differ, one patch cannot serve both. Give both presets in export_presets.cfg the same filters and texture formats"

if [ $kind = full ]; then
	make full "$v" "$T/v$v" "$T/linux/DeadSilly.pck" || exit 1
	for os in linux windows; do
		mkdir "$T/zip_$os"; mv "$T/$os" "$T/zip_$os/DeadSilly"; cp "tools/release/READ ME $os.txt" "$T/zip_$os/DeadSilly/READ ME.txt"; cp tools/release/LICENSES.txt "$T/zip_$os/DeadSilly/"
		make pack "$T/zip_$os/DeadSilly" "$T/v$v/DeadSilly-$os.zip" & done; wait
	[ -s "$T/v$v/DeadSilly-linux.zip" ] && [ -s "$T/v$v/DeadSilly-windows.zip" ] || stop "a zip could not be made"
	game="$T/zip_linux/DeadSilly"
else
	f=DeadSilly-$v.pck; mv "$T/linux/DeadSilly.pck" "$T/v$v/$f"
	make patch "$v" "$base" "$T/v$v" "$f" "$(sha256sum "$T/v$v/$f" | cut -c1-64)" || exit 1
	game=".builds/base/$base"
fi

# Rehearsal: the full version finds this release on a pretend GitHub, fetches it, restarts and has to reach the menu. Nothing of it touches your own saved games.
cp "$game/DeadSilly.pck" "$game/DeadSilly.x86_64" "$T/play/"; mkdir "$T/web"; cp -r "$T/v$v" "$T/web/"
python3 tools/release/web.py "$PWD/$T/web" > "$T/web.log" 2>&1 & web=$!
for i in {1..50}; do url=$(head -1 "$T/web.log"); [ -n "$url" ] && break; sleep 0.1; done
XDG_DATA_HOME="$PWD/$T/home" "$PWD/$T/play/DeadSilly.x86_64" --headless -- --update-auto --update-url="$url" > "$T/play.log" 2>&1 &
want="\[update\] $v is up"; [ $kind = full ] && want="newest $v: none"
gone=0
for i in {1..120}; do
	grep -q "$want" "$T/play.log" && break
	pgrep -f "^$PWD/$T/play/" > /dev/null && gone=0 || gone=$((gone + 1))
	[ $gone -gt 4 ] && break # it crashed or left: no use waiting
	sleep 0.5
done
grep -q "$want" "$T/play.log" || { tail -20 "$T/play.log"; stop "the rehearsal failed, $v does not reach the menu"; }
grep -E "SCRIPT ERROR|Parse Error" "$T/play.log" && stop "the rehearsal showed script errors"
echo "rehearsal: $(grep -oE "\[update\] .*(is up|: (none|patch))" "$T/play.log" | sed 's/\[update\] //' | paste -sd';')"

mkdir -p .builds/release
if [ $kind = full ]; then
	mkdir -p ".builds/base/$v"; cp "$game/DeadSilly.pck" "$game/DeadSilly.x86_64" "$T/v$v/version.json" ".builds/base/$v/" && chmod a-w ".builds/base/$v"/* || stop "could not keep the full version in .builds/base/$v"
fi
repo=$(python3 -c 'import json; print(json.load(open("data/updates.json"))["github"])')
{ echo "Already have the game? It updates itself the next time you start it."; echo
if [ $kind = full ]; then echo "New here, or told to download the whole game: take the zip for your system below, unpack it, start DeadSilly."
else echo "New here? Download the game from [version $base](https://github.com/$repo/releases/tag/v$base), it fetches this update by itself."; fi; } > ".builds/release/v$v.md"
mv "$T/v$v" "$out"
git rev-parse HEAD > "$out.commit" 2>/dev/null # tools/publish.sh compares: the tag has to show what was released
echo; ls -lh "$out" | tail -n +2 | awk '{print "  " $5 "  " $9}'
echo "Ready in $out. Nothing was uploaded. To publish: tools/publish.sh $v   (first only as a draft: tools/publish.sh --draft $v)"
