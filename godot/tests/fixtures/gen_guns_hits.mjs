// Rays through a small crowd, answered by targets() of ../../client/weapons.js (read as text, never run as a game). node tests/fixtures/gen_guns_hits.mjs
import fs from 'node:fs';
const js = fs.readFileSync(new URL('../../../client/weapons.js', import.meta.url), 'utf8');
const from = js.indexOf('function targets('), sph = js.indexOf('function sphere(');
const cut = (i) => { let d = 0, j = js.indexOf('{', i); for (let k = j; ; k++) { if (js[k] === '{') d++; if (js[k] === '}' && !--d) return js.slice(i, k + 1); } };
const types = { walker: [1.8, .45], hound: [1, .5], boss: [3.4, 1], bruiser: [2.4, .7], runner: [1.75, .4] };
const ZDEF = Object.fromEntries(Object.entries(types).map(([k, [height, radius]]) => [k, { height, radius }]));
const targets = new Function('ZDEF', 'ZTYPES', cut(sph) + cut(from) + ';return targets')(ZDEF, {});
let s = 7; const rnd = (a = 0, b = 1) => { s = (s * 16807) % 2147483647; return a + (b - a) * s / 2147483647; };
const rows = Array.from({ length: 40 }, (_, i) => { const type = Object.keys(types)[i % 5], k = rnd(.8, 1.3); return { type, pos: [rnd(-6, 6), rnd(0, 1), rnd(-14, -1)], yaw: rnd(-3, 3), h: types[type][0] * k, r: types[type][1] * k, s: k }; });
const zombies = new Map(rows.map((r, i) => [i, { type: r.type, pos: { x: r.pos[0], y: r.pos[1], z: r.pos[2] }, yaw: r.yaw, height: r.h, radius: r.r }]));
const rays = Array.from({ length: 300 }, (_, i) => { const o = [rnd(-3, 3), rnd(.5, 3), rnd(-1, 1)], t = rows[i % 40], g = [t.pos[0] + rnd(-.8, .8) - o[0], t.pos[1] + rnd(0, t.h * 1.1) - o[1], t.pos[2] - o[2]], l = Math.hypot(...g), d = g.map(v => v / l), len = rnd(4, 30), pad = i % 3 ? 0 : .15;
  return { o, d, len, pad, hits: targets({ zombies }, { x: o[0], y: o[1], z: o[2] }, { x: d[0], y: d[1], z: d[2] }, len, pad).map(h => [h.id, h.dist, h.head]) }; });
fs.writeFileSync(new URL('./guns_hits.json', import.meta.url), JSON.stringify({ zombies: rows, rays }));
console.log(rays.reduce((n, r) => n + r.hits.length, 0), 'hits');
