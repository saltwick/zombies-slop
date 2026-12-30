#!/bin/bash
# Does the Linux build start, and can a second copy of it join? tools/build_check.sh   Pictures and logs in .builds/check/
source "$(dirname "$0")/_env.sh"; cd .builds; mkdir -p check; exe="$PWD/linux/DeadSilly.x86_64"; cd check || exit 1; rm -f host.log join.log solo.log
port=$((20000 + RANDOM % 9000))
timeout 22 "$exe" --windowed --resolution 1280x720 -- --host --port=$port --map=resort --seed=5 > host.log 2>&1 &
timeout 22 "$exe" --headless -- --quick --map=classic --seed=5 > solo.log 2>&1 &
sleep 5; timeout 12 "$exe" --headless -- --join=ws://127.0.0.1:$port > join.log 2>&1 &
wait; grep -h 'somebody joined' host.log || echo "NOBODY JOINED"; for f in host solo join; do echo "$f: $(grep -cE 'SCRIPT ERROR|Parse Error|Failed to' $f.log) errors, $(wc -l < $f.log) lines"; done
