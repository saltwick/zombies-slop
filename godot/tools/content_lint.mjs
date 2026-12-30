// Checks the designer tables against each other and against the vocabulary in docs/CONTENT.md.
// Run: node godot/tools/content_lint.mjs [--report]     exit code 1 on errors
import fs from 'node:fs'; import path from 'node:path'; import { fileURLToPath } from 'node:url';
const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const errors = [], warnings = [];
const err = (where, what) => errors.push(`${where}: ${what}`), warn = (where, what) => warnings.push(`${where}: ${what}`);
const has = f => fs.existsSync(path.join(root, f));

// JSON.parse silently keeps the last of two equal keys, so look for repeats in the text. Good enough for our one-object-per-line style.
function load(name, required = true) {
  const f = `data/${name}.json`;
  if (!has(f)) { if (required) err(f, 'missing'); return {}; }
  const text = fs.readFileSync(path.join(root, f), 'utf8');
  try {
    repeats(text, f);
    return JSON.parse(text);
  } catch (e) { err(f, e.message); return {}; }
}
function repeats(text, f) {
  const stack = []; let i = 0;
  while (i < text.length) {
    const c = text[i];
    if (c === '{') stack.push(new Set()); else if (c === '[') stack.push(null); else if (c === '}' || c === ']') stack.pop();
    else if (c === '"') {
      let j = i + 1; while (text[j] !== '"') j += text[j] === '\\' ? 2 : 1;
      const word = text.slice(i + 1, j); i = j;
      const top = stack[stack.length - 1];
      if (top && /^\s*:/.test(text.slice(j + 1, j + 20))) { if (top.has(word)) err(f, `"${word}" twice in one object`); top.add(word); }
    }
    i++;
  }
}

// ---- vocabulary from the document ----
const doc = fs.readFileSync(path.join(root, 'docs/CONTENT.md'), 'utf8');
const ticks = cell => [...cell.matchAll(/`([^`]+)`/g)].flatMap(m => m[1].split(/[\s,]+/)).filter(Boolean);
function table(mark) {
  const at = doc.indexOf(`<!-- lint:${mark} -->`); if (at < 0) { err('CONTENT.md', `no table ${mark}`); return []; }
  const rows = []; for (const line of doc.slice(at).split('\n').slice(1)) { if (!line.startsWith('|')) { if (rows.length) break; continue; } rows.push(line.split('|').slice(1, -1).map(s => s.trim())); }
  return rows.slice(2);
}
const names = mark => new Set(table(mark).flatMap(r => ticks(r[0])));
const STATS = names('stats'), EVENTS = names('events'), COMMON = names('common'), OF = names('of');
const CONDS = new Set([...names('conditions')].map(c => c.split(':')[0]));
const ACTIONS = new Map(table('actions').flatMap(r => ticks(r[0]).map(a => [a, new Set(ticks(r[1]))])));

// ---- tables ----
const T = Object.fromEntries(['perks', 'mods', 'signatures', 'glowups', 'schools', 'spells', 'blip', 'weapons', 'statuses', 'surfaces', 'tiers', 'powerups', 'gloves', 'drinks'].map(n => [n, load(n)]));
const reactions = load('reactions'), known = load('stats', false), renames = load('renames', false), economy = load('economy');
const TIERS = ['common', 'uncommon', 'rare', 'epic', 'unreal', 'bananas'], CLASSES = new Set(Object.values(T.weapons).map(w => w.class).filter(Boolean)), KINDS = new Set(Object.values(T.weapons).map(w => w.kind).filter(Boolean));
const SURF = new Set(Object.keys(T.surfaces)), STATUS = new Set(Object.keys(T.statuses)), SUMMONS = new Set(['cutout', 'bread', 'goose', 'bees', 'storm']), DROPS = new Set(['coins', 'candy', 'powerup', 'banana', ...Object.keys(T.powerups)]);
const TARGETS = new Set(['projectile', 'spot', 'paint', 'self', 'ally', 'dash', 'charge', 'roll', 'line', 'lock', 'stance', 'ride', 'strip', 'wall', 'luck', 'ward', 'near']), ELEMENTS = new Set(['fire', 'ice', 'shock', 'holy', 'toon', 'wind', 'water']);
const TAGS = new Set(['gun', 'bullet', 'explosive', 'melee', 'knife', 'blade', 'toss', 'grenade', 'ability', 'surface', 'dot', 'reaction', 'slam', 'stomp', 'underdog', 'self', 'fall', 'zombie', 'spit', 'boss', 'blip', 'altar', 'door', 'perk', 'box', 'bench', 'wash', 'crate', '$class', 'flame', 'card', 'shield',
  ...ELEMENTS, ...CLASSES, ...Object.keys(T.weapons), ...Object.keys(T.schools), ...Object.keys(T.spells), ...SURF, ...STATUS]);
const icons = new Set(has('assets/icons') ? fs.readdirSync(path.join(root, 'assets/icons')).filter(f => f.endsWith('.svg')).map(f => f.slice(0, -4)) : []), noIcon = new Set();
const used = { stats: new Set(), events: new Set(), actions: new Set(), conds: new Set() };

function condition(where, c) {
  for (const one of c.split('|')) {
    const [name, v] = one.replace(/^!/, '').split(':'); used.conds.add(name);
    if (!CONDS.has(name) && !STATUS.has(name)) err(where, `unknown condition ${one}`);
    if (name === 'me_on' && !SURF.has(v)) err(where, `unknown surface ${v}`);
    if (name === 'buffed' && !STATS.has(v)) err(where, `unknown stat ${v}`);
    if (['near', 'above', 'spent', 'fell', 'bodies', 'zombie_within'].includes(name) && !(Number(v) > 0)) err(where, `${name} needs a number`);
  }
}
function effect(where, e) {
  const isStat = 'stat' in e && !('hook' in e);
  if (!isStat && !('hook' in e)) return err(where, 'neither stat nor hook');
  if (e.tag && e.stat !== 'spell_trick' && !TAGS.has(e.tag)) err(where, `unknown tag ${e.tag}`);
  if (e.stat) { used.stats.add(e.stat); if (!STATS.has(e.stat)) err(where, `unknown stat ${e.stat}`); if ((e.add === undefined) === (e.mul === undefined)) err(where, 'needs exactly one of add and mul'); }
  if (isStat) { for (const k of Object.keys(e)) if (!['stat', 'tag', 'add', 'mul'].includes(k)) err(where, `stat effect with ${k}`); return; }
  used.events.add(e.hook); used.actions.add(e.do);
  if (!EVENTS.has(e.hook)) err(where, `unknown event ${e.hook}`);
  const params = ACTIONS.get(e.do); if (!params) return err(where, `unknown action ${e.do}`);
  if ((e.do === 'scale') !== (e.hook === 'pre')) err(where, 'scale belongs in pre and only scale does');
  for (const c of [].concat(e.if ?? [])) condition(where, c);
  for (const [k, v] of Object.entries(e)) {
    const base = k.replace(/_per$/, '');
    if (!COMMON.has(k) && !params.has(base)) err(where, `${e.do} has no parameter ${k}`);
    if (k.endsWith('_per')) { if (!OF.has(v.of)) err(where, `unknown of ${v.of}`); if (!(v.max > 0)) err(where, `${k} without max`); }
    if (typeof v === 'number' && !Number.isFinite(v)) err(where, `${k} is not a number`);
  }
  if (e.k !== undefined && e.power !== undefined && e.do !== 'status') err(where, 'k and power together');
  if (['explode', 'chain'].includes(e.do) && e.k === undefined && e.power === undefined) err(where, 'no damage: k or power');
  if (e.power !== undefined && ['explode', 'chain'].includes(e.do) && !['hit', 'kill', 'impact'].includes(e.hook)) err(where, `power needs a hit, ${e.hook} has none`);
  if (e.chance !== undefined && !(e.chance > 0 && e.chance <= 1)) err(where, 'chance outside 0..1');
  if (e.do === 'status' && !STATUS.has(e.id)) err(where, `unknown status ${e.id}`);
  if (e.status && !STATUS.has(e.status)) err(where, `unknown status ${e.status}`);
  if ((e.id === 'burning' || e.status === 'burning') && !e.dot) err(where, 'burning without dot');
  const st = T.statuses[e.id ?? e.status]; if (st && e.secs > st.max) err(where, `${e.secs} s is over the status limit ${st.max}`);
  if (e.do === 'surface' && !SURF.has(e.kind)) err(where, `unknown surface ${e.kind}`);
  if (e.do === 'summon' && !SUMMONS.has(e.what)) err(where, `unknown summon ${e.what}`);
  if (e.do === 'summon' && !e.max) err(where, 'summon without max');
  if (e.do === 'drop' && !DROPS.has(e.kind)) err(where, `unknown drop ${e.kind}`);
  if (e.do === 'cast' && e.spell !== 'same' && (!T.spells[e.spell] || (T.spells[e.spell].off && !where.startsWith('up ')))) err(where, `unknown spell ${e.spell}`);
  if (e.do === 'buff' && e.for && !TAGS.has(e.for)) err(where, `unknown tag ${e.for}`);
  if (e.do === 'buff' && e.secs === undefined) err(where, 'buff without secs');
  if (e.touch && !ELEMENTS.has(e.touch)) err(where, `unknown element ${e.touch}`);
  if (e.hook === 'tick' && !e.every_s) err(where, 'tick without every_s');
}
function text(where, row) {
  for (const f of ['name', 'desc', 'icon']) if (!row[f]) err(where, `no ${f}`);
  if (row.flavor === undefined) warn(where, 'no flavor field');
  if (row.icon && icons.size && !icons.has(row.icon)) noIcon.add(row.icon);
  for (const f of ['name', 'desc', 'base', 'twist']) {
    const s = row[f]; if (typeof s !== 'string') continue;
    if (/[\u2014\u2013]/.test(s)) err(where, `long dash in ${f}`);
    if (f === 'desc' && row.effects?.some(e => Object.keys(e).some(k => k.endsWith('_per'))) && /\d%/.test(s.replace(/\{[^}]*\}/g, ''))) warn(where, 'a percentage is typed into the text');
    for (const m of s.matchAll(/\{([^}]*)\}/g)) {
      const p = m[1].match(/^([a-z0-9_.]+)([%~]?)$/); if (!p) { err(where, `bad placeholder {${m[1]}}`); continue; }
      let at = row.spell && p[1].startsWith('spell.') ? { spell: T.spells[row.spell] } : row; for (const key of p[1].split('.')) { if (/^\d+$/.test(key) && !Array.isArray(at)) at = at?.effects; at = at?.[key]; }
      if (typeof at !== 'number') err(where, `{${m[1]}} is not a number in the entry`);
    }
  }
}
const list = (where, row) => { if (!Array.isArray(row.effects)) return err(where, 'no effects list'); row.effects.forEach((e, i) => effect(`${where}[${i}]`, e)); };

// ---- the bar's drinks ----
for (const [id, d] of Object.entries(T.drinks)) { const w = `drink ${id}`; text(w, d); list(w, d); if (!(d.cost >= 500 && d.cost <= 1500)) err(w, `cost ${d.cost}, 500 to 1500`); if (!(d.secs === 0 || (d.secs >= 45 && d.secs <= 120))) err(w, `secs ${d.secs}, 45 to 120, 0 = until the round ends`); if (!has(`assets/models/props/drink_${id}.glb`)) err(w, 'no model of its glass'); }

// ---- perks, mods, signatures ----
for (const [id, p] of Object.entries(T.perks)) { const w = `perk ${id}`; text(w, p); list(w, p); if (!p.base || !p.twist) err(w, 'no base or twist'); if (!(p.cost > 0)) err(w, 'no cost'); if (!p.effects.some(e => e.hook)) err(w, 'no twist hook');
  const c = economy.perk_costs?.[id]; if (c !== undefined && c !== p.cost) err(w, `cost ${p.cost}, economy says ${c}`); const n = renames.perks?.[id]; if (n && n !== p.name) err(w, `name should be ${n}`); }
if (Object.keys(T.perks).length !== 9) err('perks', 'expected 9');
for (const [id, m] of Object.entries(T.mods)) { const w = `mod ${id}`; text(w, m); list(w, m); for (const k of m.kinds ?? []) if (!KINDS.has(k)) err(w, `unknown kind ${k}`); if (!m.kinds?.length) err(w, 'fits nothing'); if (!(m.weight > 0)) err(w, 'no weight'); }
for (const k of KINDS) { const n = Object.values(T.mods).filter(m => m.pool !== false && m.kinds.includes(k)).length; if (n < 2) err('mods', `only ${n} for kind ${k}`); }
for (const [id, w] of Object.entries(T.weapons)) if (['common', 'uncommon', 'rare'].includes(w.native)) for (const [m, r] of Object.entries(T.mods)) if (r.machine && !r.kinds.includes(w.kind)) err(`mod ${m}`, `the wash can give it to ${id}, but it does not fit ${w.kind}`);
for (const id of Object.keys(T.weapons)) if (!T.signatures[id]) err('signatures', `none for ${id}`);
for (const [id, s] of Object.entries(T.signatures)) { const w = `signature ${id}`; if (!T.weapons[id]) err(w, 'no such weapon'); text(w, s); list(w, s); if (!s.effects.some(e => e.hook)) err(w, 'only stats: not a signature'); }

// ---- schools, spells, blip ----
const needs = (w, u, ups, spells) => { const n = u.needs ?? {}; for (const k of Object.keys(n)) if (!['spell', 'ups', 'count'].includes(k)) err(w, `unknown need ${k}`); if (n.spell && !spells.includes(n.spell)) err(w, `needs unknown spell ${n.spell}`); for (const o of n.ups ?? []) if (!ups[o]) err(w, `needs unknown upgrade ${o}`);
  const seen = new Set(), walk = id => { if (seen.has(id)) return; seen.add(id); for (const o of ups[id]?.needs?.ups ?? []) { if (ups[o] === u) err(w, 'needs itself'); walk(o); } }; for (const o of n.ups ?? []) walk(o); };
if (Object.keys(T.schools).length !== 6) err('schools', 'expected 6');
for (const [id, s] of Object.entries(T.schools)) { const w = `school ${id}`; text(w, s); if (!ELEMENTS.has(s.element)) err(w, 'no element'); if (s.spells.length !== 2) err(w, 'expected 2 spells');
  s.spells.forEach((sp, i) => { const r = T.spells[sp]; if (!r) return err(w, `unknown spell ${sp}`); if (r.school !== id) err(w, `${sp} belongs to ${r.school}`); if (r.off) err(w, `${sp} is off`); if (r.slot !== i + 1) err(w, `${sp} slot`); if (!(r.cost > 0)) err(w, `${sp} cost`); });
  for (const sp of s.old ?? []) if (!T.spells[sp]?.off) err(w, `old ${sp} is not off`);
  const caps = Object.values(s.ups).filter(u => u.capstone); if (caps.length !== 1) err(w, 'expected one capstone'); if (Object.keys(s.ups).length < 6) err(w, 'too few upgrades');
  for (const [u, r] of Object.entries(s.ups)) { const q = `up ${id}.${u}`; text(q, r); list(q, r); needs(q, r, s.ups, [...s.spells, ...(s.old ?? [])]); if (!(r.cost > 0)) err(q, 'no cost'); if (r.capstone && !(r.needs.count >= 3)) err(q, 'capstone needs count 3'); if (r.gives && !T.spells[r.gives]) err(q, `gives unknown ${r.gives}`); if (!r.effects.length && !r.gives) err(q, 'does nothing'); } }
for (const [id, s] of Object.entries(T.spells)) { const w = `spell ${id}`; text(w, s); if (!TARGETS.has(s.target)) err(w, `unknown target ${s.target}`); if (!(s.mana > 0) || !(s.cd > 0)) err(w, 'mana or cd'); if (s.surface && !SURF.has(s.surface)) err(w, `unknown surface ${s.surface}`); if (s.status && !STATUS.has(s.status)) err(w, `unknown status ${s.status}`);
  for (const t of [s.touch, s.touch2]) if (t && !ELEMENTS.has(t)) err(w, `unknown element ${t}`); for (const t of s.tags) if (!TAGS.has(t)) err(w, `unknown tag ${t}`); if (s.k > 0 && !(s.boss > 0)) err(w, 'no boss limit'); if (!T.schools[s.school]) err(w, 'no school'); else if (!T.schools[s.school][s.off ? 'old' : 'spells'].includes(id)) err(w, 'not in its school'); }
text('blip', { flavor: '', ...T.blip.base }); for (const [u, r] of Object.entries(T.blip.tree ?? {})) { text(`up blip.${u}`, r); list(`up blip.${u}`, r); needs(`up blip.${u}`, r, T.blip.tree, []); if (!(r.cost > 0)) err(`up blip.${u}`, 'no cost'); }

// ---- glow-ups ----
const RAR = { mild: 0, spicy: 0, unhinged: 0 }, KIND = {}, bySchool = {}, byClass = {}, free = { mild: 0, spicy: 0, unhinged: 0 };
for (const [id, g] of Object.entries(T.glowups)) { const w = `glow ${id}`; text(w, g); list(w, g);
  if (!(g.rarity in RAR)) { err(w, `rarity ${g.rarity}`); continue; } RAR[g.rarity]++; KIND[g.kind] = (KIND[g.kind] ?? 0) + 1;
  if (!['stat', 'passive', 'quest', 'weapon', 'ability'].includes(g.kind)) err(w, `kind ${g.kind}`); if (!(g.stack >= 1) || !(g.weight > 0)) err(w, 'stack or weight'); if (!g.effects.length && !g.grant && g.requires?.weapon !== 'cards') err(w, 'does nothing');
  const r = g.requires; if (!r) { err(w, 'no requires'); continue; }
  if (r.weapon && !T.weapons[r.weapon]) err(w, `unknown weapon ${r.weapon}`); // the deck's two have no effects row: sim/deck.gd and sim/cards.gd ask for them by name
  for (const k of Object.keys(r)) if (!['school', 'any_school', 'class', 'native', 'players', 'perk', 'weapon'].includes(k)) err(w, `unknown requirement ${k}`);
  if (r.school && !T.schools[r.school]) err(w, `unknown school ${r.school}`); if (r.perk && !T.perks[r.perk]) err(w, `unknown perk ${r.perk}`);
  for (const c of r.class ?? []) { if (!CLASSES.has(c)) err(w, `unknown class ${c}`); if (g.kind !== 'quest') byClass[c] = (byClass[c] ?? 0) + 1; } for (const c of r.native ?? []) if (!TIERS.includes(c)) err(w, `unknown tier ${c}`);
  if (g.spell && (!T.spells[g.spell] || T.spells[g.spell].off)) err(w, `unknown spell ${g.spell}`); for (const x of g.replaces ?? []) if (!T.glowups[x]) err(w, `replaces unknown ${x}`); for (const e of g.effects) if (e.stat === 'spell_trick' && !T.spells[e.tag.split('.')[0]]?.with?.[e.tag.split('.')[1]]) err(w, `unknown trick ${e.tag}`);
  const sc = r.school ?? T.spells[g.spell]?.school; if (sc) bySchool[sc] = (bySchool[sc] ?? 0) + 1;
  if (!Object.keys(r).length && !g.spell) free[g.rarity]++;
  if ((g.kind === 'quest') !== !!g.quest) err(w, 'quest field and kind disagree');
  if (g.quest) { const q = g.quest; if (!EVENTS.has(q.event)) err(w, `unknown event ${q.event}`); used.events.add(q.event); if (!(q.need > 0) || q.reward !== 'effects') err(w, 'need or reward'); for (const c of [].concat(q.filter?.if ?? [])) condition(w, c); if (q.filter?.tag && !TAGS.has(q.filter.tag)) err(w, 'filter tag'); }
  if (g.kind === 'stat' && g.effects.every(e => e.hook)) err(w, 'called stat but has none');
  const stacked = g.effects.filter(e => e.stat === 'damage' && !e.hook && e.mul).reduce((a, e) => Math.max(a, e.mul ** g.stack), 1); if (stacked > 2.5) err(w, `damage x${stacked.toFixed(2)} when stacked`);
  for (const k of Object.keys(g.grant ?? {})) if (!['mods', 'tier', 'tier_max', 'banana', 'perks', 'spells', 'free_ups'].includes(k)) err(w, `unknown grant ${k}`); }
for (const s of Object.keys(T.schools)) if ((bySchool[s] ?? 0) < 3) err('glowups', `school ${s} has ${bySchool[s] ?? 0}, wants 3`);
for (const c of CLASSES) if ((byClass[c] ?? 0) < 2) err('glowups', `class ${c} has ${byClass[c] ?? 0}, wants 2`);
for (const [r, n] of Object.entries(free)) if (n < 6) err('glowups', `only ${n} ${r} ones that anybody can get`);
for (const m of doc.matchAll(/^(\d+): (\d+) mild, (\d+) spicy, (\d+) unhinged/gm)) if (m.slice(2).join() !== Object.values(RAR).join() || +m[1] !== Object.keys(T.glowups).length) err('CONTENT.md', `says ${m[0]}, data has ${JSON.stringify(RAR)}`);

// ---- names must be unique within a table, vocabulary must be used, other tables ----
for (const t of ['perks', 'mods', 'signatures', 'glowups', 'spells']) { const seen = {}; for (const [id, r] of Object.entries(T[t])) { if (seen[r.name]) err(t, `${id} and ${seen[r.name]} are both called ${r.name}`); seen[r.name] = id; } }
for (const [mark, all, u] of [['event', EVENTS, used.events], ['action', new Set(ACTIONS.keys()), used.actions]]) for (const x of all) if (!u.has(x)) err('CONTENT.md', `${mark} ${x} is never used`);
for (const x of CONDS) if (!used.conds.has(x)) warn('CONTENT.md', `condition ${x} is not used by these tables`);
for (const s of used.stats) if (Object.keys(known).length && !known[s]) warn('stats.json', `no row for ${s}`);
for (const [id, r] of Object.entries(reactions)) if (r?.when === 'surface' && (!ELEMENTS.has(r.a) || !SURF.has(r.b))) err(`reaction ${id}`, `${r.a} on ${r.b}`);
for (const [id, g] of Object.entries(T.gloves)) for (const e of g.effects ?? []) if (e.stat && !STATS.has(e.stat)) err(`glove ${id}`, `unknown stat ${e.stat}`);
if (noIcon.size) warn('icons', `no svg for ${[...noIcon].sort().join(' ')}`);

if (process.argv.includes('--report')) report();
function report() {
  const sum = a => a.reduce((x, y) => x + y, 0), pad = (s, n) => String(s).padEnd(n), row = (...c) => console.log(c.map((x, i) => pad(x, i ? 10 : 20)).join(''));
  row('school', 'altar', 'spells', 'upgrades', 'all'); for (const [id, s] of Object.entries(T.schools)) { const a = s.cost, b = sum(s.spells.map(x => T.spells[x].cost)), c = sum(Object.values(s.ups).map(u => u.cost)); row(id, a, b, c, a + b + c); }
  row('blip', '', '', sum(Object.values(T.blip.tree).map(u => u.cost)));
  row('perks', '', '', sum(Object.values(T.perks).map(p => p.cost)));
  row('native tier', 'to bananas', 'mods', 'with wash', 'damage x'); for (const n of TIERS.slice(0, 5)) { const i = TIERS.indexOf(n), t = sum(TIERS.slice(i + 1).map(k => T.tiers[k].price)) * T.tiers[n].price_factor, m = sum(Array.from({ length: T.tiers[n].mod_slots }, (_, k) => 2000 + 1000 * k)); row(n, Math.round(t), m, Math.round(t + m + economy.machine.cost), (7 / T.tiers[n].damage).toFixed(2)); }
  row('damage in RH', 'mana', 'one target', 'crowd of 3', 'crowd of 6', 'per 100 mana (6)'); for (const [id, s] of Object.entries(T.spells)) { const dot = (s.dot ?? 0) * (s.status === 'burning' ? s.secs : (s.ttl ?? 0) / 2), one = (s.k ?? 0) + dot; if (!one) continue; const mana = s.mana + (s.mana_per_m ?? 0) * (s.len ?? 0), of = n => id === 'chain_lightning' ? sum(Array.from({ length: Math.min(n, s.n + 1) }, (_, i) => s.k * s.fade ** i)) : id === 'smite' ? s.k * Math.min(n, 2) : (s.k * (1 - (s.edge ?? 0) / 2) + dot) * Math.min(n, s.carry ?? s.most ?? 99);
    row(id, mana, one.toFixed(2), of(3).toFixed(2), of(6).toFixed(2), (of(6) / mana * 100).toFixed(1)); }
}
console.log(`perks ${Object.keys(T.perks).length}  mods ${Object.values(T.mods).filter(m => m.pool !== false).length}+${Object.values(T.mods).filter(m => m.pool === false).length}  signatures ${Object.keys(T.signatures).length}  schools ${Object.keys(T.schools).length}  spells ${Object.keys(T.spells).length}  upgrades ${sum2(T.schools)}+${Object.keys(T.blip.tree ?? {}).length}  glow-ups ${Object.keys(T.glowups).length} ${JSON.stringify(RAR)} ${JSON.stringify(KIND)}`);
console.log(`stats ${STATS.size} (${used.stats.size} used)  events ${EVENTS.size}  conditions ${CONDS.size}  actions ${ACTIONS.size}`);
function sum2(o) { return Object.values(o).reduce((n, s) => n + Object.keys(s.ups).length, 0); }
for (const w of warnings) console.log('warn  ' + w); for (const e of errors) console.log('ERROR ' + e);
console.log(errors.length ? `${errors.length} errors` : 'content ok'); process.exit(errors.length ? 1 : 0);
