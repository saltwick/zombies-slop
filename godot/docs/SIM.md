# Sim: what a module author needs

Files: `sim.gd` clock, module loop, outbox, helpers · `damage.gd` the resolver · `world_state.gd` the `g` message · `snapshot.gd` the 20 Hz bytes · `players.gd` people, health, guns in hands · `combat.gd` hits from clients, `blast()`, `chain()` · `status.gd` · `surfaces.gd` + `surface_patch.gd` · `hooks.gd` + `actions.gd` "when X do Y" · `buffs.gd` · `perks.gd` `glowups.gd` `quests.gd` `bench.gd` `gun_wash.gd` progress · `summons.gd` geese, decoys, coins · `rounds.gd` · `bots.gd` · `core/guns.gd` rules about gun instances.

## Life of a game
`Sim.new().setup({map, difficulty, seed, dev, grid?})`, `join({name, color, token})` (null = full), `message(p, m)`, `step(.05)`, `take_outbox()` = list of `[player id or 0 for all, player id left out or 0, message]`, `leave(p, forget)`, `dispose()`. A new game rolls layout and grid again: never keep `sim.grid` or `sim.nav` over a `reset()`.
Everything random uses `sim.rng`, `chance()`, `pick()`, `weighted()`. Same seed and same messages = same game.

## Module hooks beyond the first stub (sim/sim_module.gd)
`before_message` (true = swallow, e.g. sitting) · `on_start` · `idle` · `on_join(p, back)` `on_leave` `on_teleport` · `respawn_at(p, i)` -> {pos, yaw} when you own where people come back · `can_target(p, z)` · `on_spawn(z)` · `on_lethal(h)` true = it does not die · `on_event(k, data)` hears every `sim.ev` · `pending()` zombies still to come, the round waits.
`sim.hold_rounds = true` stops spawning, round end and drops (boss fight). `rounds.stretch(secs)` makes the current break longer. `rounds.give_back(type)` puts a removed zombie back in the queue.
A runtime error in GDScript ends that one function, not the tick. A module that does not compile is left out with an error.

## Damage
Fill a `Hit`, call `sim.hit(h)`. Give the base damage only: tier and machine come from `h.weapon`, bonuses from tags. Set `no_points` for damage over time and echoes, `linked` for damage made by a hook. `knock` below 0 pulls. Many targets: `combat.blast(p, pos, r, amount, {tags, weapon, knock, how, statuses, only, full, edge, skip, linked, no_points, raw, no_tier, boss_cap, cast})` and `combat.chain(...)`. They also touch the ground with fire, ice, shock, holy, wind, water tags.
- **RH** = health of a walker this round: `Hooks.rh(sim)`. Without a gun use shares of it: `Hooks.hit_k(sim, z, p, k, tags, boss, how)` makes the Hit (`no_tier`, big ones lose at most `boss` of their full health), you set `linked`, `cast`, `dir` and call `sim.hit`. Tables with plain damage numbers: x `Hooks.round_growth(sim)`, 550 = 1 RH.
- `raw`: the amount is a share of another hit, every bonus is in it already. `no_tier`: `damage` counts, tier and machine do not. `boss_cap`. `nth`: how many this bullet or throw met before. `bodies`. `last_round`.
- Filled by the resolver: `bits` (statuses BEFORE the hit, ask with `Hooks.had(sim, z, h, id)`), `hp_before`, `dealt`, `over` (too much for the kill), `paid` (points of the kill), `scaled` (product of the `pre` scales).
Order: tier and machine, `damage` of player and gun (together x0.25 to x8), head, statuses (at most x2.5), `pre` hooks (at most x6), instakill / boss_dmg / boss_cap, One Bonk, `on_hit`, health, `on_lethal`, points, push, statuses, `on_hurt` / `on_kill`.
A player's hooks make at most 120 linked hits a tick, the rest is dropped. All limits: `limits` in data/progress.json.

## Statuses and ground
`sim.status.add(z, id, secs, power, p)`: burning power = damage per second, chilled 0..1 = share of the slow. `has`, `left`, `remove`, `clear`. Zombie fields for the AI: `held`, `slow`, `tiny`, `status_bits`.
`sim.surfaces.add(kind, pos, {r, ttl, by, len, yaw, power, exit, quiet})`, `touch(pos, r, element, by)` -> ids of the reactions, `kind_at(pos, kind)`, `at(pos)`, `avoid_cost(node)`, `announce(id, pos, r, by, row)` for reactions with `when: entity`. Domes are kinds too: bubble, tesla_dome, flame_dome.

## Effects
A source is `perk: glow: glove: mod: sig: up: power: house:` + id; `Effects.of(source)` gives its rows. `glow:class_act@smg` = bound to a class, `Effects.base_id()` cuts it; show names with the cut id. A row in data is enough for a new effect made of known parts.
**Numbers**: `sim.refresh_stats(p)` after anything that changes perks, glow-ups, gloves, upgrades, mods, guns. `p.stats.ask(stat, base, tags)` is clamped by `cap` in data/stats.json, `value()` is not. A gun's own mods and signature: `p.wstats[id]`; both together: `combat.stat(p, w, name, base, tags)`, then `Stats.limit(name, v, base)`. Mana, cooldown, speed, reload and recoil are asked by the client.
**Events**: `Hooks.fire(sim, event, p, ctx)`; ctx always has `pos` and `tags`, plus what CONTENT.md section 5 lists. Asking often? `Hooks.heard(p, event, gun id)` first. A new gun must call `Hooks.shot(sim, p, w)` per shot and `Hooks.shot_done(...)` or fire `impact {pos, weapon, tags, amount}`, `expire {pos, weapon, tags, kills}`. `buy powerup board picked round_end` can be hooked too.
**A cast** is one Dictionary for its whole life: `{spell, mana: what it cost, back: 0.0, kills: 0}`. Put it in `h.cast` of every paid hit and as `cast` in ctx of `cast impact blip expire wall_hit`. It limits refunds to 75% of the cost and counts kills: `multikill` fires once, at exactly `need`. Never set it on free casts.
**Free casts**: action `cast` calls `sim.module("abilities").free_cast(p, spell, mul, "it", ctx)`, target already chosen in `ctx.z` / `ctx.pos` / `ctx.at`, `ctx.free = true`. It costs nothing, its hits are linked, it fires no `cast`. `same` on the deck calls `sim.module("cards").again(p, card)`.
**No loops**: hits, statuses and patches made by hooks carry `linked`, what they kill pays and counts for quests, but sets off nothing. Burning and patches fire `kill`, never `hit`.
**New action**: one function in `actions.gd`. `num(sim, p, ctx, e, key, fallback)` reads `key` and `key_per`, `force()` reads `power k dmg`, `place()` reads `around`, `whom()` reads `who`.
Player fields: `p.buffs` (sim/buffs.gd), `p.mem["ball"]` = rolls in the hamster ball (condition `ball`), `p.mem["free_ups"]` = upgrades that cost nothing, `p.hidden_t`, `p.moved_t`.
Notes: `friend_kill` measures `r` from the friend to you, not to the zombie. `every` that comes due during `icd` waits, it is not lost.

### What the client reports
`did{k: "reload", w, n, empty}` n = bullets fired since the last one · `did{k: "land", n}` metres fallen (two reports within 0.15 s count once) · `did{k: "stomp", id}` landed on this zombie · `last: true` in `hit` for the last bullet of a magazine · `mana` in `i`: how much is left; without it `damage_to_mana` does nothing.

### What only the client can do: event `boon`, sent to that player only
| what | fields | do |
|---|---|---|
| `ammo` | `w` gun id, `to` mag or reserve, `n` bullets or `frac` share of the full one, `pay` | give them; `pay: true` = take them out of the reserve, no more than there is. One boon per gun |
| `mana` | `n`, `why?` | add n, already limited. Below 0 with `why: "soak"`: damage paid with mana, take it away |
| `launch` | `up` m/s, `back` m/s, `jumps: true` | set the upward speed to at least `up`, push away from the aim by `back`, extra jumps are back |
| `cooldown:blip` `cooldown:spells` | `secs` or `frac` | shorten it by seconds or by this share (1 = ready) |

### Progress
**Snacks** (sim/perks.gd): map items `kind: perk`. Down costs nothing, bleeding out costs all.
**Glow-ups** (sim/glowups.gd, rules in core/progress.gd): after rounds 3, 6, 10, 14, 18, then every four. The first spell uses the same picker after round 1. With `ability` true the ids are spells, and the choice shows in `row.first_spell`. The host sends `between` so the picker can open before the next state update. In: `glow{i}` takes card i, `reroll{}`. To one player: `glow{pid, offer: [3 ids], ability, between, rarity, secs, rerolls, again, more}`; `again` = same offer once more (reroll, rejoin), `more` = further missed offers waiting. To all: `picked{pid, id, rarity, auto}`, `glowquest{pid, id}` quest done. The break is 25 s and ends 3 s after the last choice; no answer = a random card. `row.choosing` = still thinking.
**Stations**: things that stand in the world and are bought by looking at one and pressing once. The same grammar for altars, the tutor and benches, and for whatever comes next:
- *What stands there*: `core/spots.gd` `Spots.of(item, G, me, stats)`, shared by both sides, one row per place from left to right: `{what, id, school, spell, cost, ok, why, have, of, free}`, `{}` = this place stays empty. Any number of rows works, `Spots.places` centres them. `ok` false needs a `why`: `poor` keeps the price on show, every other one has a text `spot_no_<why>` and `spot_tag_<why>` in data/strings/stations.json. A new kind of station: a line in `Spots.KINDS` and `of`, its row in data/stations.json (gap, out, up, size), a case in SpotText and in `Stations.buy`.
- *Buying*: `use{id: item, spot: i, want: id seen there}`. The host works the row out again and sells only if that place still shows `want`, so a press that was on its way never buys the next thing. Refusals are toasts. Then `spot{pid, id, i, what, got}` goes to all, next to `learn tier mod ammo`. The tile bursts on that event, not on the key. `use{id}` without `spot` is for bots and tests.
- *On screen*: `client/spot_aim.gd` picks the one I look at (sideways only, sticky), `ui/kit/spot_text.gd` writes tile and prompt (`text` big = what it does, `small` = its name, `warn` = what it costs me besides points), `world/view/spots_view.gd` and `spot_tile.gd` draw. `client/interact.gd` keeps a press that came up to 0.25 s early or 0.2 s late.
- *The quiet*: `G.quiet` (`Rules.quiet`) = between rounds, or one zombie left at most, no boss and no llama. Only then a page may open, by holding F, and only at kinds in `ShopMenu.has_page` (bench, tutor). There a tap buys on release, everywhere else on the press.
- The tutor has one place, the next upgrade for Blip (order: data/tracks.json). `plan{up, on}` puts one first, `order{a, b}` swaps two gun slots, `order{a, b, spells: true}` two spell slots (quiet only). Row: `plan`, `bench: {gun: [mods on show]}`. A bench: ammo, tier, mod, mod, always for the gun in my hand. An altar has its two spells: row `mine` = the slot it sits in (-1 = not carried), `full` = no empty slot, `paid` = bought before, so free. `use{..., slot}` says which slot it goes into; without it the first empty one.
**The luggage case** (sim/crates.gd): `use{id: case}` opens it, a second `use` by the same player takes what is in it. State in `g.cases[id] = {s: idle spin wait, by, t, left, item}`; `item` stays empty until the reel stops. To all: `case{pid, crate, at, strip, win, stop, secs}` (rolled already, the strip is only for show; a late joiner gets `gone` = seconds it has run), `unbox{pid, at, item: [gun knife gloves, id, tier], rare}`, `case_got{pid, item, how: new better spare left, refund}`.
**Gifts with full hands** (sim/offers.gd): the gun lies next to you as a drop `{kind: "gun", w, tier, for: pid}`, `use{id: "gun:<drop id>"}` swaps it for the one in your hand.
**Tinker Bench, the page** (sim/bench.gd): `use{id}` sends `bench{pid, id: the bench, gun, next: {to, cost, bananas} or {}, bananas, mods: [ids], mod_cost, used, slots}` to the player. Buy with `bench{id, what: "tier"}` or `bench{id, what: "mod", i}`, `what: "look"` asks again; every one is answered with a fresh `bench`. To all: `tier{pid, w, tier, sig}`, `mod{pid, w, mod, free}`. The mods on offer stay until one is bought or the round ends.
**Gun Wash** (sim/gun_wash.gd): map items `machine` / `pap`. To all: `buy{kind: "pap"}`, `wash{pid, w, el, sig, again}`, then `ammo{pid, slot}`. From epic on the signature wakes up (`w.sig`), below a random element (`w.el`).
**Things in the world** (sim/summons.gd): `summon{a: "add", id, what: cutout bread goose bees storm, pid, pos, secs (0 = stays), r}`, `summon{a: "end", id}`, `pets{v: [[id, pos, yaw]]}` five times a second. `coins{pid, n, pos}` and `candy{pid, pos}` when somebody took one. In `g.drops` they are rows with kind `coins` or `candy` and `n`; coins grow by 25 a second up to 400, compute it in between. Also `safe{pid, secs}`, `cheated{pid, pos, from}`.
**A player's row in `g`**: `fx` all active sources (the tab screen: names and texts by `Effects.of` and the tables), `perks glow spells bought schools bananas`, `perk_slots spell_slots slots`, `buffs: [{id: source, stat, tag, stacks, secs (0 = until used), add | mul, uses?, gun?}]`, `quests: [{id, n, need, done}]`, `price: {"": factor, door gun perk box altar bench wash crate: factor}` (absent = full price), `free_ups?` (Blip upgrades) `free_spells?`, `choosing?`. Weapons: `tier up pap el sig mods`; show `Guns.tier_of(w)`, not `w.tier`.
**The bar** (sim/bar.gd): every map item of kind `bar`. `g.bar {item id: {drink, turn}}`, `turn` = seconds until it serves again. Player row: `drinks [[id, seconds left]]`, -1 = until the round ends; effects run as source `drink:id`. To all: `buy{pid, what, kind: "bar"}`, `bar{id, pid, drink, next}`; to one player `drink_end{pid, drink}`.
**Slot machines** (sim/slots.gd): every map item of kind `slots`. `g.reels {item id: {s: idle|spin|sad|spit|rest, show: [3 symbols], t: seconds in this state, left, by, stops}}`. To all: `slot{a: "pull", id, pid, show, stops: [3 times], near, win}`, `slot{a: lose|jackpot|spit|end, id, pid}`. A rule result with `flat: true` (core/rules.gd) is a price no effect touches.
**Thrown drops** (sim/drops.gd `toss(kind, from, to, air, extra)`): rows in `g.drops` with `from`, `fly` (whole flight) and `air` (what is left of it); nobody can take them before they land. Two kinds only come this way: `points {n}` and `gun {w, tier}`. Taking one is `loot{pid, kind, n | w, tier, pos}`, not `powerup`. Points are taken by walking over them. A gun waits for F: `use{id: "gun:<drop id>"}`, prompt and what it replaces from `Rules.floor_gun()`, never a question; the replaced gun is gone. Bots leave guns alone.
**Prices**: `Rules.cost_for(base, G, me, tag)` on both sides, rounded to 10, never below half.
**Dev**: `perk{id?, off?}` · `glow{id}` takes it, `glow{rarity?}` makes an offer · `glow_quest{id?}` · `mod{id?}` · `tier{n}` · `banana{n}` · `wash` · `summon{what, secs}` · `drop{kind}` · `drink{id?, now?}` puts it on the bar, no id: the next one · `jackpot` the next pull wins.

## Abilities (sim/abilities*.gd, blip.gd, altars.gd; maths for both sides: core/ability_rules.gd)
The client plays its own cast at once; the sim checks it, tells everybody and does the damage. Numbers with upgrades: `AbilityRules.numbers(stats, spell)`, use it for texts and aiming too. What the sim forgives: `net` in data/abilities.json.

### Messages in
| message | meaning |
|---|---|
| `cast{spell, a, o, d, at?, id?}` | `a`: `press` starts, `hold` = still held, new aim (firewall: at least every 0.7 s, about 10 a second is right), `release` ends early. `ice_wall`: `yaw` = the way it faces. Two spells of one player can run at once, one of them in the hands. `o` hand or eye (at most 2.5 m from the eye), `d` look, `at` aimed floor spot, `id` zombie or friend that is meant |
| `blip{from, to, o, d}` | the client has moved already. **Send `o` (eye) and `d` (look)**: with them the sim repeats the same search and an honest Blip always lands. `blip{back: true}` = Return Ticket |
| `hole{id}` | I want to go through this pocket hole. Only ever sent because the player said so |
| `spell{spell}` | this one is on my button now, others see it in the hand |
| `learn{id: tutor item, up: upgrade of Blip}` | buy. Spells: `use{id, spot, want, slot?}`, see Stations |

Hold and release matter for `firewall` (painted while held), `ward` (stands while held), `fireball` with the charge glow-up (release = throw), `frost_shot` with Ice Slide (still held after .5 s = the ribbon). A second `press` of `pocket_hole` within `link` seconds places its exit, of `return_to_sender` gives everything back.

### Events out
| event | to | meaning |
|---|---|---|
| `cast{id, pid, school, spell, free, a: "start", o, d, at?, target?, r? range? speed? secs? delay? ttl? len? charge? width? hits?}` | all | a spell starts, numbers with upgrades in it. `free` = made by an effect. Extra shots of one cast come as a `cast` each |
| `nocast{pid, spell, why, mana}` | caster | refused: `unknown down busy cooldown mana aim`. Take the effect back, `mana` is what the sim thinks you have |
| `cd{pid, spell, secs}` | caster | a cooldown starts now or is shorter: bubble (starts when it is over), cancelled Fire Blast |
| `boon{what: "mana", n, why: "cancel"}` | caster | cancelled Fire Blast, part of the mana is back |
| `spell{a, id, pid, spell, pos, r?, ...}` | all | something about a running cast, table below. `id` is the one of its `cast` |
| `chain{pts, look, by?}` | all | lightning. Chain Lightning sends two: hand to first zombie, then the jumps |
| `angel{a, pid, by, pos}` | all | `on` (`secs`), `off`, `save` (`secs` of gliding, `from`), `up` = got a downed friend up |
| `dome{id, hits, pos}` | all | a blow on a dome, `id` = its patch, `hits` left, `pos` on the shell |
| `blip{pid, from, to, n, back}` | all | after a refused or corrected one the player also gets `tp` |
| `learn{pid, school, up, kind: spell upgrade, cost, swap: the spell that had to go, spell, slot}` | all | plus `buy{kind: "altar"}` |

| `spell.a` | from | extra fields |
|---|---|---|
| `tell` | smite, anvil | lands in `secs`. smite: `top` of the pillar. anvil: `what` (anvil piano safe fridge cow), `height` it falls from. Extra pillars have ids of their own and no `cast` |
| `land` | all that hit | `z` (fireball, frost_shot), `n` caught, `drop` (thunderclap from above), `from` (ice_lance), `what`, `wall` (boxing_glove), `k` (return_to_sender) |
| `at` | snowball | ten times a second: `pos`, `r` now, `n` carried |
| `end` | firewall `len`, mini_nuke, bubble `how`, lightning_sprint, shove_it, return_to_sender | over without a bang. bubble: `how` = `end` or `pop` |
| `wall` | thrown zombies | `z` hit a wall |
| `shards` | ice_lance | a frozen one broke |
| `exit` | pocket_hole | the exit is here now, `surf` = the hole |
| `pop` | pocket_hole | player `pid` went through. The sim does the `tp`; **their own client adds `up` m/s** |
| `block` | shove_it, return_to_sender | a blow did nothing, `from`, `n` |

Big blasts (thunderclap, mini_nuke, return_to_sender) run outward at `wave` m/s (data/abilities.json): draw the ring at that speed.

Rows for `anvil`, `snowball`, `ice_lance`, `mini_nuke`, `thunderclap`, `lightning_sprint`, `shove_it`, `boxing_glove`, `return_to_sender`, `guardian_angel` are about spells that are off.

### Player row in `g`
`spell` on the button · `casting{spell, id, left?}` standing and doing it (firewall, mini_nuke, thunderclap on the way down) · `sprint{left, mul}` · `link` seconds to place the exit · `bubble{surf, hits, left}` · `ball` = hamster ball, top speed in m/s · `angel` seconds left · `blip_back` seconds left · `rush{left, mul}` · `spells: [one id per slot, "" = empty]`, `bought: [ids]`, `schools: {blip: {ups}}`. New spells and their events: docs/MAGIC.md, "Events for the view".

### Patches: event `surf`
`surf{a: "add" | "morph", id, kind, pos, r, by, ttl, power, len?, yaw?, pool?, clip?, exit?, follow?, hits?, speed? damage? reload? heal? revive?}`, `surf{a: "end", ids, how}`. The same id again with `add` = it changed (a painted line grows, a patch lasts longer). `ttl` -1 = for ever (the map's own). Lines: `len` along `yaw`, round ends of `r`. `follow` = player id, the dome rolls with them. The last five are gifts of the owner's upgrades to **every** player on it: `speed` is added to the walking factor, `reload` is a factor (both done by the client), the sim does the rest.
**Limits**: `per_player` for each kind (data/surfaces.json), 64 on the whole map; when it is full, whoever owns most gives up their oldest. Domes, holes and the map's own patches are never given up. A new patch on an old one of the same kind and owner only refreshes it, and so does what a reaction would lay where the same thing lies already. `r` never above 7.
**Fire Wall on walls**: `core/fire_rules.gd` says for both sides where the stream lands, on any surface, with its normal. A row with `n` is a line on a wall, a table side or a ceiling, from `pos` to `to`, `r` = `wall_r`; without `n` it lies on the floor or on top of something. `gate: [a, b]` = the line stands on the frame of a doorway: whoever goes through between `a` and `b` burns too. `door` = the closed door it sticks to, it goes out when that opens. Burning doorways only cost extra on the way, no crowd is ever locked in. The stream needs `idle` metres a second also when I hold it still, so standing there costs length.
**Friends**: nothing here moves, blocks or hurts a player. Domes, fire and live water only know zombies. Pocket holes and pushes are the player's own choice.
**Zombies**: fire, holy_fire and flame_dome cost extra on the way (`avoid`), they go around when they can. Domes push small and heavy ones out; 3 at a time hit a dome whose player they want, a slam by a big one pops it.

### Reactions (data/reactions.json)
`react{kind, pos, r, by, with}`: `by` finished it, `with` = the other owners. Everybody in it gets the bonus once (at most 300 a round) and the effect event `react`. One touch = one event, however many patches. `when: surface` = element `a` meets patch `b`, `status` = new status on old status, `hit` = a hit with tag `a` on status `b`, `entity` = another module calls `announce`.
Flags: `morph` becomes, `result` leaves too, `burst` hits once around it, `spread` carries it on, `conduct` runs through touching water, `ends`, `consumes`, `keeps` = still has its owner's upgrades, `newcomer` = the new patch changes, not the old one, `touch: false` = patches only.

### Water and patches of the map
Every row of `grid.surfaces {kind, pos, r, ttl?}` lies there from the start; without `ttl` for ever. It turns back into itself after a reaction, has no owner and counts in no budget.
Zombies with their feet under `grid.water_at()` become `wet` (each looked at twice a second). Lightning, ice and fire on it lay `live_water`, `ice` or `steam` there: ordinary patches at water height with `pool` (number in `grid.waters`) and `clip` (Rect2 of x and z, cut them off there), as big as the touch and for the normal time. **The pool as a whole never changes, so there is no message for it**: `set_water` of the view is not needed, draw the patches. Ice on top keeps feet dry and does not conduct.

### Water slides (sim/slides.gd)
Moves every zombie that is in a tube; `AiMoves` hands it over when its next step is a link of kind `slide`. As long as it is in there `z.climb = {"tube": id}`, its state is CLIMB and the brain is off. A shove, a stun or a spell makes a climber lose its grip: it slides out. Kills in a tube drop their loot at the exit.
The rider moves on the client (`client/slide_ride.gd`), like all walking. The sim only sees where they are: `module("slides").in_tube(p)`, `p.node` = the exit, bowling and bites from `data/slides.json`. Bots ride through `carry()`. Event `slide{id, n, way}`: n zombies fell out, for the splash.

### Things that move people (sim/currents.gd, springs.gd, surges.gd, pumps.gd)
- **currents** adds the river's push to every zombie standing in it, before the brains run. Players are pushed by their own client (`client/fun/map_motion.gd`), from the same `world/water_flow.gd`. `on = false` for still water in tests, `moved` = zombies pushed this tick.
- **springs**: message `spring` from the client that jumped, checked for place and rate, then an event so the others see the board bend. The jump itself is the client's, like all walking; `core/rules.gd` lets it pass.
- **surges**: `G.surges[item id] = {s: ready|warn|run|rest, left: rounds}`, event `surge{id, a: warn|go|end, t: seconds since then, pid, n}`. Late joiners get the running one with its `t`. Kills have no owner (tag `water`), at most `per_tick` a tick.
- **pumps**: `G.pumps[item id] = true|false`, reset with every new game. `hold_use.gd` is the shared "hold F for n seconds" and checks distance and power on the host.
- Dev: `surge{id, go: true}` makes it ready again, with `go` it starts at once. `pumps{on}` runs both, or sets them back.

### For other modules
`module("abilities")`: `free_cast(p, spell, mul, aim, ctx)`, `run_of(p, spell)`, `ledger(p)` (the sim's idea of mana, cooldowns, spare casts), `cool(p, spell, secs)`. Fired hooks: `cast` (thunderclap from above and mini_nuke: when it goes off), `impact`, `wall_hit`, `absorb`, `blip`, `expire`, `react`, `bump` (ball). A spare cast is used first, costs nothing and starts no cooldown.
Glow-ups of a spell: `AbilityRules.trick(stats, spell, name)`, the numbers under `with.<name>` in spells.json then lie over the plain ones. What is in the slots: `Loadout.put(sim, p, id, slot)`, nothing else writes `p.spells`. Solid ice: `module("ice_walls")`. Bots: `sim/bot_magic.gd`.
Dev: `cast{spell, mul}` free, 6 m ahead · `surf{kind, r}` · `spell{id, slot, with: [names]}` any spell on any key · `spell{luck: anvil mallet fizzle}` the next roll of Toon Trouble · `rest` full mana.
**Different from CONTENT.md**: a fire wall is a few long lines, not a row of circles · two more rows in the table, `ice_on_fire` (new ice on fire is water at once) and `freeze_live` · a cancelled Fire Blast waits 3 s · blows on a dome: 3 at once, one each 1.1 s.

## Messages (vectors are Vector3)
The host tracks `row.grenades` and `row.grenade_max`. A throw spends one grenade and permits one explosion. A wall purchase fills the pouch and unlocks future Full Pockets refills for that player. Loud Noises adds only the round bonus and extra capacity. Neither a fresh game nor a new round grants ordinary grenades.

In: `i{pos,yaw,pitch,f,mana?}` `fire{w,o,d:[dir]}` `hit{w,h:[[id,head]],last}` `boom{w|'grenade',pos,n}` `nade{w?,o,d}` `melee{ids,heavy}` `blade{ids,air}` `knife{on|look}` `cur{i}` `revive{id,on}` `ping{c,ms}` `chat{m}` `emote{e}` `ready{on}`; host only: `start restart lobby set{map,difficulty,seed} kick{id} host{id} bot`.
Events changed from the browser game: positions are `pos`, `dmg.from` is a Vector3, `zdie{id,ty,pos,head,by,how,dir,bits}`, `zhit{id,by,n,head}` (n = damage this tick), `pts{pid,n,why}`, `react{kind,pos,r,by}`, `surf{a:add|morph|end}`, `fall{id,pos}` and `rain{id,pos}` for pocket holes, `ring{pos,r,by}` for a push, `toast{key,vars}`. Nobody = player id 0.
Snapshot player row: `[id, pos, yaw, pitch, flags, weapon index, been in the machine 0/1, tier]`.
F2 opens the owner's panel in the menu, lobby and game. F6 opens feedback for everyone. A source run with `--dev` also permits the local player. On each connection the room sends a fresh challenge in `welcome`. The owner signs it with the player ID and room code. The room checks the signature against `data/owner.pub`. Hosting or rejoining a seat grants no access by itself. Only the public key ships. Keep `user://owner.key` outside the project. The one-time setup tool `tools/owner_key.sh` refuses to replace an existing pair.

The panel sets `panel: true` and gets a private `dev_result {ok, text}`. A paused solo room handles the message and publishes state and a roster immediately. Read `god` and `unlimited` from the player row and `freeze`, `slow` and `calm` from `g.dev`. Missing switches are off. The run and result keep `tested` until a fresh game. See `ui/dev/dev_actions.gd` for row and search commands.

Dev commands (`{t:'dev',cmd}`): `round n` · `spawn n ty` · `weapon w tier pap` · `knife w next?` · `gloves w next?` · `case w tier` (`next` = the case gives it next time) · `points n` · `god on?` · `unlimited on?` · `calm on?` · `freeze on?` · `heal` · `give w tier pap mods` · `crate id` · `status id secs power nearest?` · `surf kind r` · `bot n`.
