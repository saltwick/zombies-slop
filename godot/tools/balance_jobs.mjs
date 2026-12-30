// Which games tools/balance.sh plays: writes jobs0..n into a folder, one game (JSON) per line. node tools/balance_jobs.mjs <folder> <processes> [set] [key=value ...]
import { writeFileSync } from 'node:fs';
const [dir, procs, ...words] = process.argv.slice(2);
const SCHOOLS = ['fire', 'ice', 'lightning', 'holy', 'toon', 'shield'];
const PLANS = ['pistol', 'wall', 'box', 'toys', 'mixed', ...SCHOOLS];
const PEOPLE = ['wall', 'ice', 'mixed', 'box', 'fire', 'pistol', 'lightning', 'holy', 'mixed', 'toon'];
const SETS = {
	standard: { map: ['classic'], difficulty: ['normal'], players: [2], skill: ['average'], plan: ['team'], seeds: 8 },
	quick: { map: ['classic'], difficulty: ['normal'], players: [1, 2], skill: ['average'], plan: ['mixed'], seeds: 6 },
	teams: { map: ['classic'], difficulty: ['casual', 'normal', 'overtime'], players: [1, 2, 4], skill: ['new', 'average', 'good'], plan: ['team'], seeds: 10 },
	plans: { map: ['classic'], difficulty: ['normal'], players: [2], skill: ['average', 'good'], plan: PLANS, seeds: 8 },
	maps: { map: ['classic', 'big', 'resort'], difficulty: ['normal'], players: [2, 4], skill: ['average'], plan: ['team'], seeds: 8 },
};
const set = SETS[words.find(w => SETS[w])] ?? SETS.standard;
const o = { ...set, rounds: 40 };
for (const w of words) {
	const [k, v] = w.split('=');
	if (v === undefined) { if (!SETS[k]) { console.error(`what is "${k}"?`); process.exit(1); } continue; }
	if (['seeds', 'rounds', 'from', 'purse', 'first'].includes(k)) o[k] = +v;
	else if (['map', 'difficulty', 'players', 'skill', 'plan'].includes(k)) o[k] = v === 'schools' ? SCHOOLS : v.split(',').map(x => k === 'players' ? +x : x);
	else { console.error(`what is "${k}"?`); process.exit(1); }
}
const jobs = [];
for (let s = 0; s < o.seeds; s++)
	for (const map of o.map) for (const difficulty of o.difficulty) for (const players of o.players) for (const skill of o.skill) for (const plan of o.plan) {
		// "team" = different people together, another mix for every seed; a+b names each one
		const plans = plan === 'team' ? [...PEOPLE.slice(s * 3 % 10), ...PEOPLE.slice(0, s * 3 % 10)].slice(0, players) : plan.split('+');
		const j = { map, difficulty, seed: (o.first ?? 1) + s, players, skill, plans, plan, rounds: o.rounds };
		if (o.from) { j.from = o.from; j.purse = o.purse ?? 0; }
		jobs.push(j);
	}
const files = Array.from({ length: Math.min(+procs, jobs.length) }, () => []);
jobs.forEach((j, i) => files[i % files.length].push(JSON.stringify(j)));
files.forEach((f, i) => writeFileSync(`${dir}/jobs${i}`, f.join('\n') + '\n'));
console.log(`${jobs.length} games in ${files.length} processes`);
