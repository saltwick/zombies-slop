# Content: the exact rules behind the data

Tables: `data/{perks,mods,signatures,glowups,schools,spells,blip}.json`. Why it is this way: `DESIGN.md`. How the sim is built: `ARCHITECTURE.md`.
Check after every edit: `node godot/tools/content_lint.mjs` (add `--report` for the economy and damage tables). **The lint reads the tables marked `lint:` in this file**, so a new stat, event, condition or action needs a row here first.
All numbers are starting values from arithmetic. None has been played yet.

Contents: 1 text · 2 one damage rule · 3 effects · 4 stats · 5 events · 6 conditions · 7 actions · 8 order, limits, loops · 9 perks, mods, wash, signatures · 10 glow-ups · 11 abilities · 12 reactions · 13 prices and economy · 14 sample builds · 15 predictions · 16 what is still missing in code

## 1. Text
Every entry has `name`, `desc` (plain and exact), `icon` (file in `assets/icons`), `flavor` (empty, for the copywriter). Perks also have `base` and `twist`, two short lines for the shop prompt.
A `{path}` in a text is filled from the entry itself. A path that starts with a number looks into `effects`: `{0.add}` = `effects[0].add`. Suffix: none = the number, `%` = times 100, `~` = change against 1 in percent (`0.82` and `1.18` both give 18). Always show the number the data has, never type it into the text. Reference implementation:
```gdscript
static func describe(row: Dictionary, text: String) -> String:
	var re := RegEx.create_from_string("\\{([a-z0-9_.]+)([%~]?)\\}")
	for m: RegExMatch in re.search_all(text):
		var at: Variant = row
		for key: String in m.get_string(1).split("."):
			if at is Dictionary and key.is_valid_int(): at = (at as Dictionary).get("effects", [])
			at = at[int(key)] if at is Array else (at as Dictionary).get(key, 0.0)
		var v: float = float(at)
		match m.get_string(2):
			"%": v = roundf(v * 100.0)
			"~": v = roundf(absf(v - 1.0) * 100.0)
		text = text.replace(m.get_string(0), str(int(v)) if is_equal_approx(v, roundf(v)) else String.num(v, 2))
	return text
```
For spells and Blip show the player's *current* numbers: put the values after stats into a copy of the row, then describe that.

## 2. One damage rule
**Everything without a gun behind it does `k` x `RH`.** `RH` = `sim.rh()`: the health of a walker this round, times the difficulty curve `effect_power` (1 up to round 20, then 8% less per round; docs/BALANCE.md says why). `dot` is the same per second. Hooks set off by a hit may use `power` instead: a share of that hit.

Why not flat damage with growth: walker health goes from 550 (round 5) to 4990 (20) to 18499 (30). A flat number with +8% a round is 1.4 kills at round 5 and a tickle at 30. With `k`, "two casts kill a crowd, one cast and a bullet each also do" stays true in every round. What scales with the round is how many zombies come, and mana does not. So an ability always helps and never carries: a base Fireball is 0.69 per target, one short of a kill, on purpose.
- Damage bonuses still multiply `k`, tier and Gun Wash never do.
- **Big ones** (boss, llama, heart) take `min(k x RH x bonuses, boss x max_hp)` per hit; `boss` is on the spell, default 0.01 for hooks, 0.002 per second for patches. Big Lads (8 RH) take normal damage.
- `RH` ignores the zombie's own type factor. A dog (0.5) dies to half a spell.
- **Migration**: `surfaces.json` and `reactions.json` hold `dmg`, `dps` and burning powers that go through `Hooks.round_growth`. Change that one function to `return sim.diff.zombie_hp(maxi(1, int(sim.G["round"]))) / 550.0`. Then `550 = 1 k`, no data has to be rewritten, and every number follows this rule. Section 12 has the values.

## 3. Effects
An effect is a `stat` or a `hook`. Sources: `perk:id`, `glow:id`, `glove:id`, `mod:id`, `sig:weapon`, `up:school.id`, `up:blip.id`, `power:id`, `house:id`, `drink:id`.
- `{"stat": S, "tag": T, "add": x}` or `"mul"`. `value = (base + sum of add) x product of mul`. `tag` = only when asked with that tag. A stat without base is a switch or starts at 0.
- `{"hook": EVENT, "do": ACTION, ...}`. Fields every hook may have:

<!-- lint:common -->
| Field | Meaning |
|---|---|
| `hook` | the event, section 5 |
| `do` | the action, section 7 |
| `tag` | the event must carry this tag |
| `if` | one condition or a list, all must hold, section 6 |
| `need` | the event's `n` must be at least this |
| `every` | only each n-th time, counted per effect and player after `tag`, `need` and `if` passed |
| `every_s` | with `tick`: seconds between two runs |
| `gap` | with `every`: more seconds than this between two events start the count again |
| `chance` | 0..1, rolled last |
| `icd` | seconds until this effect may run again, per player |
| `around` | where: `it` (default, the event's place), `me`, `aim` (`dist` metres in front of me on the floor), `from` (blip: where I left) |
| `dist` | for `around: aim` |
| `delay` | seconds to wait |
| `near`, `above`, `spent`, `fell` | copies of the number in the condition, only so the text can show it |

- **Growing numbers**: any number `X` may have `X_per: {of, k, from, max}`: `X + min(max, k x max(0, value - from))`. `from` defaults to 0. `of`:

<!-- lint:of -->
| Of | Value |
|---|---|
| `crowd` | other zombies within 5 m of the target |
| `nth` | how many this shot or throw hit before this one (first = 0) |
| `dist` | metres from me to the target |
| `speed` | my speed, m/s |
| `drop` | metres fallen since the highest point |
| `mag` | magazine size of the gun |
| `spent` | bullets fired since the last reload |
| `head_streak` | headshots in a row with a gun, before this one |
| `kills` | kills of this cast or field |

- **Bound to the gun**: mods and signatures only hear events of their own gun (`shot`, `reload`, `swap`, `tick` while held, hits by it). They need no tag. A `buff` they give is for the player unless `"bound": true`.
- **Stacks**: a glow-up taken twice is in the source list twice, so its hooks run twice.
- A glow-up that belongs to a class is stored as `glow:class_act@smg`: `Effects.of` cuts at `@` and puts that word where the data says `$class`.

A grenade peg uses `{"id":"frags_docks","kind":"grenades","cx":3,"cz":22,"fx":1,"fz":0,"room":"docks"}`. Use a free wall like a gun peg, outside the starting room. The coordinates are an example. Omit `weapon` and `cost`. The price and pouch size come from `data/combat.json` under `grenade` (250 points for 4).

**Tags of a hit.** Gun: `gun`, `bullet` or `explosive` or `melee`, the class (`handgun smg shotgun rifle lmg sniper launcher wonder melee special`), its element, `underdog` when its native tier is common or uncommon. Thrown Dave: `toss`. Knife: `melee knife`. Grenade: `explosive grenade`. Ability: `ability`, school id, spell id, then the spell's `tags`. Patches: `surface`, burning: `dot fire`. Reactions: `ability reaction`. Slams and body checks: `slam`. Stepped on: `stomp`.

## 4. Stats
"Client" and "sim" say who asks. Cap = the asker clamps the result.

<!-- lint:stats -->
| Stat | Base | Unit | Asked by | Tags | Cap | Meaning |
|---|---|---|---|---|---|---|
| `damage` | hit | x | sim | hit tags | bonus x0.25 to x8 | damage of a hit; the cap is on player and gun bonuses together, without tier, wash and head |
| `head_mult` | gun's | x | sim | hit tags | 12 | headshot factor |
| `damage_taken` | amount | x | sim | `self fall zombie spit boss` | min x0.25 except 0 | damage to me |
| `damage_to_mana` | 0 | share | sim | | 0.6 | this share is paid 1 for 1 in mana while there is some |
| `damage_to_heavy` | 1 | x | sim | spell | 4 | extra factor against Big Lads |
| `max_hp` | 100 | hp | sim | | 40 to 500 | |
| `regen`, `regen_delay` | 40, 4 | hp/s, s | sim | | | as in the browser game |
| `bleedout` | 45 | s | sim | | 90 | |
| `revive_speed` | 1 | x | sim | | 4 | |
| `self_revive` | 0 | switch | sim | | | alone: up by yourself once |
| `cheat_down` | 0 | share | sim | | 0.5 | a blow that would down me leaves this share of max health and 1.5 s of safety |
| `cheat_rounds` | 0 | rounds | sim | | | rounds until `cheat_down` works again |
| `move_speed` | m/s | x | client | | x1.8 of base | walking and sprinting together with all buffs |
| `jump_speed` | 6.4 | x | client | | 10 | |
| `gravity` | 18 | x | client | | min x0.4 | |
| `extra_jumps` | 0 | n | client | | 3 | jumps in the air, back on landing or `launch` |
| `slide_time` | 1.3 | s | client | | 4 | drag falls by the same factor |
| `glide` | 0 | switch | client | | | hold jump: fall at 2.2 m/s |
| `air_run` | 0 | m | client | `lightning_sprint` | 8 | metres over nothing before you fall |
| `self_push` | 1 | x | client | | 2 | throw by your own blasts |
| `weapon_slow` | 1 | x | client | | | how much of a heavy gun's slowness counts |
| `fire_rate` | rpm | x | both | gun tags | x2.5 | the sim's rate bucket uses the same value |
| `reload_time` | s | x | client | gun tags | min x0.25 | |
| `mag_size`, `reserve` | gun's | x | client | gun tags | x3 | |
| `spread`, `recoil` | gun's | x | client | gun tags | | |
| `pellets` | gun's | n | both | gun tags | x2 | |
| `pierce` | gun's (1) | n | both | gun tags | 24 | |
| `bullet_size` | 0 | m | client | gun tags | 0.5 | |
| `bullet_knock` | 0 | m/s | sim | gun tags | 12 | |
| `homing` | 0 | degrees | client | gun tags | 12 | bullets: aim help cone to the chest; projectiles: turn towards it at 40 degrees/s |
| `projectile_speed` | 1 | x | client | gun tags | 2 | |
| `sprint_fire` | 0 | switch | client | gun tags | | |
| `blast_radius` | 1 | x | sim | hit tags | 1.8 | guns and grenades. Abilities use `ability_radius` |
| `tag_fire`, `tag_ice`, `tag_shock` | 0 | switch | sim | gun tags | | hits count as this element too: damage tags and `touch` on patches |
| `grenades` | 0 | n | both | | 3 | extra grenades per round and extra pouch space |
| `knockback` | 1 | x | sim | hit tags | 3 | |
| `knife_heal`, `melee_rate`, `melee_range` | 0, 1, knife's | hp, x, m | both | | range 4 | |
| `knife_floor` | 0 | k | sim | | 1 | a knife hit does at least this many RH, compared after all bonuses |
| `wear` | 1 | x | sim | | | |
| `kill_points` | points | x | sim | hit tags | x5 | |
| `price` | 1 | x | both | `door gun perk box altar bench wash crate` | min 0.5, 0 allowed for free picks | |
| `luck` | 0 | n | sim | | 3 | claw machine tiers x(1 + 0.5 luck), 35% chance at the bench that the mod you did not pick comes along for nothing (`progress.bench.both_per_luck`, needs an empty slot), offer odds +3% Spicy and +1% Unhinged each |
| `glow_rerolls` | 0 | n | sim | | 3 | per offer |
| `pickup_radius` | 1.7 | m | sim | | 8 | not for `coins` |
| `drop_life` | 1 | x | sim | | 3 | |
| `weapon_slots`, `perk_slots`, `spell_slots` | 3, 5, 2 | n | both | | 4, 7, 3 | |
| `mod_slots` | tier table | n | both | gun tags | 5 | |
| `tier_up` | 0 | n | both | class | 2 | counts as a higher tier, never above unreal (bananas stays bananas) |
| `sig_early` | 0 | switch | both | | | guns with native tier common or uncommon have their signature at once |
| `mana_max` | 100 | mana | client | | 200 | |
| `mana_regen` | 7 | mana/s | client | | 24 | |
| `mana_cost` | spell's | x | client | `blip`, school, spell | min x0.4 | |
| `air_mana_cost` | 1 | x | client | school | | only when I start the cast in the air |
| `cooldown` | spell's | x | client and sim | `blip`, `ability`, school, spell | | |
| `ability_charges`, `charge_secs` | 0, 0 | n, s | client | `blip`, spell | 2 | spare casts that cost no mana, one comes back every `charge_secs` (two sources: the longer time) |
| `ability_radius` | spell's | m | sim | school, spell | x2 | |
| `ability_range` | spell's | m | both | `blip`, spell | 40, blip 26 | |
| `ability_length` | spell's | m | both | spell | 20 | painted line, ice strip, ice wall |
| `ability_width` | spell's | m | both | spell | x2.5 | ice strip, ward |
| `spell_trick` | 0 | switch | both | `spell.trick` | | another behaviour of a spell: the row under `with` in spells.json goes over its numbers |
| `ability_secs` | spell's | s | both | school, spell | x2.5 | how long the thing stays |
| `ability_delay` | spell's | s | both | spell | min 0.3 | |
| `ability_count` | spell's | n | sim | spell | see 11 | jumps, zombies carried, extra pillars |
| `ability_jump` | spell's | m | sim | `shock` | 12 | reach of one lightning jump |
| `extra_power` | 0 | share | sim | spell | 1 | strength of the extra ones from `ability_count` |
| `charge_time` | spell's | s | client | spell | min 1 | |
| `charge_walk` | 0 | switch | client | spell | | full speed while charging |
| `bubble_hits` | spell's | n | sim | `bubble` | 40 | |
| `return_max` | spell's | k | sim | spell | 3 | |
| `halo_revive` | 0 | s | sim | | | 0 = off, else the time a full revive in the ring takes |
| `hole_heavy`, `anvil_random`, `bubble_rolls` | 0 | switch | sim | | | |
| `blip_return` | 0 | s | both | | 5 | |
| `status_time`, `status_power` | 1 | x | sim | status id | table's `max`, power 1.3 | |
| `surface_time`, `surface_radius` | 1 | x | sim | kind | 3, 2 | |
| `patch_speed`, `patch_damage`, `patch_reload`, `patch_heal` | 0, 1, 1, 0 | share, x, x, hp/s | sim | kind | 0.5, 1.5, min 0.5, 20 | read from the **owner** when the patch is laid and stored in it; everybody standing in it has them. Two patches: the best one counts |

## 5. Events
"By" says who fires it. The context keys are what conditions, `_per` and actions may use. `n` is the number the event is about.

<!-- lint:events -->
| Event | When | Context | By |
|---|---|---|---|
| `pre` | before a hit is applied. Only `scale` belongs here | h, z, pos, dir, tags | sim |
| `hit` | a hit took health, the killing one included | h, z, pos, dir, tags, before | sim |
| `kill` | it died. After `hit` | h, z, pos, dir, tags, before, overkill | sim |
| `multikill` | once when one shot, blast or cast has killed `need` zombies | pos, tags, weapon or cast, n | sim |
| `shot` | trigger pulled | pos, dir, tags, weapon, n = shots since reload | client `fire` |
| `shot_done` | all hits of a shot are known | tags, weapon, n = bodies hit | sim |
| `impact` | a rocket, blast, thrown thing or aimed spell arrives | pos, tags, weapon or cast, amount | sim |
| `expire` | a field or spell with a duration ends (hole gun, bubble) | pos, tags, kills | sim |
| `reload` | reload begins | weapon, n = `spent`, empty, mag_targets | client `did` |
| `swap` | a gun was drawn | weapon | sim |
| `cast` | a spell was cast and paid for. Not for free casts | pos, at, tags, spell, mana | sim |
| `wall_hit` | something I threw with a spell hits a wall | z, pos, tags | sim |
| `absorb` | bubble, plate or stance took a hit | z, pos, tags, n = damage | sim |
| `blip` | arrived | pos, from, n = metres | sim |
| `land` | on the floor after a fall | pos, n = `drop` | client `did` |
| `slide` | slide starts | pos | sim (flag) |
| `bump` | I touch a zombie while sprinting, sliding, in the air, riding or in the ball. Once per zombie per second | z, pos, dir | sim |
| `stomp` | I fall onto a small zombie: feet above 60% of its height, at least 2 m/s down | z, pos | client `did`, checked |
| `hurt` | I lost health | pos, from, z, n | sim |
| `down`, `revived` | me | pos | sim |
| `revive` | I revived `who` | pos, who | sim |
| `cheated` | `cheat_down` saved me | pos | sim |
| `react` | I finished a reaction, or my patch was used by somebody | pos, tags = reaction id | sim |
| `friend_kill` | another player's kill within the effect's `r` of me | z, pos, who | sim |
| `round_start` | round begins; also once when picked in the middle of one | n | sim |
| `tick` | 20 times a second, use `every_s` | pos, weapon | sim |

New client reports: `{t:'did', k:'stomp', id}` (sim checks 1.6 m distance and my falling, 6 a second). `reload` needs `n`, `empty` and, for `main_fuse`, nothing: the sim remembers the last 5 zombies hit since the last reload.

## 6. Conditions
A leading `!` turns one around. `a|b` = one of them. `name:value` carries a number. Any status id (`burning chilled frozen wet shocked marked flattened tiny tripped blinded pinned`) = the target had it **before this hit**. Keep `status_bits` and `hp` from before the hit in the Hit (`before`), or a spell that chills would freeze its own target at once.

<!-- lint:conditions -->
| Condition | True when |
|---|---|
| `airborne`, `sliding`, `sprinting`, `aiming`, `downed` | my flags |
| `still` | moved less than 0.3 m/s for 1 s |
| `ball` | I am in the hamster ball |
| `low_hp`, `high_hp` | under 35%, over 75% health |
| `alone` | nobody else is standing |
| `small`, `elite`, `big` | target: can be thrown / Big Lad or bigger / boss class |
| `head`, `last_round`, `empty` | headshot, last bullet of a magazine of 5+, empty gun reloaded |
| `full` | target was unhurt |
| `new_target` | not the zombie my last hit was on |
| `near:m` | target within m metres |
| `above:m` | my feet at least m metres above the target's |
| `spent:n`, `fell:m`, `bodies:n` | bullets used, metres fallen, zombies hit by this shot |
| `zombie_within:m` | some zombie is that close to me |
| `near_downed` | a downed friend within 3 m of where I arrived |
| `me_on:kind`, `on_friend_surface` | I stand on that kind of patch (anybody's; `fire`: only mine) / the target stands on a patch of another player |
| `buffed:stat` | a `buff` from the same source on that stat is running |

## 7. Actions
20 actions. All damage they make is `linked`: it pays no "hit" points, does pay the kill, and never sets off a hook. `power` and `k` are alternatives.

<!-- lint:actions -->
| Action | Parameters | Exactly |
|---|---|---|
| `scale` | `mul` | `h.amount *= mul`. Only in `pre`. All scales of one hit multiply, together at most x6 |
| `strike` | `k`, `cur`, `execute`, `boss`, `knock`, `tags` | takes health from the target: `k` x RH, or `cur` x its health left, or everything if less than `execute` x max is left. Big ones lose `boss` x max health and nothing from `cur`/`execute` |
| `explode` | `k`, `power`, `r`, `knock`, `tags`, `status`, `secs`, `dot`, `cone`, `n` | everything within `r`, 60% less at the edge. Skips the target if it came from a hit. `knock` below 0 pulls. `cone`: degrees to each side of my aim. `n` with `delay`: that many blasts, one every `delay` s. `status` for `secs` on survivors, burning with `dot` |
| `chain` | `k`, `power`, `n`, `r`, `of`, `tags`, `status`, `secs`, `look` | to the nearest zombie not hit yet, `n` jumps of at most `r`, full strength each. `of: overkill`: `power` x the damage that was too much |
| `knock` | `r`, `speed`, `stun`, `cone`, `from`, `touch` | throws small ones away from the centre (`from: me`: away from me), 0.4 s, then `stun`. Speed below 0 pulls, 0 only stuns. `touch`: element that meets patches there |
| `status` | `id`, `secs`, `power`, `dot`, `r` | on the target, or on all within `r` |
| `surface` | `kind`, `r`, `ttl` | a patch that is mine. Patches made here hurt but set off nothing |
| `heal` | `n`, `who`, `r` | health now. `who: team`: friends within `r` too |
| `mana` | `n`, `refund` | mana, or this share of what the cast cost |
| `ammo` | `n`, `frac`, `to`, `pay`, `guns` | bullets into `mag` or `reserve` of the gun of the event, else the held one. `pay`: taken from the reserve, else free. `frac` of full. `guns: all` |
| `points` | `n`, `mul`, `frac`, `max`, `who`, `r` | n points; or (mul - 1) x what this kill paid; or frac of my points up to max. Not doubled by OVERTIME PAY. `who: team`. `r`: with `friend_kill`, how close the friend must be |
| `buff` | `stat`, `for`, `add`, `mul`, `secs`, `stacks`, `uses`, `who`, `bound` | a temporary stat effect with tag `for`. Again: time restarts, one stack more up to `stacks` (default 1). `secs: 0` = until used or the game ends. `uses`: gone after that many hits (damage, pierce, tags) or purchases (price) |
| `safe` | `secs`, `who` | cannot be hurt. `who: both` = me and `who` of the event |
| `drop` | `kind`, `n` | see below |
| `summon` | `what`, `secs`, `every_s`, `k`, `r`, `max`, `hide`, `follow` | see below. More than `max` from the same effect: the oldest goes. `secs: 0` = until the game ends |
| `cast` | `spell`, `mul`, `aim`, `n` | a free spell at `mul` x damage, no mana, no cooldown, no `cast` event, its damage is `linked`. `spell: same` = the one just cast, or the card just drawn. `aim`: `it` (default), `crowd` (most zombies within 4 m of each other, in sight, 20 m), `strongest` (most health in 25 m), `mag_targets` (each of the last `n` zombies hit) |
| `cooldown` | `what`, `secs`, `frac` | `blip`, `spells`: that much sooner |
| `launch` | `up`, `back` | sets my upward speed to at least `up`; adds `back` m/s against my aim (at most 14 up, 17 flat). Gives `extra_jumps` back |
| `bleed` | `n` | seconds more before I bleed out, never above the full time |
| `grant` | `what`, `n` | `mod_or_points`: a random free mod for the held gun, or n points when no slot is free |

**Buffs** live in `p.buffs {key: {stat, tag, add, mul, end, stacks, uses, source}}`. Give `Stats` a `set_buff(key, effect, stacks)` and `clear_buff(key)` that write the same tables as `rebuild` and clear the cache; send changes in the player's row (`buffs`), because speed, reload and price are the client's. Do not rebuild all stats for a buff.
**Drops**: `coins` = a pile, 50 points when it lands, +25 a second up to 400, stays 26 s, picked up only by walking over it (1.7 m, no magnet), by anybody, at most 6 on the map. `candy` = 30 points and 10 health, 15 s, magnet works. `powerup` = the next one from the normal bag, counts for the four a round.
**Summons**: `cutout` = zombies within `r` that see it want it instead of me, no health; `hide`: they also forget me for `secs`. `bread` = the same without `hide`. `goose` = runs at 6 m/s within 8 m, pecks the nearest zombie every `every_s` for `k` and turns it towards the goose for 1 s; `follow`: stays near me. `bees` = a field like the B Gun's, quarter damage. `storm` = above me, hits a random zombie in sight within `r` every `every_s` for `k`, touches `shock`.

## 8. Order, limits, loops
**Order of one hit**: base (or `k` x RH) → tier and wash → player `damage` → gun's own `damage` → head → status on the zombie → `pre` scales → big ones' limit → ONE BONK → health → points → knock → statuses → `hit` → `kill` → `multikill` → reactions.
**Sources run in this order**: perks, glow-ups (as taken), gloves, ability upgrades, power-ups, then the gun's mods, then its signature.
A hit made with `power` has all bonuses inside already: it skips tier, wash, `damage` and head. A hit with `k` gets `damage` bonuses for its tags, once.

**Limits** (one place each, `sim/damage.gd`, `sim/actions.gd`):

| Limit | Value |
|---|---|
| all `damage` bonuses of player and gun, buffs included | x8 |
| all `pre` scales of one hit | x6 |
| all "takes more damage" statuses together (tripped, flattened, marked...) | x2.5 |
| mana from `mana.n` | 8 a second |
| mana back per cast, all sources | 75% of its cost (only On the House gives 100%) |
| linked hits per player | 120 a tick, then drop the rest |
| free magazines and shells | once a tick per gun |
| `safe` from hooks | 5 s, then 3 s without |
| summons per player | 6, casts by hooks 4 a second |

**Why nothing runs forever.** Three rules: (1) a linked hit fires no `pre`, `hit`, `kill`, `multikill`, `impact`. (2) What a linked thing leaves behind is linked too: burning put on by a hook-made blast, patches from `surface`, geese, storms, free casts. (3) A free cast fires no `cast`. So each event you cause makes at most one generation of effects. Damage over time and patches from a **paid** cast do fire `kill`, not `hit`.

**Combinations checked on paper**

| Combination | Result | Kept in check by |
|---|---|---|
| Everybody Goes Off + Spicy Rounds + Fireball | a kill on a burning zombie hurts 3 m for 0.5 RH and lights the neighbours | the blast's kills do not explode again; you must shoot the next one |
| Second Helpings + Snack Reload + a big magazine | a leaf blower reloads half as often in a crowd (40% of the magazine every 8th kill) | reload effects (Jitter Juice, Main Fuse, Heartburn) never happen then: a real choice |
| Brain Fizz + Second Hand Smoke or Extra Flat | up to 75% of a cast comes back | refund limit, casts still cost at least a quarter and the cooldown |
| Hard to Reach Spots + Moon Boots + Crowd Surfer | you may never touch the floor | meant to be. Gobbers still reach you, mana limited to 8 a second |
| Glass Ego, Heavy Handed x3, Second Helpings, Big Boned Bullets | 1.6 x 1.73 x 2 x 1.8 = x9.9 | x8 limit |
| Last Word + Half Past Noon + Get-in-the-air bonuses | 6 x 1.4 x 1.8... on one bullet | `pre` limit x6; the x4 draw is a `damage` buff inside x8. One huge bullet per magazine is fine, big ones have 80 000+ |
| Doorbuster Deals + Coupon Book x2 + sale | 0.82 x 0.77 x 0.7 = 0.44 | price never under 0.5 |
| Bubble + Quiet Carriage + Open Plan + Brain Fizz | 6 s cover, then 18 s without | cooldown starts when it ends, 16 to 26 hits, big ones pop it with one slam |
| Fumigation or It Lingers + any fire gun | a 0.8 RH blast every 1.5 s where you kill | `icd` 1.5, gas must exist first, linked |
| Half of Everything late | two shells take 75% of anything small at any round | 8 m, two shells, nothing on big ones |
| Full Stop + Smash Hit | two cheap casts, then a hit each, kill any small crowd | radius 2 m, 36 mana, elites only chilled |
| Pyramid Scheme x4 players | everybody earns 12 per kill of everybody | needs all within 10 m, about +25% income |

## 9. Perks, mods, the Gun Wash, signatures
- **Perks** (9, five slots, prices in `perks.json`). `perk_costs` in `economy.json` stays the fallback.
- **Mods** (18 to buy, 3 that the wash gives). `kinds` = weapon kinds it fits, `min_mag` = smallest magazine before `mag_size` effects, `weight` for the bench roll. Never two of the same on one gun. Slots by native tier: 4, 3, 2, 1, 1. The bench shows 2 (3 with `luck`), the choice stays the same until bought or the round ends.
- **Gun Wash**, 5000, once per gun: x2.5 damage, x1.5 ammo, `pap_name`. Signature awake when `(washed and tier >= epic) or (sig_early and native tier <= uncommon)`; check again whenever tier, wash or `tier_up` changes. Washed but not epic: roll `el` (`fire ice shock`), source `mod:el_<el>`, takes no slot. The element stays when the signature wakes. 10000 rolls it again, never the same.
- **Signatures** (30, by weapon id). `player_bound: true` (Ego Deflator): the source belongs to the player while they own the gun, because the hit is a foot.

What changes in how you use the gun: Tetanus wants the middle of a crowd, Burp Gun wants half empty reloads in their faces, Grandpa's Argument wants 8 m, Jobsworth wants only heads, Tea Break reloads *inside* the crowd, Leaf Blower is held down and fans fires, Reheater wants two blasts on the same spot, Royal Plunger sets up its own water, Sleeve Surprise never lands, Mild West is drawn and put away, Bug Sprayer needs a friend with matches, The Apology buys time, The In-Laws fly, Dual Regrets sweep, Sixty Percent Off is what you hold before you shop.

## 10. Glow-ups
114: 42 mild, 43 spicy, 29 unhinged. `kind`: stat, passive, quest, weapon, ability.
- After round 1 everyone gets a private free draw of one spell per job. Glow-ups follow after rounds 3, 6, 10, 14, 18, then every fourth round. Set the list in `progress.glow.rounds`. The last gap repeats.
- Each offer rolls one rarity for the team (80/18/2 for the first two, then 6 points from Mild to Spicy and 4 from Mild to Unhinged each time, plus the best player's luck). The first offer reserves a card for a carried spell. Then each player: all entries of that rarity whose `requires` hold and whose `stack` is not used up, drawn by `weight` without repeats, three cards. A `requires` with `school` counts double weight, a glow-up of a spell I carry (`spell`) four times. At most one card of kind `stat` in Spicy and Unhinged (there are none), at most two in Mild. Fewer than three left: fill from the rarity below.
- **spell**: the glow-up belongs to that spell: only offered while it is in a slot, asleep while it is not. `replaces: [ids]`: the stronger version takes their place, they are not offered after it.
- **requires**: `{school}` = a spell of that school in a slot, `{any_school: true}`, `{class: [..]}` a gun of one of these classes in the hands, `{weapon: id}` this weapon carried (Banned Deck), `{native: [..]}` same for native tier, `{players: n}` n online.
- **grant**: once, when picked, for the gun in the hand: `mods` n random ones (extra slots are made if needed), `tier` up to `tier_max`, `banana`, `perks` random not owned, `spells` that many cost 0 at an altar, `free_ups` the same for Blip upgrades at the tutor.
- **quest**: `{event, filter, need, team, reward: "effects"}`. Count events that pass the same `tag` and `if` checks as a hook. The glow-up is in the source list only once the count is full. `team: true`: one counter, everybody who picked it gets the reward. Quest counting hears linked kills too.
- Undo Button: health comes back only if it was more, and never from downed.

## 11. Abilities
The client predicts mana and cooldowns. The sim checks the same rules plus range, sight from the eye, ownership and the message rates in `abilities.net`. Cast message as in ARCHITECTURE. A spell cannot be cast while downed, seated or in the chair. `edge` = share of damage lost at the rim. FREE REFILLS make mana 0, cooldowns stay. Each spell calls `surfaces.touch(pos, r, touch, by)` where it lands.
What a player carries: `docs/MAGIC.md`. Keys E, Z (5 for a third slot): tap for `projectile lock strip self luck`, hold to aim and let go for `spot near wall`, hold to work for `paint`, `ward` and Chain Lightning. The wheel takes a spell in the hand: left mouse casts it.

**Blip**: exactly the browser's Flicker landing rules (`client/powers.js` blinkTarget), numbers in `blip.json`. `fx`: cut-out stays `cutout` s.

| Spell | Exactly |
|---|---|
| Fireball | straight, no drop. Explodes on the first body, wall or floor. Extra ones fly `fan` degrees to the left and right |
| Fire Wall | a stream while the key is held, up to `len` m, `range` m away. Sticks to floors, walls and door frames, breaks at gaps. Zombies walk round (`avoid`), or wait 3 s and come through burning |
| Ice Patch | a strip from the feet along the look, `len` x `width`, bends with stairs and slopes, ends at walls and ledges. `spread` s until it is all there. `solid`: `iced` instead of `chilled` |
| Ice Wall | five blocks in a row across the look, each `hp` blows. Row and height shrink in doorways and under ceilings. Solid in the grid of host and clients. What takes how much off a block: `ice_wall` in abilities.json. A way round costs `avoid` cells, more than that and they break it |
| Chain Lightning | nearest zombie within `cone` degrees of the crosshair, needs sight. Next jump: nearest within `jump` not hit yet, at most 14. Wet targets: `overcharge` |
| Thunder | everybody within `r` in a cone of `wide` degrees along the look, needs sight. `knock` throws them, `wall_k` when a wall stops them. Fire and water in the cone spread onwards (`fanned_flames`, `splash` in reactions.json). `with`: the values the glow-ups put in its place |
| Holy Beam | circle on the floor, `delay` s later the pillar, 12 m up through bridges and balconies, not through a closed ceiling. x2 instead of the holy bonus on marked, not both |
| Healing Halo | the patch. Heals the caster too. Ring height 3 m |
| Toon Trouble | one roll by the host (`odds`), never `fizzle` twice in a row, over many casts still `odds`. The anvil lands where I aim, the mallet always in front of me. A free one (glow-ups) is always the anvil |
| Pocket Hole | first press the way in, second press within `link` s the way out up to `exit_range` m from the first, else 8 m behind you. Zombies rain `delay` s later at the exit, flat. Friends pop out at the exit at once with `pop_up` m/s up; from a balcony it is also a lift |
| Ward | arc `width` x `height`, `front` m ahead, turns with the head at `ward.turn`. Load = weights that press (`ward` in abilities.json), the row behind counts half. No mana comes back while it is up. Never pushes into walls or over edges they would not take |
| Bubble Shield | tap: round me, held: where I aim, within `range`. Zombies inside at the start are pushed out. Spit is stopped at the rim. Friends walk through. Each swing at the rim is one hit |

The spells that are `off` (Fire Blast, Giant Snowball, Ice Lance, Thunderclap, Lightning Sprint, Guardian Angel, Anvil, Boxing Glove, Shield Charge, Return to Sender) and the upgrades in `schools.<id>.ups` still work in code; nobody can get them. `gives` and `needs` in there mean nothing any more.

**What glow-ups change**: a `spell_trick` lays the row `with.<name>` over the spell's numbers. All of them: `glowups.json`, rows with `spell`.

**Blip's upgrades** (`blip.tree`): `needs {ups, count}`. Each once, sold one after the other by the tutor in the order of `data/tracks.json`.

**How verticality pays**: the Ward pushes them down where they would jump anyway, letting go throws them off balconies, pillars reach other floors, an Ice Wall lifts whoever stands on it, holes are lifts.

## 12. Reactions: table for `reactions.json` and `surfaces.json`
The mechanism in `sim/surfaces.gd` fits. These are the exact numbers wanted, with `550 = 1 k` (section 2). Only the changes against today's file:

```json
{
 "reactions": {
  "live_water":    {"burst": {"dmg": 165}},
  "fanned_flames": {"spread": {"n": 6, "dist": 2.6, "grow": 0.9}, "ttl": 5, "burst": {"dmg": 110, "statuses": [["burning", 4, 44]]}},
  "holy_fire":     {"burst": {"dmg": 140}},
  "hole_geyser":   {"burst": {"dmg": 550, "statuses": [["burning", 4, 44]]}},
  "gas_bang":      {"burst": {"dmg": 440, "statuses": [["burning", 4, 44]]}},
  "shatter":       {"burst": {"dmg": 275}},
  "shatter_cold":  {"burst": {"dmg": 275}},
  "paper_planes":  {"k": 0.5, "power": null},
  "overcharge":    {"n": 3, "power": 0.6, "bonus": 10}
 },
 "surfaces": {
  "fire":       {"dps": 66,  "burning": [3, 44]},
  "live_water": {"dps": 110},
  "holy":       {"dps": 55},
  "holy_fire":  {"dps": 138, "burning": [3, 44]},
  "hole":       {"fall_damage": 330, "most": 8, "ttl": 7},
  "tesla_dome": {"dps": 140},
  "flame_dome": {"dps": 110, "burning": [3, 44]}
 }
}
```
| Reaction | Who meets what | Result | k |
|---|---|---|---|
| Steam Bath | fire on ice | water x1.15 for 12 s, steam x1.3 for 4.5 s, blind 3 s, wet 5 s | 0 |
| Live Water | shock on water | 5 s, stuns .45 s of every .5 s | .3 at once, .2/s |
| Big Freeze | ice on water, water on ice | ice x1.6 for 14 s | 0 |
| Fanned Flames | wind on fire | 6 more patches 2.6 m out, 5 s | .2 |
| Holy Fire | fire on holy, holy on fire | 8 s, heals 16/s | .25 at once, .25/s |
| Fire Geyser | fire on a hole | at the exit, 3.5 m; friends at the exit are thrown 10 m/s up, unhurt | 1 |
| Gas Bang | fire on gas | gas is gone, 1.3 x its size | .8 |
| Tesla Dome, Flaming Dome | shock, fire on a bubble | rim hurts, rest of the bubble's time | .25/s, .2/s |
| Zamboni | ball on ice | ball speed x2 (20 m/s), 3 s after leaving the ice | 0 |
| Hot And Cold | burning meets frozen | that one dies, shards 3.5 m, chill 2 s | .5 |
| Paper Planes | wind on a flat zombie | flies 12 m, hits up to 4 | .5 |
| Overcharge | shock on a wet zombie | 3 more jumps of 7 m | .6 of the hit |

Rules for all: damage is `linked` and carries `reaction`. The finisher gets the bonus; **the owner of the patch gets the same bonus and the `react` event** when it is another player (that is the thank you for setting up). Bonus at most 300 a round and player. A patch reacts at most every 0.6 s. Element guns and `tag_*` touch with r 0.5, at most 4 times a second. The clap touches with `wind` first, then `shock`.

## 13. Prices and economy

| What | Price |
|---|---|
| Perks | 1500 to 3000, all nine 19500, five about 10800 |
| Tier step at the bench | 1500, 3000, 6000, 12000, bananas 12000 + Emergency Banana; times native factor .7 .85 1 1.2 1.4 |
| Mod | 2000 + 1000 per filled slot |
| Gun Wash / other element | 5000 / 10000 |
| School with first spell | 2000 to 2500 |
| Second, third spell | 2000 to 3500 |
| Upgrade / capstone | 1500 to 3500 / 6000 |
| Blip upgrades | 1500 to 3500, all 20500 |
| Claw Machine / crate | 950 / 1500 |

**All of it** for one player: one school 26000 to 28500, Blip 20500, five perks 10800, one gun from its native tier to bananas with wash and all mods 35800 to 43200 (unreal guns 23800). Two schools, two guns, everything: about 175000.
**Income** on Normal, from the model in `DIFFICULTY.md` (paper, not play), without boards, drops, double points, revives:

| Round | Solo earned | Four players, each | What that buys (four players) |
|---|---|---|---|
| 8 | 15000 | 9000 | doors, 2 perks, a wall gun |
| 12 | 26000 | 16000 | + third perk, **wash or school** |
| 16 | 41000 | 24000 | the other one, rare or two mods |
| 20 | 62000 | 37000 | five perks and either an epic washed gun **or** half a school **or** the Blip tree |
| 25 | 99000 | 58000 | one thing finished, one half done |
| 30 | 149000 | 88000 | half of everything |

At round 20 a player in a team has a fifth of the total, at 30 about half, so what you buy stays a choice. Weak spots: solo after 25 money grows faster than wishes (rerolls and refills are the only endless sink); at round 5 to 8 a school (2500) competes with Big Lunch and the first door, which is wanted.
**Extra income effects**: Lucky Dip 16% of kill points, Clingy Cola about 10 to 16 a kill, Savings Account up to 500 a round, Pyramid Scheme about 25%, Collection Plate 15 a marked kill. None pays itself back faster than about 5 rounds at round 10.
**Mana check**: 100 + 7/s. A round of 70 s = 590 mana. Blips eat about a third, 390 left = 13 Fireballs. Five in range, half wasted on overkill, misses and stragglers: about 1.4 RH each = 18 kills of 72 (solo, round 20): 25%. With Brain Fizz and a full fire tree about 60 to 70%, for 30000 points and no gun upgrades. Early (round 5, 17 zombies) one good fire player can carry a round: accepted, it cost everything they had.

**A loved pistol against a boxed epic** (round 25, Second Helpings, 30% heads, 5 clicks a second): Tetanus Booster at bananas 35 x 7 x 2.5 x 2 x 1.6 x 5 = 9800 a second on one target, about x2 with four mods and the signature in a crowd, for 43000. Leaf Blower epic, washed, one mod: 68 x 2.5 x 2 x 20 x 1.1 x .75 x 1.35 = 7600, unreal 11400, for 7000 to 21000. The pistol wins if you aim, the blower if you do not want to. Bots must confirm.

### The bar (`data/drinks.json`, `economy.json` `bar`)
One drink on offer, the same for everybody. A purchase turns the bar to another one, never one of the last two. A perk is dearer or as dear but stays, a drink is for the next minute.

| Drink | Points | Time | Does |
|---|---|---|---|
| Sea Legs | 750 | 90 s | 30% faster, hip shots spread 60% wider |
| The Little Brolly | 500 | 120 s | 60% weight, hold jump to float, no fall damage |
| Bottomless Refill | 1000 | 75 s | reload in 40% of the time, walk 8% slower |
| House Courage | 1000 | 75 s | knife x4 and 0.8 m further, zombies hurt 30% less, bullets 25% weaker |
| Night Shift | 1250 | 60 s | fire rate x1.5, recoil x1.8 |
| Salt Rim | 1000 | 90 s | every kill heals 20, no regeneration |
| The Flambé | 1500 | 60 s | 30% of hits burn, you take 25% more damage |
| The Nightcap | 1250 | round end | +100 max health, walk 10% slower |

**Two at once**: the same drink again starts its time anew and does not count twice. Two different ones work side by side. A third pushes out the one with the least time left (`bar.most`). Time runs on while you are down, dying ends them all.

### Slot machines (`data/slots.json`)
A pull costs 5 points, always: no discount, no difficulty factor, and it is not a `buy` for hooks. It gives nothing. The jackpot (`chance` 0.002, one in 500) throws 22 things in 9.9 s: 14 token piles, 4 different power-ups, 4 guns rolled like the Claw Machine's. Then this machine rests for 180 s. Not more than 40 things lie on the floor, what does not fit is lost. Token piles pay flat, OVERTIME PAY does not double them.

**Expected value of a pull, price 5**: a pile is 70 on average (25 x4, 50 x3, 100 x2, 250 x1), so 980 points a jackpot = **1.96 a pull**. EVERYBODY OUT is among the four in 34% of jackpots and pays 400 a head, a Soggy Parcel in 33% and pays 750: together **2.73 alone, 3.54 with four players**, 4.6 if every one of those fell into OVERTIME PAY. Guns and the other power-ups are worth something but cannot be sold. `tests/test_slots.gd` fails if someone raises the loot over the price.

### Knives, gloves and the luggage case (`data/knives.json`, `gloves.json`, `crates.json`)
**The case**: one military case per map, called Unattended Luggage, in a quiet corner that changes from game to game (map variant `luggage`). No sign, no light, no marker, no tip: finding it is the joke. 1500 points: a gun 88%, a knife 7%, gloves 5%. Repeatable. The host rolls when it opens (5.4 s, `roll_time`), the reel is only a picture of that roll and never takes the mouse. After that the item hangs over the case for 25 s (`economy.json` `crates.wait`): F takes it. A gun goes where a free slot is, or swaps with the one in hand; a knife or gloves replace yours; the prompt says which. A gun you own comes out as a better tier or as ammo, a knife or gloves you wear pay 750 back. Not taken in time = 750 back. Going down or losing the connection for a moment pauses the clock.
Zombies no longer drop a crate: that would have announced the case. The slot machine's Soggy Parcel is now simply 750 points.

**Knife fields**: `dmg` and `k` add up (`k` = share of a walker's health this round, so a knife keeps up), `most` targets a swing, `arc` how far to the side (cosine, small = wide), `range` m, `knock` m/s and `stun` s on everybody hit, `lunge` m it carries you to the one you aim at, `cooldown` s, `effects` like any other source (`knife:id`). Limits on big ones: `combat.json` `melee`. `off: true` = never comes out of a case, but the dev panel and tests can still hand it out.

| Knife | Plays as |
|---|---|
| Sharpish Knife `bowie` | the one you start with: emergencies up to round 5 |
| Wide Berth `falchion` | the crowd: 8 at once, shoves them 8 m/s away, 0.6 s stun |
| Right of Way `m9` | the lancer: leaps 2.4 m, hits two for 105% of a walker |
| Social Butterfly `butterfly` | rhythm: each hit makes the next swings 8% faster, five times, gone after 2.5 s without one |
| Small Claws Court `karambit` | the survivor: each knife kill heals 18 |

All four found ones also block 40% of damage for 1.2 s after a hit. That is what makes standing among them possible.

Resting (`off`), and what each would need to come back:
- `huntsman` Kitchen Accident: a pizza wheel deserves to roll. Give it a throw that comes back; now it is a plain bigger number.
- `flip` Letter Opener: a reason to open things, such as extra points from a backstab. Now a weaker Social Butterfly.
- `gut` Tin Opener: strip armour or shields off Big Lads and the bosses. Now one slow hit without a use.
- `gold` Golden Toenail: 2500 damage kills everything to round 15 and is the toenail joke Sam asked to drop. Needs a new model and a `k`.

| Gloves | Bonus |
|---|---|
| Know-It-All Gloves `specialist` | head shots 30% more damage |
| Leech Mittens `bloodhound` | every kill heals 7, by gun, knife or spell |
| Aerobics Mitts `sport` | 12% faster on foot |
| Midas Mitts `midas` | kills pay 30% more |

Resting: `wraps` (only helps knives: could make every tenth punch a big one), `driver` (12% reload is less than one mod: needs a reload trick), `moto` (the small `sport`: should make sliding hurt), `hydra` (knife only and oven mitts: needs a fire effect on hit and a new look).

## 14. Sample builds (about 45000 points, round 20 to 25)
1. **The Leaking Socket** (Lightning + Royal Plunger or Ice friend). Chain Lightning, Applause, Extension Lead, Static Socks, Brain Fizz, Water Cooler. Feel: conductor. You look for puddles, wait half a second for the crowd to stand in one, and everything twitches. Weak alone and against Big Lads.
2. **Pensioner With a Pistol** (Tetanus, bananas, Every Fifth Bangs, Shish Kebab, Crowd Pleaser, Mercy Rule; Ugly Duckling, Class Act). Feel: loyalty pays. Aim matters every second, no panic button. Buy Blip upgrades for the way out.
3. **The Pogo Stick** (The In-Laws or Sleeve Surprise, Spring Soup, Leg Work, Crowd Surfer, Moon Boots, Air Tax, Anvil with Rubber Bones). Feel: the floor is for other people. Strong in high rooms, sad in corridors, gobbers are the enemy.
4. **Human Speed Bump** (Shield, Big Lunch, Up You Get, Bubble Shield, Quiet Carriage, Shield Charge, Return to Sender, Leaf Blower). Feel: bouncer for three glass cannons. Kills little, everybody else kills more; a fire friend turns the bubble into the best grill on the map.

## 15. Predictions to falsify in bot runs
1. Rounds 10 to 20, one school with two upgrades, no Brain Fizz: ability kills are 15 to 40% of that player's kills. Over 50%: lower Fireball `k` or mana regen. Under 10%: raise.
2. Bots that only cast die at least 4 rounds before bots that only shoot, and mixed bots outlive both.
3. No glow-up is picked over 2.5 times its weight share by a greedy bot, and none raises the final round by more than 4.
4. Two different schools: at least 1 reaction a minute from round 8 without coordination.
5. Median points held unspent at round 20 is under 6000 for bots that buy what they can reach. More: too few wishes near the action.
6. Pistol build and epic build of equal cost are within 25% in kills a minute at round 25.
7. A bubble covers its owner at most 35% of a round with every upgrade.
8. Linked hits stay under 40 a tick with 4 players and 150 zombies; mana from hooks under 6 a second on average.
9. Hook-made damage is under 35% of all damage in every build. More: the guns are only a trigger.
Watch people, not bots, for: do they read the cards, do they save for the capstone, do they thank each other for puddles.

## 16. Still missing in code
Read from the files on 2026-12-30, `sim/` moves while this is written, so look again. Everything not named here exists.
- `sim/actions.gd`: `buff summon cast bleed grant` · `strike` with `k tags knock` · `points` with `mul frac max who r` · `heal` with `who r` · `drop` with `coins candy powerup` · `chain` with `of: overkill` · `surface` made by a hook must be linked · `around: from` · `_boon` must also send `pay guns what`. `num()`: `from` is a plain subtraction, today it adds 1; `_per` of `dist speed drop spent`.
- `sim/hooks.gd`: conditions `ball bodies zombie_within near_downed on_friend_surface buffed`; `still` for 1 s; `me_on:fire` only for my own; statuses and `full` read from before the hit; events `shot_done expire cast wall_hit absorb blip slide stomp cheated friend_kill`; `z` in `hurt`; the limits of section 8; `round_growth` as in section 2.
- `sim/cards.gd`: card hits need `h.weapon` and the tags `gun special`, or no mod and no `special` glow-up works with the deck.
- `core/guns.gd`: tag `underdog`, `tag_*` stats, source `mod:el_<el>`, signature rule from section 9. `core/effects.gd`: `@class`. `core/stats.gd`: `set_buff`, `clear_buff`.
- `sim/status.gd`: `status_power`, limit x2.5. `sim/damage.gd`: limits x8 and x6, `knife_floor`, `damage_to_mana`, `cheat_down`.
