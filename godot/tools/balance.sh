#!/bin/bash
# Bots play whole games in the headless sim, many seeds in parallel (JOBS, at most 4), and a report comes out. docs/BALANCE.md explains the columns.
# tools/balance.sh                       the standard run, about a minute
# tools/balance.sh quick|teams|plans|maps      which games: see tools/balance_jobs.mjs
# tools/balance.sh lab guns|schools|spells|perks|mods|glow [round=25] [players=4] [seeds=4] [skill=good] [only=pistol]     fixed builds against an endless crowd
# Further words: map=classic,big difficulty=normal players=1,2 skill=good plan=pistol,ice seeds=8 rounds=40 from=20 purse=60000   change the set
# patch=file.json       try numbers without touching data/: {"difficulty": {"normal": {"toughness": 1.2}}}
# out=name              keep the raw results as .shots/balance/name.jsonl (default: last). Report again: node tools/balance_report.mjs .shots/balance/name.jsonl [rounds]
source "$(dirname "$0")/_env.sh"; import
D=$(mktemp -d); trap 'rm -r "$D"' EXIT
name=last; patch=(); words=()
for w in "$@"; do case "$w" in out=*) name="${w#out=}";; patch=*) patch=(--patch="${w#patch=}");; *) words+=("$w");; esac; done
J=${JOBS:-4}; ((J > 4)) && J=4
report=(tools/balance_report.mjs)
if [ "${words[0]}" = lab ]; then report=(tools/balance_lab.mjs report); node tools/balance_lab.mjs jobs "$D" "$J" "${words[@]:1}" || exit 1
else node tools/balance_jobs.mjs "$D" "$J" "${words[@]}" || exit 1; fi
mkdir -p .shots/balance
pids=()
for f in "$D"/jobs*; do
	timeout "${T:-1800}" godot --headless --path . res://tests/balance/balance_run.tscn -- --jobs="$f" --out="${f/jobs/out}" "${patch[@]}" > "${f/jobs/log}" 2>&1 & pids+=($!)
done
bad=0; for p in "${pids[@]}"; do wait "$p" || bad=1; done
grep -hE "SCRIPT ERROR|Parse Error" -A 2 "$D"/log* | sort | uniq -c | sort -rn | head -12
cat "$D"/out* > ".shots/balance/$name.jsonl"
node "${report[@]}" ".shots/balance/$name.jsonl"
exit $bad
