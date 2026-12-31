# Architecture and contracts

Godot 4.7, GDScript only (no C#, no GDExtension). Everything lives in `godot/`. **The browser game in the parent folder (`client/ server/ shared/ public/ tools/ docs/`) is read only reference. Never edit it, never start or stop its live service (port 8090).**
Read `DESIGN.md` for what and why. The JS code is the spec for parity: when this file is silent, do what the JS does.

## House rules for every agent
- Only edit files your task owns (TASKS.md). Need a change elsewhere? Small, additive edits to shared files marked *open* are fine: re-read right before the edit, touch only your lines, never reformat. Otherwise put it in your final report.
- Several agents work in this folder at once. A parse error in a shared script breaks everybody: run `tools/check.sh` after edits to shared or `class_name` scripts.
- **Do not commit, push, stash, reset or clean with git.** The lead makes checkpoints.
- Typed GDScript (`var x: float`, typed arrays, typed returns). Tabs. One job per file, aim for under 400 lines, comments say why. No copy-pasted systems: extend the shared one.
- Tuning numbers live in `data/*.json`, never inline when a designer might touch them. JSON numbers load as float: cast ids/counts with `int()`.
- User facing text lives in `data/` (names, descriptions) or `data/strings/*.json` via `Data.text("key", {vars})`. Write plain placeholder text; the copy agent rewrites it. Do not hardcode jokes in code.
- No em dashes in any text. No real people, brands, or other games' names.
- Every model/sound has a fallback: missing asset = primitive or silence plus one `push_warning`, never a crash.
- Hot paths (per zombie, per frame): no allocation of Dictionaries/Arrays, no `get_node`, no string building. Pool nodes.
- Colour-only information is not allowed: pair with shape, icon or text.
- Verify by running, not by reading. Look at your own screenshots. Report plainly what is unverified.

## Commands
- `godot/tools/check.sh` : import (locked, safe in parallel) and parse check of all scripts. Exit code != 0 on errors.
- `godot/tools/test.sh [filter]` : headless unit tests in `tests/test_*.gd` (`extends TestCase`, methods `test_*`).
- `godot/tools/run.sh [args]` : the game on the real GPU (DISPLAY :0). Useful args (all after `--`, parsed by `core/args.gd`):
  `--dev` local dev panel and commands from source (exported games require the owner key) · `--quick` skip menus: host alone and start · `--host` `--join=ADDR` `--server` (headless dedicated) · `--port=8190` · `--map=classic|big|soggy` · `--seed=N` · `--difficulty=normal` · `--round=N` · `--bots=N` fake players in the sim · `--scenario=NAME` runs `tests/scenarios/NAME.gd` and quits · `--quality=low|medium|high|ultra` · `--res=1920x1080` · `--uncapped`
- `godot/tools/release.sh VERSION` : an update or a full version for GitHub Releases, uploads nothing. `godot/tools/update_check.sh` : the updater against real builds. Launch options `--no-update` `--update-auto` `--update-url=`: docs/UPDATES.md
- Scenarios (`extends Scenario`, `func run(ctx) -> void` coroutine) drive the real game and save pictures with `await shot("name")` to `godot/.shots/NAME/`. Use a separate `--port` for direct connection scenarios. For [relay scenarios](../relay/README.md) use only `--relay`.
- Python/Blender: `blender -b --factory-startup -P script.py`. Keep generator scripts in `tools/blender/`, output glb to `assets/models/`.

## Coordinates
Metres, y up, player position = feet. yaw 0 looks to -Z, positive yaw turns left: `forward = Vector3(-sin(yaw)*cos(pitch), sin(pitch), -cos(yaw)*cos(pitch))`, so `Camera3D.rotation = (pitch, yaw, roll)`. Models: feet at y=0, facing **+Z**. Zombie yaw = `atan2(dx, dz)` (use directly as rotation.y). Player avatars: rotation.y = yaw + PI. Guns: muzzle along **-Z**, grip near origin, real size, a child node or empty called `muzzle`.

## Folders
```
core/    boot.gd (autoload Bootstrap, always first, loads a downloaded patch) updater.gd (autoload Updater) data.gd (autoload Data) args.gd (Args) settings.gd (autoload Settings) stats.gd (Stats) effects.gd rng, enums.gd (E: ids and enums)
data/    json tables (see below); data/original/ = exact dump of the browser game, never edit
sim/     the authoritative game. Pure logic: no Nodes, no scene tree, no Input, no rendering, runs in its own Thread
world/   map_grid.gd nav.gd map_loader.gd layout.gd map_validator.gd (pure, used by sim and client) + view/ (visual builder, client only)
net/     sim_host.gd (thread), transport, websocket server/client, relay_link.gd, protocol.gd (encode/decode)
client/  game.gd ctx.gd player.gd weapons/ view/ entities/ crowd/ abilities/ fx/ interact.gd
ui/      theme, main menu, lobby, hud, tab screen, glow-up picker, bench/altar pages and planner (only in the quiet), settings, dev/
assets/  models textures audio fonts shaders icons; assets/orig = the browser game's files (temporary stand-ins)
tests/   run.tscn, test_*.gd, scenarios/
tools/   scripts, blender/, audio/
```

## Threads and flow
`SimHost` (Node, host only) owns a Thread running `Sim.step(0.05)` at 20 Hz with an inbox and an outbox (mutex). Nothing else is shared: sim and scene tree only exchange messages. `Data` tables are read only while a game runs; live tuning goes through a dev message that the sim applies between ticks. The host uses LocalLink. Online, both ends connect outward through RelayLink to a [self-hosted relay or Worker](../relay/README.md). Hosting opens no listener unless a LAN game or explicit port was chosen. WsLink handles direct connections. The host leaving ends the game for guests with a clear screen. `--server` runs `SimHost` headless with room codes. Messages are Dictionaries with `t`; on the wire `var_to_bytes` (objects never allowed), zstd when over 1 KB. The server validates every client message like the JS does (rate buckets, ranges, ownership).

## Protocol
Same names and meaning as `../../docs/CONTRACT.md` and `../../server/game.js` (`i fire hit boom melee nade cur use revive swap card knife shield flame gum chat emote ping` in; `welcome g s e` out). Vectors are `Vector3` instead of three numbers. Differences:
- `g` (global state) split: `g` = world state on change and once a second; `players` rows inside as before. Row additions: `fx: Array[String]` (effect source ids, see Effects), `schools: {id: {spells:[...], ups:[...]}}`, `spell`, `glow: [...]`, `quests: [{id,n,need}]`, `bananas`, `slots`. Weapons: `{id, tier, pap, el, mods:[...], sig:bool}`.
- `s` snapshot 20 Hz: `z` = PackedByteArray, 18 bytes per zombie: u16 id, u8 type, i16 x cm, i16 y cm, i16 z cm, u8 yaw (0..255), u8 state, u8 hp percent, u16 status bits (bit 15 marks violet fire while bit 0 is set), u8 act, u8 variant seed, u8 scale, u8 spare. `p` = Array rows as in JS.
- During play, a joining client receives `g`, then a private `roster` event with snapshot rows before effects that refer to them. See [Late join](LATE_JOIN.md) for what each module restores.
- abilities: client `{t:'cast', school, spell, o:Vector3, d:Vector3, at:Vector3, a:'press'|'hold'|'release'}`; `{t:'blip', from, to}`. Server event `cast{pid,school,spell,...}`.
- surfaces: events `surf{a:'add', id, kind, pos, r|len/yaw, by, ttl}`, `surf{a:'end', ids}`, `surf{a:'morph', id, kind}`; full list to late joiners. `react{kind,pos,by}`.
- `glow{offer:[ids], rarity, secs}` per player, client `{t:'glow', i}`; `{t:'reroll'}`; bench/altar in a round: `{t:'use', id, spot, want, swap?}`, one press buys (docs/SIM.md, Stations); from the pages of the quiet: `{t:'bench', id, what, i}`, `{t:'learn', id, up}`.
- `lobby` state: players, ready, map, difficulty, seed, host, code.

## Sim
```
Sim (sim/sim.gd): now, dt, grid, nav, layout, diff (Difficulty), rng, players{id->SimPlayer}, zombies{id->Zom}, G (Dictionary world state), modules
  ev(kind, dict={}, except=null) · toast(p, key, vars) · later(sec, callable) · points(p, n, why, flat=false) · pay(p,n)
  hit(h: Hit) -> bool        # THE damage path, true = it died. Everything uses it.
  damage_player(p, amount, from: Vector3, tags=[]) · standing() · active() · targetable(p,z) · each_zombie_near(pos, r) -> Array[Zom] (spatial hash)
  add_zombie(type, pos, rise) · spawn_one(type) · drop_at(kind, pos) · give_weapon(p, id, tier=-1)
Hit (pooled): z, p, amount, tags: PackedStringArray, head, dir: Vector3, how: String, weapon: Dictionary, linked: bool, statuses
SimModule (sim/sim_module.gd): one feature = one module. setup() reset(phase) tick(dt) on_message(p,m)->bool on_use(p,item)->bool on_hit(h) on_kill(z,p,h) on_player_damage(p,amount,from)->float
  on_round_start(n) on_round_end(n) on_down(p) on_revive(p,by) world_state(G) player_row(p,row) join_events(p) dev(p,m)->bool
```
Register a module by adding one line to `sim/modules.gd` (*open*). Core never mentions a module by name. Order in `hit`: base → weapon tier/pap → player `damage` stats matching tags → head multiplier → zombie statuses → difficulty/boss rules → insta/double effects → hp → hooks (`on_hit`, `on_kill`). Hits made by hooks set `linked = true` and do not trigger hooks again.
**Status** (`sim/status.gd`, table `data/statuses.json`): `sim.status.add(z, "burning", secs, power, p)`; has(z, id). Bits in the snapshot follow the table's `bit`.
**Surfaces** (`sim/surfaces.gd`, `data/surfaces.json`, `data/reactions.json`): `sim.surfaces.add(kind, pos, {r, ttl, by, len, yaw})`, `touch(pos, r, element, by)` (an ability or bullet of that element meets what lies there), `at(pos)`.
**Effects** (`core/effects.gd`, `core/stats.gd`, shared by sim and client). An effect source is an id such as `perk:jug`, `glow:spring_heels`, `glove:driver`, `mod:ricochet`, `sig:pistol`, `up:fire.wide_wall`. `Effects.of(source_id) -> Array` reads it from data. Kinds:
`{"stat":"damage","tag":"bullet","mul":1.2}` · `{"stat":"max_hp","add":150}` · `{"hook":"kill","tag":"bullet","do":"explode","r":3,"power":.6,"chance":.2,"icd":.5,"if":"airborne"}`.
`Stats.value(name, base, tags) = (base + sum(add)) * product(mul)`, cached until the player's sources change. Weapon-bound sources only apply to hits from that weapon. Hook actions are functions registered by name in `sim/actions.gd` (*open*): `func explode(sim, p, ctx, e)`. Stat names in use are listed in `data/stats.json` with unit and meaning; add yours there.
Movement, reload, spread etc. run on the client: it builds the same Stats from its row's `fx`.

## World
**MapGrid** (world/map_grid.gd, RefCounted, thread safe to read). Cells of 2 m. Each cell has zero or more **spans** (open vertical spaces: floor y, ceiling y, optional ramp, room id, flags `sky water`), so rooms can lie over rooms and bridges over halls. A span is a nav node (`node: int`). Between neighbouring spans an edge can be open, wall, window, door(id), rail (blocks walking zombies and shots under 1 m, can be jumped or Blipped). Whole solid cells still exist (browser maps). Plus free colliders (cylinders, rotated boxes with y range). Dynamic state (open doors, layout blockers) is passed in or set through `grid.set_open(id, bool)`; sim and client each own an instance.
API, all used by player movement, bullets and AI alike:
`node_at(pos) room_at(pos) floor_at(pos, step) ceil_at(pos) blocked(pos, radius, height, step) ground_at(pos, radius, step) ray(from, dir, max) -> float ray_hit(from, dir, max) -> RayHit(dist, normal, kind) free_spot(pos) item(id) door(id) windows doors items spawns`
On single-span maps results must equal the JS (`data/original/golden_*.json`).
**Nav**: `field(node) -> FlowField(dist, next)` cached and computed per goal node; edge costs for steps, climbs, drops, plus explicit map links (ladder, vault, pipe). `clear(a, b, radius)`.
**Map files** `data/maps/<id>.json`: rooms, spans, edges, doors, windows, spawns, interactables, colliders, lights, decor, theme per room, music/ambience zone, quest spots, offered schools, `variants`, `house_rules`. Schema in `docs/MAPS.md` (map agent writes it).
**Layout** (world/layout.gd): `Layout.roll(map, seed) -> Layout` picks one option per variant group; `apply(grid)`; the server sends `{seed, picks}` and every client applies the same. **MapValidator** proves reachability for all picks.

## Client
`ctx` (client/ctx.gd) as in the JS contract: `ctx.G`, `ctx.me`, `ctx.my_id`, `ctx.send(dict)`, `ctx.events` (signal per kind via `ctx.on(kind, callable)`), `ctx.grid`, `ctx.player`, `ctx.zombies` (id → ZView: id,type,pos,yaw,state,status,hp,radius,height), `ctx.players`, `ctx.stats` (my Stats), `ctx.fx`, `ctx.audio`, `ctx.hud`, `ctx.weapons`, `ctx.abilities`, `ctx.world`, `ctx.camera`, `ctx.time`. Modules are Nodes with `setup(ctx)`; a module that fails must not stop the others.
**Crowd** (client/crowd): zombies are MultiMeshes with vertex animation textures, one per model and LOD, per-instance custom data for clip, time, blend and status tint. No node per zombie. Bosses and players are normal skinned scenes.
**FX** (client/fx/fx.gd): pooled: `tracer muzzle blood gib explosion ring beam burst decal text3d confetti`. Particle count and lifetime scale with `Settings.fx_quality`.
**Audio**: `ctx.audio.play(name, {pos, vol, rate, bus})`; names in `data/sounds.json`: name → files, volume, pitch range, max voices, distance.

## Performance budget (1080p, high preset, RTX 3070, 4 players' effects, 150 zombies alive)
Frame 6.25 ms (160 fps) with 1% low above 120. GPU under 5 ms, main thread script under 1.5 ms, draw calls under 900. Sim tick under 12 ms average in its thread, 25 ms worst. `Settings` levels: resolution scale (FSR), MSAA/FXAA/TAA, shadows, light count, SSAO, glow, fog, fx, crowd LOD distance, decor density, foliage, texture filter, fps cap, vsync, fov, shake, flashes.

## Data tables (`data/*.json`, object keyed by id unless noted)
`weapons knives gloves crates cards perks spells schools blip glowups mods signatures tiers statuses surfaces reactions zombies powerups difficulty sounds stats assets economy` and `strings/{ui,tips,events,quests}.json`. Weapon and zombie wire order = `order` arrays in `core/enums.gd`, append only. Every item has `name`, `desc`, `icon`, and where useful `flavor`. The dev panel lists whatever is in these files, so fields must be self-explanatory.
