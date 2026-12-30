// Tables out of the raw results of tools/balance.sh. node tools/balance_report.mjs file.jsonl [rounds] [plans] [glow] [bugs] ; without words: all short ones
import { readFileSync } from 'node:fs';
const [file, ...want] = process.argv.slice(2);
const games = readFileSync(file, 'utf8').split('\n').filter(Boolean).map(l => JSON.parse(l));
const on = w => want.length === 0 || want.includes(w);
const sum = a => a.reduce((x, y) => x + y, 0), avg = a => a.length ? sum(a) / a.length : NaN;
const mid = a => { const b = [...a].sort((x, y) => x - y); return b.length ? (b[(b.length - 1) >> 1] + b[b.length >> 1]) / 2 : NaN; };
const f = (x, d = 0) => Number.isFinite(x) ? x.toFixed(d) : '-';
const table = (head, rows) => {
	const w = head.map((h, i) => Math.max(String(h).length, ...rows.map(r => String(r[i]).length)));
	for (const r of [head, ...rows]) console.log(r.map((c, i) => i ? String(c).padStart(w[i]) : String(c).padEnd(w[i])).join('  '));
	console.log();
};
const group = (list, key) => { const m = new Map(); for (const g of list) { const k = key(g); m.has(k) ? m.get(k).push(g) : m.set(k, [g]); } return m; };
const name = g => { const o = g.opts; return `${o.map} ${o.difficulty} ${o.players}p ${o.skill} ${o.plan ?? o.plans.join('+')}`; };

if (on('ends')) {
	console.log(`${games.length} games, ${f(sum(games.map(g => g.secs)) / 3600, 1)} hours of play in ${f(sum(games.map(g => g.ms)) / 1000)} s of computing\n`);
	table(['game', 'n', 'round', 'low', 'high', 'minutes', 'downs', 'unspent', 'gun%', 'spell%', 'effect%', 'melee%', 'dry s'], [...group(games, name)].map(([k, l]) => {
		const part = p => sum(l.flatMap(g => g.rounds.map(r => r[p]))), all = ['gun', 'spell', 'effect', 'melee', 'nade'].map(part).reduce((a, b) => a + b, 0);
		const ends = l.map(g => g.round);
		return [k, l.length, f(mid(ends), 1), Math.min(...ends), Math.max(...ends), f(avg(l.map(g => g.secs)) / 60), f(avg(l.map(g => sum(g.people.map(p => p.downs)))), 1), f(avg(l.flatMap(g => g.people.map(p => p.points)))),
			...['gun', 'spell', 'effect', 'melee'].map(p => f(100 * part(p) / all)), f(avg(l.map(g => sum(g.rounds.map(r => r.dry)) / g.opts.players)))];
	}));
}
if (on('rounds')) for (const [k, l] of group(games, g => `${g.opts.map} ${g.opts.difficulty} ${g.opts.players}p ${g.opts.skill}`)) {
	console.log(k);
	const last = Math.max(...l.map(g => g.round)), rows = [];
	for (let r = 1; r <= last; r++) {
		const rs = l.flatMap(g => g.rounds.filter(x => x.r === r).map(x => ({ ...x, p: g.opts.players, end: g.round === r && g.why === 'over' })));
		if (!rs.length) continue;
		const done = rs.filter(x => !x.end), t = ty => { const n = sum(rs.map(x => x.ttk[ty]?.[0] ?? 0)); return n ? `${f(sum(rs.map(x => x.ttk[ty]?.[1] ?? 0)) / n, 1)}s/${f(sum(rs.map(x => x.ttk[ty]?.[2] ?? 0)) / n, 1)}` : '-'; };
		const all = sum(rs.map(x => x.gun + x.spell + x.effect + x.melee + x.nade)) || 1;
		rows.push([r, rs.length, rs.filter(x => x.end).length, f(avg(done.map(x => x.secs))), f(avg(done.map(x => x.held))), f(avg(rs.map(x => x.n))), f(avg(rs.map(x => x.alive_avg))), f(avg(rs.map(x => x.downs / x.p)), 2), f(avg(rs.map(x => x.earned / x.p))), f(avg(rs.map(x => x.spent / x.p))),
			f(mid(rs.flatMap(x => x.unspent))), t('walker'), t('runner'), t('brute'), ...['gun', 'spell', 'effect'].map(p => f(100 * sum(rs.map(x => x[p])) / all)), f(100 * sum(rs.map(x => x.wasted)) / (all + sum(rs.map(x => x.wasted)))), f(avg(rs.map(x => x.dry / x.p)), 1), f(100 * avg(rs.map(x => x.ran / x.p / Math.max(1, x.secs))))]);
	}
	table(['round', 'n', 'ended', 'secs', 'held', 'zombies', 'alive', 'downs', 'earned', 'spent', 'purse', 'walker', 'runner', 'brute', 'gun%', 'spell%', 'effect%', 'waste%', 'dry s', 'run%'], rows);
}
if (on('firsts')) {
	const keys = ['door', 'wallbuy', 'poweron', 'perk', 'altar', 'mod', 'tier', 'wash'];
	console.log('first time, round (minute)');
	table(['game', ...keys], [...group(games, g => `${g.opts.map} ${g.opts.difficulty} ${g.opts.players}p ${g.opts.skill}`)].map(([k, l]) => [k, ...keys.map(x => { const a = l.map(g => g.firsts[x]).filter(Boolean); return a.length ? `${f(mid(a.map(v => v[0])), 1)} (${f(mid(a.map(v => v[1])) / 60, 1)})` : '-'; })]));
}
if (want.includes('risk')) { // how a game gets harder: downs a player and lost games in each round, all games together
	const rows = [];
	for (let r = 1; r <= Math.max(...games.map(g => g.round)); r++) {
		const l = games.flatMap(g => g.rounds.filter(x => x.r === r).map(x => ({ ...x, p: g.opts.players, end: g.round === r && g.why === 'over' })));
		if (l.length) rows.push([r, l.length, l.filter(x => x.end).length, f(avg(l.map(x => x.downs / x.p)), 2), f(avg(l.map(x => x.hurt / x.p))), f(avg(l.map(x => x.alive_avg))), f(Math.max(...l.map(x => x.alive_max))), f(avg(l.filter(x => !x.end).map(x => x.secs))), f(Math.max(...l.map(x => x.secs))), f(mid(l.flatMap(x => x.unspent)))]);
	}
	table(['round', 'n', 'ended', 'downs', 'hurt', 'alive', 'most', 'secs', 'longest', 'purse'], rows);
}
if (want.includes('glow')) {
	const all = new Map();
	for (const l of group(games, name).values()) { const m = avg(l.map(g => g.round)); for (const g of l) for (const p of g.people) for (const id of p.glow) { const k = id.split('@')[0]; all.set(k, [...(all.get(k) ?? []), g.round - m]); } }
	console.log('glow-up: how much longer games lasted that had it (survivors get more cards: compare within the column)');
	table(['card', 'n', 'rounds'], [...all].sort((a, b) => avg(b[1]) - avg(a[1])).map(([k, a]) => [k, a.length, f(avg(a), 1)]));
}
if (want.includes('source')) for (const [k, l] of group(games, g => g.opts.plan ?? g.opts.plans.join('+'))) {
	const m = {}; for (const g of l) for (const s in g.source) m[s] = (m[s] ?? 0) + g.source[s];
	const t = sum(Object.values(m)); console.log(k.padEnd(12), Object.entries(m).sort((a, b) => b[1] - a[1]).slice(0, 9).map(([s, v]) => `${s} ${f(100 * v / t)}%`).join(' · '));
}
if (want.includes('bugs')) for (const key of ['downs', 'hurt_by', 'stuck', 'failed']) {
	const m = {}; for (const g of games) for (const s in g[key]) m[`${g.opts.map} ${s}`] = (m[`${g.opts.map} ${s}`] ?? 0) + g[key][s];
	console.log(key, Object.entries(m).sort((a, b) => b[1] - a[1]).slice(0, 25).map(([s, v]) => `${s}: ${v}`).join(', '), '\n');
}
if (want.includes('log')) for (const g of games.slice(0, 3)) for (const p of g.people) console.log(name(g), 'seed', g.opts.seed, 'end', g.round, p.main.id, JSON.stringify(p.casts), JSON.stringify(p.no), '\n  ' + p.log.map(l => `${l[0]}:${l[2]}${l[3] ? ' ' + l[3] : ''}`).join(', '), '\n');
const odd = games.filter(g => g.why !== 'over'); if (odd.length) console.log('not played to the end:', [...group(odd, g => g.why)].map(([k, l]) => `${k} ${l.length} (${l.slice(0, 5).map(g => `${name(g)} seed ${g.opts.seed} round ${g.round}`).join('; ')})`).join(', '));
