// Dumps the browser game's balance tables to godot/data/original/*.json so the port starts from identical numbers.
// Run: node godot/tools/export_original.mjs   (reads ../../shared, never writes there)
import fs from 'node:fs'; import path from 'node:path'; import { fileURLToPath } from 'node:url';
const here = path.dirname(fileURLToPath(import.meta.url)), root = path.resolve(here, '../..'), out = path.join(root, 'godot/data/original'); fs.mkdirSync(out, { recursive: true });
const C = await import(path.join(root, 'shared/constants.js')), cards = await import(path.join(root, 'shared/cards.js')), gum = await import(path.join(root, 'shared/gum.js')), ice = await import(path.join(root, 'shared/ice.js')), shield = await import(path.join(root, 'shared/shield.js'));
const w = (n, o) => fs.writeFileSync(path.join(out, n + '.json'), JSON.stringify(o, null, 1));
const plain = m => Object.fromEntries(Object.entries(m).filter(([, v]) => typeof v !== 'function').map(([k, v]) => [k, v instanceof Set ? [...v] : v]));
w('constants', plain(C)); w('cards', plain(cards)); w('gum', plain(gum)); w('ice', plain(ice)); w('shield', plain(shield));
w('handguns', C.WEAPON_IDS.filter(C.isHandgun));
const curve = {}; for (let r = 1; r <= 60; r++) curve[r] = { hp: C.zombieHp(r), llama: C.isLlamaRound(r), dummies: C.dummiesInRound(r), n: [1, 2, 4, 8].map(n => ({ players: n, total: C.zombiesInRound(r, n), alive: C.maxAlive(n, r), brutes: C.bruteCount(r, n), bossHp: C.bossHp(r, n), llamaHp: C.llamaHp(r, n) })) };
w('curves', curve);
console.log(fs.readdirSync(out));
