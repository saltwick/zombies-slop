// Golden landings of the browser game's Blip (client/powers.js blinkTarget), for tests/test_magic_blip.gd. Only reads the browser game.
// Run from godot/: node tests/fixtures/gen_blip.mjs   writes tests/data/golden_blip_{classic,big}.json
import { readFileSync, writeFileSync } from 'node:fs';
import * as map from '../../../shared/map.js';
import { PLAYER } from '../../../shared/constants.js';
const src = readFileSync(new URL('../../../client/powers.js', import.meta.url), 'utf8');
const cut = src.slice(src.indexOf('function fits('), src.indexOf('export function createPowers')).replace('export function', 'function');
let s = 7; const rnd = () => (s = (s * 1103515245 + 12345) % 2147483648) / 2147483648, round = v => Math.round(v * 1e4) / 1e4;
const make = m => new Function('map', 'PLAYER', `const { rayWorld, solidCell, cellOf, heightAt, groundAt, ceilAt, roomAt, blocked } = map, ROOMS = map.ROOMS, RAD = .42;\n${cut}\nreturn blinkTarget;`)(m, PLAYER);
for (const id of ['classic', 'big']) {
  map.setMap(id);
  const blink = make(map), open = {}, rows = []; for (const d of map.DOORS) open[d.id] = true;
  const { W, H } = map;
  for (let i = 0; rows.length < 1200 && i < 200000; i++) {
    const x = rnd() * W * 2, z = rnd() * H * 2; if (map.solidCell(map.cellOf(x), map.cellOf(z), open)) continue;
    const y = map.heightAt(x, z); if (map.blocked(x, z, y, .42, open, .3)) continue;
    const a = rnd() * 6.283, p = (rnd() - .45) * 1.2, o = [round(x), round(y + 1.6), round(z)], d = [Math.sin(a) * Math.cos(p), Math.sin(p), Math.cos(a) * Math.cos(p)].map(v => Math.round(v * 1e6) / 1e6), out = {};
    blink(...o, ...d, 14, open, out);
    rows.push([...o, ...d, out.ok ? 1 : 0, out.climb ? 1 : 0, ...(out.ok ? [out.x, out.y, out.z].map(round) : [0, 0, 0])]);
  }
  writeFileSync(new URL(`../data/golden_blip_${id}.json`, import.meta.url), JSON.stringify(rows)); console.log(id, rows.length, rows.filter(r => r[6]).length, 'ok', rows.filter(r => r[7]).length, 'climbs');
}
