#!/usr/bin/env node
// Validates data/copy/{flavor,strings,new_strings}.json against game data,
// schema, placeholders, length limits, duplicates, and voice/IP rules.
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const GODOT_DIR = path.resolve(__dirname, '..');
const DATA_DIR = path.join(GODOT_DIR, 'data');
const COPY_DIR = path.join(DATA_DIR, 'copy');

const errors = [];
const warnings = [];

function fail(msg) {
  errors.push(msg);
}

function readJson(filePath) {
  let raw;
  try {
    raw = fs.readFileSync(filePath, 'utf8');
  } catch (e) {
    fail(`Missing file: ${path.relative(GODOT_DIR, filePath)}`);
    return null;
  }
  try {
    return JSON.parse(raw);
  } catch (e) {
    fail(`Invalid JSON in ${path.relative(GODOT_DIR, filePath)}: ${e.message}`);
    return null;
  }
}

function extractPlaceholders(str) {
  const found = [];
  const re = /\{([^{}]+)\}/g;
  let m;
  while ((m = re.exec(str)) !== null) found.push(m[1]);
  return found.sort();
}

function sameList(a, b) {
  return a.length === b.length && a.every((v, i) => v === b[i]);
}

function norm(str) {
  return str.trim().toLowerCase().replace(/\s+/g, ' ');
}

// Voice / IP / spelling checks
const FORBIDDEN_IP = [
  /\bdishonored\b/i, /\bcorvo\b/i, /\bdunwall\b/i, /\boutsider\b/i,
  /\bwhale\s*oil\b/i, /\bthe\s+void\b/i, /\bnacht\b/i,
  /\bpack-a-punch\b/i, /\bpack-a-slop\b/i, /\bjuggernog\b/i, /\bperk-a-cola\b/i,
  /\bmystery\s+box\b/i, /\bmax\s+ammo\b/i, /\bfire\s+sale\b/i, /\binsta-kill\b/i,
  /\bllamageddon\b/i, /\bfortnite\b/i, /\bkarambit\b/i, /\bdoppler\b/i,
  /\brush\s+b\b/i, /\bawp\b/i, /\bskyrim\b/i, /\bfallout\b/i,
  /\bone\s+piece\b/i, /\bluffy\b/i, /\bdevil\s+fruit\b/i,
  /\bassassin'?s\s+creed\b/i, /\bmonster\s+kill\b/i, /\blooney\s+tunes\b/i,
  /\bslip\s*'n\b/i, /\bray\s+gun\b/i, /\bgolden\s+banana\b/i,
  /\bsoul\s+shrine\b/i, /\brunes?\b/i, /\b1887\b/, /\brubber\b/i
];

const FORBIDDEN_SWEARS = [
  /\bshit\b/i, /\bfuck\w*/i, /\bdamn\w*/i, /\bhell\b/i, /\bcrap\w*/i,
  /\bass\b/i, /\bbastard\w*/i, /\bbitch\w*/i, /\bpiss\w*/i, /\bbloody\b/i
];

const AMERICAN_SPELLING = [
  /\bcolors?\b/i, /\bflavors?\b/i, /\bfavors?\b/i, /\barmors?\b/i,
  /\bbehaviors?\b/i, /\bneighbors?\b/i, /\bcenters?\b/i,
  /\b(?:\d+|one|two|three|four|five|six|seven|eight|nine|ten)\s+meters?\b/i, /\bmeters\b/i, /\bgray\b/i, /\bcandy\b/i, /\belevators?\b/i,
  /\btrash\b/i, /\bgarbage\b/i, /\bflashlights?\b/i, /\bvacations?\b/i,
  /\bdefense\b/i, /\boffense\b/i, /\bcanceled\b/i, /\btraveled\b/i,
  /\brealize[sd]?\b/i, /\borganize[sd]?\b/i, /\bapologize[sd]?\b/i,
  /\butilize[sd]?\b/i, /\bpajamas\b/i, /\bcurbs?\b/i, /\baluminum\b/i
];

const DATED_MEMES = [
  /\bleft\s+the\s+chat\b/i, /\bskill\s+issue\b/i,
  /\bno\s+cap\b/i, /\brizz\b/i, /\bskibidi\b/i, /\byeet\b/i, /\bsus\b/i,
  /\btouch\s+grass\b/i, /\bmain\s+character\b/i, /\bvibe\s+check\b/i,
  /\bbruh\b/i, /\boof\b/i, /\bpog\b/i
];

const NOT_X_ITS_Y = [
  /\bit'?s\s+not\b[^.?!]+,\s*it'?s\b/i,
  /\bnot\s+(?:just\s+)?a\s+[^.,?!]+,\s*(?:it'?s\s+)?(?:a|an)\b/i
];

function checkVoice(where, text, { allowExclaim = false } = {}) {
  if (typeof text !== 'string' || text.length === 0) {
    fail(`${where}: must be a non-empty string`);
    return;
  }
  if (text !== text.trim()) fail(`${where}: leading/trailing whitespace`);
  if (text.includes('\n') || text.includes('\r')) fail(`${where}: contains newline`);
  if (!allowExclaim && text.includes('!')) fail(`${where}: exclamation mark outside shout: "${text}"`);
  for (const re of FORBIDDEN_IP) {
    if (re.test(text)) fail(`${where}: forbidden IP/audit term (${re}): "${text}"`);
  }
  for (const re of FORBIDDEN_SWEARS) {
    if (re.test(text)) fail(`${where}: swearing stronger than bum (${re}): "${text}"`);
  }
  for (const re of AMERICAN_SPELLING) {
    if (re.test(text)) fail(`${where}: American spelling (${re}): "${text}"`);
  }
  for (const re of DATED_MEMES) {
    if (re.test(text)) fail(`${where}: dated meme (${re}): "${text}"`);
  }
  for (const re of NOT_X_ITS_Y) {
    if (re.test(text)) fail(`${where}: "It's not X, it's Y" pattern: "${text}"`);
  }
}

// =========================================================================
// 1. Validate data/copy/flavor.json
// =========================================================================
const flavor = readJson(path.join(COPY_DIR, 'flavor.json'));
const FLAVOR_TABLES = [
  'weapons', 'knives', 'gloves', 'crates', 'cards', 'powerups', 'zombies',
  'perks', 'glowups', 'mods', 'signatures', 'schools', 'spells', 'house_rules'
];

let flavorCount = 0;
if (flavor) {
  const expectedTopKeys = new Set([...FLAVOR_TABLES, 'blip', 'upgrades']);
  for (const k of Object.keys(flavor)) {
    if (!expectedTopKeys.has(k)) fail(`flavor.json: unknown table "${k}"`);
  }

  const seenFlavor = new Map();
  function checkFlavorEntry(table, id, text, desc = '') {
    const loc = `flavor.${table}.${id}`;
    checkVoice(loc, text, { allowExclaim: false });
    if (typeof text === 'string') {
      if (text.length > 90) fail(`${loc}: length ${text.length} > 90: "${text}"`);
      if (desc && norm(text) === norm(desc)) fail(`${loc}: repeats desc verbatim`);
      const k = norm(text);
      if (seenFlavor.has(k)) fail(`${loc}: duplicate of ${seenFlavor.get(k)}: "${text}"`);
      seenFlavor.set(k, loc);
      flavorCount++;
    }
  }

  for (const table of FLAVOR_TABLES) {
    const src = readJson(path.join(DATA_DIR, `${table}.json`));
    if (!src) continue;
    const got = flavor[table];
    if (!got || typeof got !== 'object' || Array.isArray(got)) {
      fail(`flavor.json: missing table "${table}"`);
      continue;
    }
    const srcIds = Object.keys(src).filter((k) => !k.startsWith('_'));
    const gotIds = Object.keys(got);
    for (const id of srcIds) {
      if (!(id in got)) fail(`flavor.${table}: missing id "${id}"`);
      else checkFlavorEntry(table, id, got[id], src[id]?.desc || '');
    }
    for (const id of gotIds) {
      if (!srcIds.includes(id)) fail(`flavor.${table}: unknown id "${id}"`);
    }
  }

  // blip.base + upgrades ("schools.<school>.<upgrade>" and "blip.<upgrade>")
  const schoolsSrc = readJson(path.join(DATA_DIR, 'schools.json'));
  const blipSrc = readJson(path.join(DATA_DIR, 'blip.json'));

  if (!flavor.blip || typeof flavor.blip !== 'object') {
    fail('flavor.json: missing table "blip"');
  } else {
    const blipKeys = Object.keys(flavor.blip);
    if (!('base' in flavor.blip)) fail('flavor.blip: missing id "base"');
    else checkFlavorEntry('blip', 'base', flavor.blip.base, blipSrc?.base?.desc || '');
    for (const k of blipKeys) {
      if (k !== 'base') fail(`flavor.blip: unknown id "${k}"`);
    }
  }

  const expectedUpgrades = new Map();
  if (schoolsSrc) {
    for (const [sId, school] of Object.entries(schoolsSrc)) {
      if (sId.startsWith('_')) continue;
      for (const [uId, up] of Object.entries(school.ups || {})) {
        expectedUpgrades.set(`schools.${sId}.${uId}`, up.desc || '');
      }
    }
  }
  if (blipSrc?.tree) {
    for (const [uId, up] of Object.entries(blipSrc.tree)) {
      expectedUpgrades.set(`blip.${uId}`, up.desc || '');
    }
  }

  if (!flavor.upgrades || typeof flavor.upgrades !== 'object') {
    fail('flavor.json: missing table "upgrades"');
  } else {
    for (const [uKey, desc] of expectedUpgrades.entries()) {
      if (!(uKey in flavor.upgrades)) fail(`flavor.upgrades: missing id "${uKey}"`);
      else checkFlavorEntry('upgrades', uKey, flavor.upgrades[uKey], desc);
    }
    for (const uKey of Object.keys(flavor.upgrades)) {
      if (!expectedUpgrades.has(uKey)) fail(`flavor.upgrades: unknown id "${uKey}"`);
    }
  }
}

// =========================================================================
// 2. Validate data/copy/strings.json
// =========================================================================
const stringsOverride = readJson(path.join(COPY_DIR, 'strings.json'));
const origStrings = new Map();
const stringsDir = path.join(DATA_DIR, 'strings');
for (const fname of fs.readdirSync(stringsDir).filter((f) => f.endsWith('.json'))) {
  const obj = readJson(path.join(stringsDir, fname));
  if (!obj) continue;
  for (const [k, v] of Object.entries(obj)) {
    origStrings.set(k, { file: fname, value: v });
  }
}

const SHOUT_STRING_KEYS = new Set(['help_lines', 'llama_rage']);
let stringOverrideCount = 0;
if (stringsOverride) {
  for (const [k, v] of Object.entries(stringsOverride)) {
    if (!origStrings.has(k)) {
      fail(`strings.json: unknown key "${k}" (not in data/strings/*.json)`);
      continue;
    }
    const orig = origStrings.get(k).value;
    const allowExclaim = SHOUT_STRING_KEYS.has(k);
    if (Array.isArray(orig)) {
      if (!Array.isArray(v) || v.length === 0) {
        fail(`strings.json.${k}: expected non-empty array`);
        continue;
      }
      const seen = new Set();
      v.forEach((item, idx) => {
        checkVoice(`strings.json.${k}[${idx}]`, item, { allowExclaim });
        const nk = norm(String(item));
        if (seen.has(nk)) fail(`strings.json.${k}[${idx}]: duplicate entry`);
        seen.add(nk);
      });
    } else {
      if (typeof v !== 'string') {
        fail(`strings.json.${k}: expected string`);
        continue;
      }
      if (v === orig) fail(`strings.json.${k}: identical to original`);
      checkVoice(`strings.json.${k}`, v, { allowExclaim });
      const origPh = extractPlaceholders(orig);
      const newPh = extractPlaceholders(v);
      if (!sameList(origPh, newPh)) {
        fail(`strings.json.${k}: placeholders changed (orig [${origPh.join(', ')}] vs new [${newPh.join(', ')}])`);
      }
    }
    stringOverrideCount++;
  }

  // Explicitly ensure toys.json rubber/1887 lines are replaced
  for (const mustKey of ['toys.gum_eat', 'toys.gum_again']) {
    if (!(mustKey in stringsOverride)) fail(`strings.json: must replace "${mustKey}"`);
  }
}

// =========================================================================
// 3. Validate data/copy/new_strings.json
// =========================================================================
const ns = readJson(path.join(COPY_DIR, 'new_strings.json'));
const renames = readJson(path.join(DATA_DIR, 'renames.json'));
let newStringsCount = 0;

if (ns) {
  const globalSeen = new Map();
  function checkUnique(loc, text) {
    const k = norm(text);
    if (globalSeen.has(k)) fail(`${loc}: duplicate of ${globalSeen.get(k)}: "${text}"`);
    globalSeen.set(k, loc);
    newStringsCount++;
  }

  function checkPool(key, exactLen, { allowExclaim = false, reqPlaceholders = [] } = {}) {
    const arr = ns[key];
    if (!Array.isArray(arr)) {
      fail(`new_strings.${key}: must be an array`);
      return;
    }
    if (exactLen !== null && arr.length !== exactLen) {
      fail(`new_strings.${key}: expected ${exactLen} entries, got ${arr.length}`);
    } else if (arr.length === 0) {
      fail(`new_strings.${key}: array is empty`);
    }
    arr.forEach((item, idx) => {
      const loc = `new_strings.${key}[${idx}]`;
      checkVoice(loc, item, { allowExclaim });
      if (typeof item === 'string') {
        const ph = extractPlaceholders(item);
        const sortedReq = [...reqPlaceholders].sort();
        if (!sameList(ph, sortedReq)) {
          fail(`${loc}: placeholders [${ph.join(', ')}] != required [${sortedReq.join(', ')}]`);
        }
        checkUnique(loc, item);
      }
    });
  }

  checkPool('loading_tip', 59);
  checkPool('announcer_round', 30);
  for (let r = 5; r <= 50; r += 5) {
    checkPool(`announcer_round_${r}`, null);
  }
  checkPool('announcer_offer_mild', 6);
  checkPool('announcer_offer_spicy', 6);
  checkPool('announcer_offer_unhinged', 6);
  checkPool('down_self', 15, { allowExclaim: true });
  checkPool('down_friend', 15, { allowExclaim: false, reqPlaceholders: ['name'] });
  checkPool('revive', 12, { allowExclaim: false, reqPlaceholders: ['name', 'who'] });
  checkPool('game_over_title', 20);
  checkPool('game_over_sub', 30);
  checkPool('lobby_wait', 15);
  checkPool('kick_reason_none', 5);
  checkPool('resort_signs', 40);

  // awards: 27 {id: {name, desc}}
  if (!ns.awards || typeof ns.awards !== 'object' || Array.isArray(ns.awards)) {
    fail('new_strings.awards: must be an object');
  } else {
    const ids = Object.keys(ns.awards);
    if (ids.length !== 27) fail(`new_strings.awards: expected 27 awards, got ${ids.length}`);
    const reqAwards = [
      'most_kills', 'most_downs', 'most_revives', 'most_spent', 'longest_fall',
      'most_toilet', 'most_blips', 'most_launched', 'most_furniture'
    ];
    for (const r of reqAwards) {
      if (!(r in ns.awards)) fail(`new_strings.awards: missing required award "${r}"`);
    }
    const awardNames = new Set();
    for (const [id, entry] of Object.entries(ns.awards)) {
      checkVoice(`new_strings.awards.${id}.name`, entry?.name);
      checkVoice(`new_strings.awards.${id}.desc`, entry?.desc);
      if (typeof entry?.name === 'string') {
        if (awardNames.has(norm(entry.name))) fail(`new_strings.awards.${id}: duplicate name "${entry.name}"`);
        awardNames.add(norm(entry.name));
      }
      if (typeof entry?.desc === 'string') checkUnique(`new_strings.awards.${id}.desc`, entry.desc);
    }
  }

  // room_joke: matches renames.json rooms
  if (!ns.room_joke || typeof ns.room_joke !== 'object') {
    fail('new_strings.room_joke: must be an object');
  } else if (renames?.rooms) {
    for (const [mapId, rooms] of Object.entries(renames.rooms)) {
      const gotMap = ns.room_joke[mapId];
      if (!gotMap || typeof gotMap !== 'object') {
        fail(`new_strings.room_joke: missing map "${mapId}"`);
        continue;
      }
      for (const roomId of Object.keys(rooms)) {
        if (!(roomId in gotMap)) fail(`new_strings.room_joke.${mapId}: missing room "${roomId}"`);
        else {
          checkVoice(`new_strings.room_joke.${mapId}.${roomId}`, gotMap[roomId]);
          checkUnique(`new_strings.room_joke.${mapId}.${roomId}`, gotMap[roomId]);
        }
      }
      for (const roomId of Object.keys(gotMap)) {
        if (!(roomId in rooms)) fail(`new_strings.room_joke.${mapId}: unknown room "${roomId}"`);
      }
    }
    for (const mapId of Object.keys(ns.room_joke)) {
      if (!(mapId in renames.rooms)) fail(`new_strings.room_joke: unknown map "${mapId}"`);
    }
  }

  // how_to_play: 8 pages
  if (!Array.isArray(ns.how_to_play) || ns.how_to_play.length !== 8) {
    fail(`new_strings.how_to_play: expected array of 8 pages, got ${ns.how_to_play?.length}`);
  } else {
    ns.how_to_play.forEach((page, i) => {
      checkVoice(`new_strings.how_to_play[${i}].id`, page?.id);
      checkVoice(`new_strings.how_to_play[${i}].title`, page?.title);
      checkVoice(`new_strings.how_to_play[${i}].body`, page?.body);
      if (typeof page?.body === 'string') checkUnique(`new_strings.how_to_play[${i}].body`, page.body);
    });
  }

  // resort_rooms: 15 exact ids
  const REQ_RESORT_ROOMS = [
    'lobby', 'wave_pool', 'lazy_river', 'slide_tower', 'kids_splash_zone',
    'spa', 'buffet', 'laundry', 'boiler_room', 'rooftop_bar',
    'penthouse', 'ballroom', 'arcade', 'staff_corridor', 'pump_room'
  ];
  if (!ns.resort_rooms || typeof ns.resort_rooms !== 'object' || Array.isArray(ns.resort_rooms)) {
    fail('new_strings.resort_rooms: must be an object');
  } else {
    for (const id of REQ_RESORT_ROOMS) {
      if (!(id in ns.resort_rooms)) fail(`new_strings.resort_rooms: missing "${id}"`);
      else {
        const entry = ns.resort_rooms[id];
        checkVoice(`new_strings.resort_rooms.${id}.name`, entry?.name);
        checkVoice(`new_strings.resort_rooms.${id}.line`, entry?.line);
        if (typeof entry?.line === 'string') checkUnique(`new_strings.resort_rooms.${id}.line`, entry.line);
      }
    }
    for (const id of Object.keys(ns.resort_rooms)) {
      if (!REQ_RESORT_ROOMS.includes(id)) fail(`new_strings.resort_rooms: unknown "${id}"`);
    }
  }

  // Check for unexpected top-level keys in new_strings.json
  const expectedNsKeys = new Set([
    'loading_tip', 'announcer_round',
    ...Array.from({ length: 10 }, (_, i) => `announcer_round_${(i + 1) * 5}`),
    'announcer_offer_mild', 'announcer_offer_spicy', 'announcer_offer_unhinged',
    'down_self', 'down_friend', 'revive',
    'game_over_title', 'game_over_sub', 'awards', 'room_joke',
    'lobby_wait', 'kick_reason_none', 'how_to_play', 'resort_signs', 'resort_rooms'
  ]);
  for (const k of Object.keys(ns)) {
    if (!expectedNsKeys.has(k)) fail(`new_strings.json: unexpected key "${k}"`);
  }
}

// Summary
if (warnings.length) {
  console.log(`Warnings (${warnings.length}):`);
  for (const w of warnings) console.log(`  WARN: ${w}`);
}

if (errors.length) {
  console.error(`FAIL: ${errors.length} error(s) found:`);
  for (const e of errors) console.error(`  - ${e}`);
  process.exit(1);
}

console.log(
  `OK: copy_check passed (${flavorCount} flavour lines, ${stringOverrideCount} string overrides, ${newStringsCount} new string entries, 0 errors).`
);
