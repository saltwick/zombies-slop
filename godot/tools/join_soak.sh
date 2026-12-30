#!/bin/bash
# Guests come and go without a break while the hosts run with memory that is overwritten when freed and no thread cache, so that damage shows early: finds the crash seen once on 2026-12-30. tools/join_soak.sh [seconds=100]
# Needs a fresh tools/build.sh. Logs in .builds/soak/. An abort of a host prints "free(): ..." or "malloc_check" and its exit code is 134.
source "$(dirname "$0")/_env.sh"; cd "${SOAK_BUILD:-.builds}" || exit 1; mkdir -p soak; exe="$PWD/linux/DeadSilly.x86_64"; cd soak || exit 1; rm -f ./*.log
secs="${1:-100}"; base=${SOAK_PORT:-$((21000 + RANDOM % 8000))}
host() { # name port args
	# (libc_malloc_debug with MALLOC_CHECK_=3 is no use with a window: it aborts even an empty Godot project)
	GLIBC_TUNABLES=glibc.malloc.tcache_count=0:glibc.malloc.perturb=165:glibc.malloc.mxfast=0 timeout "$secs" "$exe" "${@:3}" -- --host --port="$2" --map="$1" --seed=5 --dev --bots=2 > "host_$1.log" 2>&1
	echo "host $1: exit $? (124 = still running at the end), $(grep -c 'somebody joined' "host_$1.log") joins, $(grep -cE 'SCRIPT ERROR' "host_$1.log") script errors"
	grep -hE 'free\(\)|malloc|corrupt|signal' "host_$1.log" | head -5
}
guests() { # port id
	local end=$((SECONDS + secs - 16)); sleep $((9 + $2 * 2))
	while ((SECONDS < end)); do timeout -s KILL $((4 + RANDOM % 10)) "$exe" --headless -- --join=ws://127.0.0.1:"$1" > "guest_$1_$2.log" 2>&1; done
}
i=0; for m in classic resort big; do
	p=$((base + i)); w=(--windowed --resolution 640x360); ((i >= ${SOAK_WINDOWS:-2})) && w=(--headless)
	host $m $p "${w[@]}" & guests $p 0 2>/dev/null & guests $p 1 2>/dev/null & i=$((i + 1))
done; wait
