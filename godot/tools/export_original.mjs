// Dumps the browser game's balance tables and maps to godot/data/original/*.json so the port starts from identical numbers.
// Run: node godot/tools/export_original.mjs   (reads ../../shared, never writes there)
import fs from 'node:fs'; import path from 'node:path'; import { fileURLToPath } from 'node:url';
const here = path.dirname(fileURLToPath(import.meta.url)), root = path.resolve(here, '../..'), out = path.join(root, 'godot/data/original'); fs.mkdirSync(out, { recursive: true });
const C = await import(path.join(root, 'shared/constants.js')), cards = await import(path.join(root, 'shared/cards.js')), gum = await import(path.join(root, 'shared/gum.js')), ice = await import(path.join(root, 'shared/ice.js')), shield = await import(path.join(root, 'shared/shield.js')), M = await import(path.join(root, 'shared/map.js'));
const w = (n, o) => fs.writeFileSync(path.join(out, n + '.json'), JSON.stringify(o, null, 1));
const plain = m => Object.fromEntries(Object.entries(m).filter(([, v]) => typeof v !== 'function').map(([k, v]) => [k, v instanceof Set ? [...v] : v]));
w('constants', plain(C)); w('cards', plain(cards)); w('gum', plain(gum)); w('ice', plain(ice)); w('shield', plain(shield));
w('handguns', C.WEAPON_IDS.filter(C.isHandgun));
const curve = {}; for (let r = 1; r <= 60; r++) curve[r] = { hp: C.zombieHp(r), llama: C.isLlamaRound(r), dummies: C.dummiesInRound(r), n: [1, 2, 4, 8].map(n => ({ players: n, total: C.zombiesInRound(r, n), alive: C.maxAlive(n, r), brutes: C.bruteCount(r, n), bossHp: C.bossHp(r, n), llamaHp: C.llamaHp(r, n) })) };
w('curves', curve);
for (const [id, d] of Object.entries(M.MAPS)) w('map_' + id, d);
// golden values for parity tests of the grid queries
for (const id of Object.keys(M.MAPS)) { M.setMap(id); const g = []; let s = 7; const rnd = () => (s = (s * 16807) % 2147483647) / 2147483647;
  for (let i = 0; i < 400; i++) { const x = rnd() * M.W * 2, z = rnd() * M.H * 2, y = rnd() * 4, a = rnd() * 6.283, p = (rnd() - .5); const d = [Math.sin(a) * Math.cos(p), Math.sin(p), Math.cos(a) * Math.cos(p)];
    g.push({ x, y, z, d, h: M.heightAt(x, z), solid: M.solidCell(M.cellOf(x), M.cellOf(z), {}), blocked: M.blocked(x, z, y, .4, {}), room: M.roomAt(x, z), ray: M.rayWorld(x, y, z, ...d, 40, {}, .05) }); } w('golden_' + id, g); }
console.log(fs.readdirSync(out));
