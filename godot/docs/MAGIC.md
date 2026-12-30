# Magic: special grenades (Sam, 2026-12-30)

This page wins over everything older about schools, spells and altars (DESIGN.md, CONTENT.md). Sam's words are in REQUESTS.md, "Magic, workshop". Numbers are first values, the real ones live in `data/`.

## Idea
Guns are the game. A spell is a special grenade: one press, one clear job. Three jobs: **damage** (kill them), **control** (decide where they are), **team** (keep us alive, make us better). No wizard game: few spells, no trees, no menus.

- **Two slots, any school.** The limit of two schools is gone. A third slot is a rare unhinged glow-up. Blip is separate and always there.
- **Every slot has its own key:** `cast` = E, `cast2` = Z (also Mouse 4). `cast3` only with the glow-up = 5. Hold-spells work while the key is held.
- **All six schools on every map**, each altar sells the two spells of its school.
- Mana 100 is shared as today, plus a cooldown per spell.
- Glow-ups make spells grow, not the altar.

## The twelve
| School | Spell (id) | Job | What it does |
|---|---|---|---|
| Fire | Fireball (`fireball`) | damage | flies, explodes, burns. For groups |
| Fire | Fire Wall (`firewall`) | control | held flame stream, sticks to floor, walls, door frames |
| Ice | Ice Patch (`frost_shot`, keep id) | control | **directional**: a breath of frost from the hand freezes a long strip in front of me, about 3.5 m wide and 11 m long, along the way I look, ragged frozen edge (no circle, no clean rectangle), follows stairs and slopes. Slows zombies, friends run faster on it |
| Ice | **Ice Wall** (`ice_wall`) | control | raises a solid wall of ice out of the ground, see below |
| Lightning | Chain Lightning (`chain_lightning`) | damage | jumps from zombie to zombie. For spread out ones |
| Lightning | Rush (`rush`) | team | everybody within 8 m runs 30% faster and shoots and reloads 25% faster for 7 s |
| Holy | Holy Beam (`smite`) | damage | aim at the ground, a circle appears there, then a wide pillar of light comes down in it. An area (r about 3 m), extra on big ones |
| Holy | Healing Halo (`halo`) | team | ring on the ground that heals friends and burns the dead |
| Toon | **Toon Trouble** (`toon_trouble`) | damage | the gamble, see below |
| Toon | Pocket Hole (`pocket_hole`) | control | a hole of 2 m, up to 24 small ones really fall in and rain down elsewhere. Full = it closes. Big Lads get a leg stuck for a moment. No randomness |
| Shield | **Ward** (`ward`) | control | held wall in front of me, see below |
| Shield | Bubble Shield (`bubble`) | team | put down where I stand or aim, a safe area for a revive |

Out as spells: Fire Blast, Giant Snowball, Ice Lance, Thunderclap, Lightning Sprint, Guardian Angel, Boxing Glove, Shield Charge, Return to Sender, Anvil on its own. What they did comes back in glow-ups where listed. Their code and data stay in the repository, marked `off` like the knives.

### Ice Slide is a glow-up of Ice Patch (Sam, later the same day)
Strong and great fun, so high tier but not rare: spicy, with double weight, and it needs only Ice Patch. Without it, holding the key does nothing extra. With it: a tap gives the patch as before; still holding after .5 s it flows over into the ribbon without a second press, the patch is its start. Riding costs mana per second while the key is held; letting go or jumping ends it. Shooting while riding works.

### Ice Wall
Like the ice walls players know from hero shooters, our own look: rough, chunky blue-white blocks that shoot out of the ground one after the other with a crunch.
- Tap: it rises across my view where I aim (up to 16 m away). Hold: a preview outline that follows the aim, right mouse turns it by 90 degrees, let go to place it.
- About 7 m wide, 3 m high, .8 m thick, up in .5 s, in five blocks that each have their own health and break one by one. Follows the floor. Fits itself into a doorway or corridor instead of needing free room.
- Solid for everybody: zombies, spit and all bullets, mine too. That is the difference to Ward (friends shoot through it, but it has to be held) and Fire Wall (they can run through, but burn).
- Whoever stands where it rises is lifted up, friends and small zombies alike: stand on it, get to a high place, shoot from the top. Nobody gets stuck in it or pushed into ceilings or out of the map; under a low ceiling it stays lower.
- Stands 12 s. Zombies go round when there is a way, otherwise they break it. Big Lads do that quickly. So nobody can be locked out for good. One wall per player.
- Fire melts it (Fire Wall, Fireball: faster) into water and steam, the reactions that exist.

### Toon Trouble
Dangerous and very strong. Old chase cartoon logic: nobody knows what comes until it comes. Mana and cooldown are always spent. One roll per cast, by the host, the same for everybody.
- **40% Anvil:** a growing shadow where I aim, whistle, CLANG. Kills nearly every normal zombie in 3 m (k 1.4), survivors are flat.
- **35% Bonk:** a giant mallet swings over my shoulder and comes down in front of me: 5 m long, 4 m wide (k 1.6), survivors flat, ground shakes.
- **25% Fizzle:** a little flag, a sad trombone, a puff. Nothing happens. The hand shows it at once, so I know I have to run.
- Never two fizzles in a row. The draw is only visible after the cast.
- Over many casts it must be worth clearly more than Fireball per mana (about 1.5x), otherwise nobody gambles.

### Ward
Like the ward in Skyrim, but big enough for the team: hold the key and a curved see-through wall, about 5 m wide and 3 m high, stands 2.3 m in front of me (Sam, 2026-12-30: "a little bit further in front") and turns with me (with a little weight). No gun while holding. Friends stand behind it and shoot out through it; spit, thrown things and swings from the front stop at it. The sides and back are open.
- Walking forward pushes the zombies. Each touching one has a weight: dog .5, normal 1, Big Lad 6, llama 16, boss 30.
- Load 0: 85% walking speed. It falls evenly to 0 at load 12: I hold them, nobody moves. Above that they push me back, up to 1.5 m/s at load 24. Never through walls or off an edge.
- Mana: 4 a second, plus .8 a second per weight. At 0 it bursts, 1.5 s stagger-free but no shield, then the cooldown (6 s). Letting go early: 2 s cooldown.
- I must feel it: feet dig in, wall bends and glows where they press, sound strains with the load, a load ring at the crosshair.

## Glow-ups for spells
Every offer is one tier, as now. Cards for a spell I carry are much more likely (weight x4), cards for a spell I do not carry are not offered. Still luck, not a guarantee. Every fifth round stays for now, Sam will test it.

| Spell | mild | spicy | unhinged |
|---|---|---|---|
| Fireball | hotter, longer burn | **Hold to charge:** up to twice as wide and hard | **Hold to charge to a mini nuke** (the old Fire Blast at full charge) |
| Fire Wall | longer line, burns longer | burning zombies explode when they die | the wall jumps to walls and zombies near it |
| Ice Patch | wider and longer | **Ice Slide** (weight x2, so it turns up often): keep holding and after .5 s the patch turns into the continuous ribbon I ride on (`slip_n_slay`); friends can ride it too. Or: **freezes solid** instead of slowing, frozen ones take +50% damage | frozen ones shatter when they die and take their neighbours along. Or: the ribbon stays and freezes who steps on it |
| Ice Wall | longer, thicker | hitting it chills them, and it bursts into shards that hurt when it breaks or ends | press again: it topples away from me and crushes what is behind it |
| Chain Lightning | more jumps | **while I carry it, my bullets chain** to 2 more | **ball lightning** stays, hops around things in the room and zaps for 8 s |
| Rush | longer | whom we run through is shocked | kills make it last longer |
| Holy Beam | wider circle | marks survivors: +30% damage from all | more pillars walk outward from the first |
| Healing Halo | bigger, longer | friends in it do +25% damage | **saves from going down, and gets everybody in it up** |
| Toon Trouble | **bigger anvil and mallet** (stacks 3x, really bigger) | fizzles 25% -> 10%, and a fizzle gives the mana back | **piano**: replaces the anvil, huge, the keys fly out and bounce through the room, everybody near dances for 3 s |
| Pocket Hole | holds more | Big Lads fall in too | **vortex**: sucks everybody within 7 m in, also through a doorway |
| Ward | wider, cheaper | **spikes:** pushing hurts them, more with speed | letting go throws everything off with all the load it held (boxing glove) |
| Bubble Shield | bigger, more hits | **spiky shell:** gives the damage back | **hamster ball** |

At most one version of "hold to charge" per spell: the unhinged card replaces the spicy one. Glow-ups belong to the spell: swap it out and they sleep, take it again and they are back.

General ones that build bridges stay when they still make sense (Water Cooler, Chemistry Homework, On the House ...). Everything that needs "a school" now needs a spell of that school in a slot. Triple Major becomes the third slot.

## Altar, for now (Sam comes back to altars later)
- Two objects, one per spell. No list, no tree, no upgrades. Blip's upgrades stay at the tutor as they are.
- Free slot: F buys it. Both slots full: the prompt shows both keys with what is on them, `E instead of Fireball` / `Z instead of Halo`; that key puts it there. While I look at an altar spell these keys buy and do not cast.
- About 2500 a spell. What I have bought once is mine: taking it again is free.

## Wheel (hold X)
Everything I can hold in one place: gun 1, gun 2 (3), grenades, spell 1, spell 2 (3), knife. Fixed places. Push the mouse, let go. A gun is drawn. Grenade, spell or knife is taken in hand: left mouse uses it (held for hold-spells), then the gun comes back by itself. Tap X: last gun. The quick keys still work without the wheel.

## Bots, dev panel, tests
Bots use the twelve sensibly. The dev panel gives any spell on any slot and any glow-up, can fix Toon Trouble's next roll. Reactions between grounds stay and must work with the new shapes.

## Numbers
Measured 2026-12-30. Magic is a grenade, not the main weapon: a base spell does 0 to 22 % of the damage, an unhinged one up to 36 %, guns and grenades the rest.

**One cast, best case** (`tests/test_magic_balance.gd` prints this): ten walkers packed together, everything hits. Unit: health of one walker of that round; more than dead does not count. "Of a gun" = casting the moment mana and cooldown allow, for ever, against the kills of the AK people carry by then. Nobody plays like that; it is the ceiling.

| Spell | one target | crowd of 10 | per 100 mana | per second | of a gun: round 5 | 15 | 30 |
|---|---|---|---|---|---|---|---|
| Fireball | 0.58 | 5.6 | 18.6 | 1.30 | 135% | 76% | 62% |
| Fire Wall | 2.02 | 7.8 | 36.5 | 1.56 | 162% | 91% | 74% |
| Ice Patch | 0.12 | 1.2 | 5.0 | 0.35 | 36% | 20% | 17% |
| Chain Lightning | 0.30 | 1.8 | 7.0 | 0.49 | 50% | 28% | 23% |
| Holy Beam | 0.60 | 6.0 | 20.0 | 1.40 | 145% | 82% | 66% |
| Healing Halo (12 s in it) | 1.55 | 12.0 | 26.7 | 0.86 | 89% | 50% | 41% |
| Toon Trouble, average roll | 1.19 | 9.2 | 26.9 | 1.88 | 195% | 110% | 89% |
| Pocket Hole | 0.60 | 4.2 | 10.5 | 0.35 | 36% | 20% | 17% |
| Fireball, charged | 1.03 | 10.1 | 24.7 | 1.73 | 179% | 101% | 82% |
| Fireball, nuke | 1.74 | 12.0 | 18.0 | 0.55 | 56% | 32% | 26% |
| Chain Lightning, ball | 1.02 | 7.0 | 27.0 | 1.89 | 195% | 110% | 89% |
| Holy Beam, walking | 0.60 | 7.1 | 23.6 | 1.65 | 171% | 96% | 78% |
| Toon Trouble, piano when it is the anvil | 1.80 | 12.0 | 35.3 | 2.47 | 256% | 144% | 117% |

Ice Wall, Rush, Ward and Bubble Shield do no damage worth a row. Shattering ice hurts when somebody hits the frozen ones, see below. Toon Trouble gives 1.45 times a Fireball per mana.

**With people-like bots** (`tools/balance.sh lab spells round=5|15|30`): a crowd of 22 that never ends, the gun and perks of that round, one spell. Kills a minute against the same build without a spell / share of the damage done by the spell. Solo 2 seeds of 45 s, four players 1 seed of 30 s, so 0.2 up or down is noise. At round 30 even spells without damage come out at 1.2 to 1.4: the run with the gun alone was an unlucky one, read that column low.

| Spell | solo, round 5 | 15 | 30 | four, round 15 |
|---|---|---|---|---|
| gun alone, kills a minute | 58.0 | 102.7 | 55.3 | 54.0 |
| Fireball | x0.97 / 7 % | x1.02 / 3 % | x1.41 / 0 % | x0.96 / 15 % |
| Fire Wall | x1.02 / 6 % | x1.05 / 4 % | x1.41 / 2 % | x0.93 / 2 % |
| Ice Patch | x0.89 / 5 % | x1.05 / 2 % | x1.05 / 4 % | x0.70 / 5 % |
| Ice Wall | x1.05 / 0 % | x0.96 / 0 % | x1.06 / 0 % | x0.93 / 0 % |
| Chain Lightning | x0.90 / 9 % | x0.91 / 6 % | x1.27 / 7 % | x0.89 / 19 % |
| Rush | x1.02 / 0 % | x0.88 / 0 % | x1.22 / 0 % | x0.70 / 0 % |
| Holy Beam | x0.97 / 6 % | x0.94 / 4 % | x1.07 / 4 % | x1.11 / 22 % |
| Healing Halo | x1.07 / 14 % | x0.90 / 21 % | x1.49 / 10 % | x0.93 / 4 % |
| Toon Trouble | x1.22 / 15 % | x1.15 / 3 % | x1.30 / 3 % | x0.85 / 15 % |
| Pocket Hole | x1.28 / 11 % | x1.07 / 9 % | x1.23 / 3 % | x1.04 / 6 % |
| Ward | x1.03 / 0 % | x0.98 / 0 % | x1.42 / 0 % | x1.07 / 0 % |
| Bubble Shield | x0.94 / 0 % | x0.92 / 0 % | x1.30 / 5 % | x0.63 / 0 % |
| Fireball, nuke | x1.39 / 19 % | x0.92 / 5 % | x1.10 / 8 % | x0.96 / 15 % |
| Ice Patch, shattering | x1.67 / 35 % | x1.29 / 28 % | x1.65 / 22 % | x0.89 / 14 % |
| Chain Lightning, ball | x1.13 / 18 % | x1.09 / 9 % | x1.57 / 7 % | x0.85 / 36 % |
| Holy Beam, walking | x1.15 / 26 % | x1.12 / 12 % | x1.39 / 2 % | x1.37 / 27 % |
| Toon Trouble, piano | x1.32 / 27 % | x1.06 / 11 % | x1.46 / 16 % | x0.89 / 23 % |
| Pocket Hole, vortex | x1.15 / 14 % | x1.06 / 8 % | x1.29 / 10 % | x0.96 / 7 % |
| Ward, thrown | x0.98 / 13 % | x0.95 / 8 % | x1.36 / 6 % | x0.96 / 2 % |

Bots cast 3 or 4 times in 45 s and do not combine spells; a person who does gets more. The bots do not press again for the falling wall and nobody goes down in the lab, so Falling Wall and Nobody Goes Down are not in the table. Strongest alone: Shattering Ice, x1.3 to x1.7, but nothing extra with four players. It is one unhinged card; if it feels too much, `shatter` in `data/spells.json` is the number to lower.

**What it costs the computer**: four casters, 150 zombies, `tests/test_magic_speed.gd`: 0.9 ms of a 50 ms tick on average, 2.5 at 95 %; with free mana for everybody 2.1 and 5.9. A frame (RTX 3070, 1920x1080, `--scenario=magic_tour --only=load`, three bots and me casting all the time, other programs running): 7.9 ms without magic, 9.0 to 10.4 with it.

## Events for the view
Contract between the rules (sim, this page) and the pictures (`client/abilities/*`). Written before the code; what changes later is marked *(changed)*. A share of something is called `share` in events, because `k` is the name of the event itself *(changed)*. Everything that is not listed here works as in `docs/SIM.md`, "Abilities". Vectors are Vector3, metres, seconds, yaw as for players. `id` is always the one of the spell's `cast`.

**What somebody carries**: row in `g`: `spells: ["fireball", ""]` (one per slot, `""` = empty, 2 or 3 long), `bought: [ids]`, `schools: {blip: {ups}}` (only Blip is left in there). `spell` = the last one cast or taken in hand, for the picture in other people's hands. In code: `ab.carries(id)` instead of asking for a school or for `selected == id`.

**Two keys**: `cast`, `cast2`, `cast3`. `ab.selected` is the spell of the key that was pressed last. More than one spell of mine can be busy only when one of them does not hold my hands (`ab.running` stays the one that does).

**The old spells that are off** keep their code and events. Nobody can get them.

| Spell | Event | Fields and meaning |
|---|---|---|
| every one | `cast{id, pid, school, spell, free, a: "start", o, d, at?, target?, r? range? speed? secs? delay? ttl? len? charge? width? hits?}` | as before, numbers with the caster's glow-ups. New fields only where named below |
| Fireball | `cast` with `charge` > 0 | **it is held and has not left the hand yet.** Without `charge` it flies at once, as before |
| | row `casting: {spell: "fireball", id, k}` | k 0..1 how much is in it, ten times a second is not promised: count yourself from `cast` with `charge` seconds, it stops at 1 |
| | `spell{a: "throw", o, d, share, r, nuke}` | now it flies. `r` = how wide it will burst, `nuke` true = the unhinged one with `share` >= .95 |
| | `spell{a: "land", pos, r, z, share, nuke}` | |
| Fire Wall | as built by the fire agent | `spell{a: "leap", from, to, n?, z?}`: the fire jumps from the wall to a zombie `z` or to a surface with normal `n` (a `surf` patch follows) |
| Ice Patch | `spell{a: "land", pos, pts: [Vector3, ...], width, secs, solid}` | the breath runs from `pts[0]` in front of my feet to the last point in `secs`. `pts` lie on the floor, one per bend or step. `solid` true = it freezes them |
| | `surf{a: "add", kind: "ice", len, yaw, r, strip: {id, i, n, wide}}` | the ground itself: `n` lines, the i-th one from my feet outwards, together one strip. `r` = half of `wide`. `slope` = metres up per metre along `yaw` (0 = flat). Draw no round caps between neighbours of one strip |
| Ice Slide (glow-up of Ice Patch) | `ice{a: start, end, now}` as before (`id` = the one of the Ice Patch `cast` before it), plus `ice{a: "guest", pid, by}` and `{a: "off", pid}` | no `cast` of its own: after .5 s of holding, `ice start` comes. A friend is carried along on the ribbon of `by`, same pose as the rider. `stay` in `start` = seconds the ribbon stays longer than usual |
| **Ice Wall** | `cast` with `len`, `height`, `width` (= thickness), `ttl` | `at` = the middle on the floor, `yaw` = where its flat side looks (the row runs across it). Hold = my own preview, nobody else sees it |
| | `wall{a: "add", id, pid, yaw, rise, ttl, thick, spikes, blocks: [{i, pos, w, h, y, hp}]}` | five blocks (fewer in a doorway) along the row, `pos` = middle of the foot on the floor, `w` along the row, `h` how tall it gets (lower under a ceiling), `y` = extra depth into the ground on a slope. Block i starts rising after `i` x .05 s and is up after `rise` (.5 s for the last one). `spikes` true = the version that chills |
| | `wall{a: "hit", id, i, share}` | block i has that share of its health left (steps of about 1/8, for cracks) |
| | `wall{a: "break", id, i, how: "hit" or "melt" or "smash" or "end"}` | this block is gone. `melt` = fire, water and steam. `end` = time is up, all of them come at once |
| | `wall{a: "shards", id, i, pos, r}` | with the spicy version, on top of `break` |
| | `wall{a: "fall", id, dir, secs, len}` | unhinged: the whole wall tips over towards `dir` in `secs`, `len` = how far it reaches; then `break` with how `fall` |
| | `wall{a: "list", list}` | late joiners: `add` rows with `age` |
| Chain Lightning | `chain{pts, look: "", by}` as before; bullets that chain: `look: "spark"` (thin, small, many) | |
| | `spell{a: "ball", pos, secs}` | ball lightning is there, about 0.5 m wide, 1.2 m above the floor |
| | `spell{a: "hop", from, to, secs, z}` | it hops in an arc to the next thing; `z` = 0 when it is a place, not a zombie. Its zaps are `chain{look: "ball"}` |
| | `spell{a: "end", pos}` | gone |
| Rush | `spell{a: "land", pos, r, secs, pids: [ids]}` | who got it. Row of everybody who has it: `rush: {left, mul}`. A longer `left` = kills keep it going |
| | `spell{a: "bump", z, pos}` | the spicy one: shocked somebody by running through |
| Holy Beam | `spell{a: "tell", pos, r, secs, top, step}` then `spell{a: "land", pos, r, top, step}` | the circle, then the pillar. `step` 0 = the first, 1, 2, 3 = pillars that walk outward (each has an id of its own, no `cast`) |
| Halo | `spell{a: "land", pos, r}` + `surf` kind `holy` | as before. `save` in the surf row true = unhinged version |
| | `angel{a: "save", pid, by, secs, pos, from}` / `{a: "up", ...}` | it kept somebody from going down / got somebody up. Same as the old Guardian Angel, so its pictures fit |
| **Toon Trouble** | `cast` | **my own wind-up starts at the press and must not know the result.** 0.18 s at least, then hold the pose until `roll` comes |
| | `spell{a: "roll", what: "anvil" or "piano" or "mallet" or "fizzle", secs, pos, r, len, width, yaw, height}` | comes right after `cast`. anvil, piano: shadow of `r` at `pos`, falls from `height`, lands after `secs`. mallet: comes down in `secs` on a rectangle `len` x `width` in front of `pos` (my feet) along `yaw`. fizzle: `secs` of flag and trombone, no `land`, an `end` instead |
| | `spell{a: "land", what, pos, r, len, width, yaw, n}` | n = how many it got |
| | `spell{a: "keys", keys: [[Vector3, ...], ...], speed}` | piano: every key flies along its own list of points (straight lines, bounces at the points) with `speed` m/s |
| | `spell{a: "end", what: "fizzle", back}` | `back` = mana that came back |
| Pocket Hole | as before; `surf` row `pull: 7` | unhinged: a vortex, it drags them in from that far (along the floor, also through a door). Zombies on their way have the bit `pulled` |
| **Ward** | `cast` with `width`, `height`, `front` | the wall stands `front` m in front of the player, a shallow arc `width` wide |
| | `ward{id, pid, yaw, share, load, n, v}` | ten times a second. `yaw` = where the wall looks (it turns a little slower than the player), `share` 0..1 = load / 24, `load` in weights, `n` = how many press, `v` = how fast it moves its owner forward at most, below 0 = it is pushed back, m/s |
| | `spell{a: "block", from, n}` | it stopped a blow or spit at `from` |
| | `spell{a: "burst", pos, yaw}` | out of mana, it breaks |
| | `spell{a: "throw", pos, yaw, share, n}` | unhinged: let go, everything flies, `share` as above |
| | `spell{a: "end", how: "let_go", "burst", "down", "throw"}` | always the last one |
| Bubble | `surf` kind `bubble`, `dome{...}`, `spell{a: "end", how}` as before | `spikes` true in the surf row = the spiky shell. `spell{a: "sting", z, pos}` = it gave a blow back |
| Status bits | `iced` = bit 11: frozen solid, stands still, takes +50%, does **not** break at the first hit. `dancing` = bit 12: piano, dances 3 s. `pulled` = bit 13 | `spell{a: "shards", pos, r}` when an iced one dies and takes its neighbours along (as the old Ice Lance) |

**Late joiners** get `surf{a: "list"}` with the same rows, `ward` rows come by themselves, `ball` is sent again.
