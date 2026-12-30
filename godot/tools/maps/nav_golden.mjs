// Dumps path lengths of the browser game's Nav to tests/data/golden_nav_<map>.json. Reads ../server, never writes there.
// Run: node godot/tools/maps/nav_golden.mjs
import fs from 'node:fs'; import path from 'node:path'; import { fileURLToPath } from 'node:url';
const godot = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../..'), root = path.resolve(godot, '..');
const M = await import(path.join(root, 'shared/map.js')), { Nav } = await import(path.join(root, 'server/ai.js'));
fs.mkdirSync(path.join(godot, 'tests/data'), { recursive: true });
for (const id of ['classic', 'big']) {
  M.setMap(id); const out = [], doors = M.DOORS.map(d => d.id), nav = new Nav();
  for (const open of [[], doors.filter((_, i) => i % 2 === 0), doors]) {
    nav.setDoors(Object.fromEntries(open.map(d => [d, true])));
    for (const p of [M.PLAYER_SPAWNS[0], M.BOSS_SPAWN, ...M.INTERACT.filter((_, i) => i % 9 === 0).map(i => ({ x: (i.cx + .5) * 2, z: (i.cz + .5) * 2 }))]) {
      const cell = M.idx(M.cellOf(p.x), M.cellOf(p.z)), f = nav.field(cell), dist = {};
      for (let i = 0; i < f.dist.length; i += 3) if (!M.solidCell(i % M.W, (i / M.W) | 0, nav.open)) dist[i] = f.dist[i] === Infinity ? -1 : +f.dist[i].toFixed(3);
      out.push({ open, goal: cell, dist });
    }
  }
  fs.writeFileSync(path.join(godot, `tests/data/golden_nav_${id}.json`), JSON.stringify(out));
}
