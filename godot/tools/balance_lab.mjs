// The shooting range of the balance bots: fixed builds of a round against an endless crowd. tools/balance.sh lab <what>
// node tools/balance_lab.mjs jobs <folder> <processes> <guns|schools|spells|glow|perks|mods|sigs> [round=25] [seeds=4] [skill=average] [secs=90] [crowd=22] | report <file>
import { readFileSync, writeFileSync } from 'node:fs';
const read = t => JSON.parse(readFileSync(new URL(`../data/${t}.json`, import.meta.url)));
const [mode, ...rest] = process.argv.slice(2);
const W = read('weapons'), S = read('schools'), T = Object.keys(read('tiers')), SP = read('spells'), blip = read('blip').tree;
const tier = t => T.indexOf(t);
const FULL = ['crowd_pleaser', 'needle', 'fifth_bang', 'ricochet'];
const GOOD = { hitscan: FULL, projectile: ['crowd_pleaser', 'overtime', 'nosy', 'mercy_rule'], flame: ['crowd_pleaser', 'overtime', 'mercy_rule', 'vampire'], melee: ['crowd_pleaser', 'mercy_rule', 'hot_sauce', 'vampire'], shield: ['crowd_pleaser', 'mercy_rule', 'hot_sauce', 'vampire'], cards: ['crowd_pleaser', 'mercy_rule', 'vampire', 'pinata'] };
const slots = id => W[id].mods ?? 1;
const gun = (id, t, n = 9, pap = true) => ({ id, tier: Math.max(tier(t), tier(W[id].native)), pap, el: pap ? 'fire' : '', mods: (GOOD[W[id].kind] ?? FULL).filter(m => (W[id].mag ?? 1) >= 4 || m !== 'overtime').slice(0, Math.min(n, slots(id))) });
const school = (s, n = 99) => ({ [s]: { spells: S[s].spells, ups: [] } });
const P = ['jug', 'dtap', 'speed', 'stam'];
const BASE = { guns: [gun('ak', 'epic', 2)], perks: P };
// what people hold by that round: gun and snacks
const BY_ROUND = r => r < 10 ? { guns: [gun('ak', 'uncommon', 0, false)], perks: ['jug'] } : r < 22 ? { guns: [gun('ak', 'epic', 2, false)], perks: ['jug', 'speed', 'dtap'] } : { guns: [gun('ak', 'unreal')], perks: P };
const one = (id, glow = []) => ({ schools: { [SP[id].school]: { spells: [id], ups: [] } }, glow });
function builds(what, round = 25) {
	const out = {};
	if (what === 'guns') {
		for (const id in W) if (W[id].kind && id !== 'golden') out[`${id} native`] = { guns: [gun(id, W[id].native, 1)], perks: P };
		for (const id in W) if (W[id].kind && id !== 'golden') out[`${id} unreal`] = { guns: [gun(id, 'unreal')], perks: P };
		for (const id of ['pistol', 'smg', 'shotgun', 'rifle', 'ak']) out[`${id} bananas`] = { guns: [gun(id, 'bananas')], perks: P };
	} else if (what === 'schools') {
		out['gun only'] = { guns: [gun('ak', 'unreal')], perks: P };
		out['ak plain'] = { guns: [gun('ak', 'uncommon', 0, false)], perks: P };
		for (const s in S) { // same purse: a school with everything and a plain gun
			out[`${s} full`] = { guns: [gun('ak', 'uncommon', 0, false)], perks: ['jug', 'mana', 'speed', 'stam'], schools: school(s) };
		}
	} else if (what === 'spells') { // one spell and the gun of that round, then the same with its unhinged glow-up
		const G = read('glowups');
		out['gun only'] = BY_ROUND(round);
		if (round === 15) out['fireball + quick study x4'] = { ...BY_ROUND(round), ...one('fireball', Array(4).fill('quick_study')) };
		if (round === 15) out['fireball + quick study x8'] = { ...BY_ROUND(round), ...one('fireball', Array(8).fill('quick_study')) };
		for (const id in SP) if (id[0] !== '_' && !SP[id].off) out[id] = { ...BY_ROUND(round), ...one(id) };
		for (const [g, r] of Object.entries(G)) if (r.spell && r.rarity === 'unhinged') out[`${r.spell} + ${g}`] = { ...BY_ROUND(round), ...one(r.spell, [g]) };
	} else if (what === 'perks') {
		out.none = { guns: [gun('ak', 'epic', 2)], perks: ['jug'], schools: school('fire', 2) };
		for (const k in read('perks')) if (k[0] !== '_') out[k] = { ...out.none, perks: ['jug', k].filter((x, i) => k !== 'jug' || i) };
	} else if (what === 'mods') {
		for (const base of ['ak', 'pistol', 'shotgun', 'rifle', 'minigun', 'crossbow']) {
			const g = { ...gun(base, 'epic', 0) };
			out[`${base}: none`] = { guns: [g], perks: P };
			for (const [m, r] of Object.entries(read('mods'))) if (r.kinds?.includes(W[base].kind) && r.pool !== false && (W[base].mag ?? 1) >= (r.min_mag ?? 0)) out[`${base}: ${m}`] = { guns: [{ ...g, mods: [m] }], perks: P };
		}
	} else if (what === 'glow') {
		const G = read('glowups'), of = { handgun: 'pistol', smg: 'smg', shotgun: 'shotgun', rifle: 'ak', lmg: 'minigun', launcher: 'crossbow', melee: 'blade', special: 'shield' };
		for (const [id, r] of Object.entries(G)) if (r.rarity) {
			const n = r.requires ?? {}, base = structuredClone(BASE);
			if (n.class) base.guns = [gun(of[n.class.find(c => of[c])], 'epic', 2)];
			const s = n.school ?? (r.spell ? SP[r.spell].school : n.any_school ? 'fire' : null);
			if (r.spell) base.schools = one(r.spell).schools; else if (s) base.schools = { [s]: { spells: S[s].spells, ups: [] } };
			const key = `${base.guns[0].id}${r.spell ? '+' + r.spell : s ? '+' + s : ''}`;
			out[`${key}: none`] = base;
			out[`${key}: ${id} (${r.rarity})`] = { ...base, glow: [id] };
		}
	} else { console.error('guns, schools, spells, perks, mods or glow'); process.exit(1); }
	return out;
}
if (mode === 'jobs') {
	const [dir, procs, what, ...kv] = rest;
	const o = { round: 25, seeds: 4, secs: 90, crowd: 22, skill: 'average', only: '', ...Object.fromEntries(kv.map(x => x.split('='))) };
	const jobs = [];
	for (let s = 1; s <= +o.seeds; s++) for (const [label, build] of Object.entries(builds(what, +o.round))) if (label.includes(o.only))
		jobs.push({ map: 'classic', difficulty: 'normal', seed: s, players: +(o.players ?? 1), skill: o.skill, plans: ['wall'], label, build, lab: { round: +o.round, secs: +o.secs, crowd: +o.crowd } });
	const files = Array.from({ length: Math.min(+procs, jobs.length) }, () => []);
	jobs.forEach((j, i) => files[i % files.length].push(JSON.stringify(j)));
	files.forEach((f, i) => writeFileSync(`${dir}/jobs${i}`, f.join('\n') + '\n'));
	console.log(`${jobs.length} runs in ${files.length} processes`);
} else {
	const all = readFileSync(rest[0], 'utf8').split('\n').filter(Boolean).map(l => JSON.parse(l)), by = new Map();
	for (const r of all) by.set(r.opts.label, [...(by.get(r.opts.label) ?? []), r]);
	const avg = a => a.reduce((x, y) => x + y, 0) / a.length, hp = r => r.row, f = (x, d = 1) => Number.isFinite(x) ? x.toFixed(d) : '-';
	const rows = [...by].map(([k, l]) => {
		const min = l[0].opts.lab.secs / 60, dmg = r => r.row.gun + r.row.spell + r.row.effect + r.row.melee + r.row.nade;
		const kills = l.map(r => r.kills / min), m = avg(kills), sd = Math.sqrt(avg(kills.map(x => (x - m) ** 2)));
		const src = {}; for (const r of l) for (const s in r.source) src[s] = (src[s] ?? 0) + r.source[s];
		const tot = Object.values(src).reduce((a, b) => a + b, 0);
		return { k, m, frozen: avg(l.map(r => (r.row.frozen ?? 0) / min)), se: sd / Math.sqrt(l.length), hurt: avg(l.map(r => r.row.hurt / r.hp / min)), ttk: avg(l.map(r => (r.row.ttk.walker?.[1] ?? 0) / Math.max(1, r.row.ttk.walker?.[0] ?? 1))), brute: avg(l.map(r => (r.row.ttk.brute?.[1] ?? 0) / Math.max(1, r.row.ttk.brute?.[0] ?? 1))), part: ['gun', 'spell', 'effect'].map(p => 100 * avg(l.map(r => r.row[p] / Math.max(1, dmg(r))))), shots: avg(l.map(r => r.row.shots / Math.max(1, r.kills))), top: Object.entries(src).sort((a, b) => b[1] - a[1]).slice(0, 4).map(([s, v]) => `${s} ${f(100 * v / tot, 0)}`).join(', ') };
	});
	const base = k => rows.find(r => r.k === `${k.split(': ')[0]}: none`) ?? rows.find(r => r.k === 'none' || r.k === 'gun only');
	const groups = new Map(); for (const r of rows) { const g = r.k.includes(': ') ? r.k.split(': ')[0] : ''; groups.set(g, [...(groups.get(g) ?? []), r]); }
	console.log(`round ${all[0].opts.lab.round}, crowd ${all[0].opts.lab.crowd}, ${all[0].opts.skill}: kills a minute (+- error), frozen a minute, against the plain build, whole health bars lost a minute, seconds for a runner / brute, shots a kill, damage from guns / spells / effects, biggest sources`);
	const w = Math.max(...rows.map(r => r.k.length));
	for (const l of groups.values()) for (const r of l.sort((a, b) => b.m - a.m)) {
		const b = base(r.k);
		console.log(r.k.padEnd(w), f(r.m).padStart(6), `+-${f(r.se)}`.padStart(6), f(r.frozen).padStart(6), (b ? `x${f(r.m / b.m, 2)}` : '').padStart(6), f(r.hurt, 2).padStart(6), (b ? `x${f(r.hurt / b.hurt, 2)}` : '').padStart(6), f(r.brute).padStart(6), f(r.shots).padStart(6), r.part.map(x => f(x, 0).padStart(4)).join(''), ' ', r.top);
	}
}
