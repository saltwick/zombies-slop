# Magic: special grenades (Sam, 2026-12-30)

This page wins over everything older about schools, spells and altars (DESIGN.md, CONTENT.md). Sam's words are in REQUESTS.md, "Magic, workshop". Numbers are first values, the real ones live in `data/`.

## Idea
Guns are the game. A spell is a special grenade: one press, one clear job. Three jobs: **damage** (kill them), **control** (decide where they are), **team** (keep us alive, make us better). No wizard game: few spells, no trees, no menus.

- **Two slots, any school.** The limit of two schools is gone. A third slot is a rare unhinged glow-up. Blip is separate and always there.
- **Every slot has its own key:** `cast` = E, `cast2` = Z (also Mouse 4). `cast3` only with the glow-up = 5. Hold-spells work while the key is held.
- **All six schools on every map**, each altar sells the two spells of its school.
- After round 1, every player chooses one free spell from a private draw of one damage, one control and one team card. Friends can take the same spell. The first empty slot wins. With all slots full, slot 1 changes and the old spell stays paid for.
- The choice uses the glow-up keys, 25 s break and random timeout. A late player sees this draw before missed glow-ups. The timer waits for map loading. The host sends only the player's own choices and shares the spell they chose.
- The 100 mana pool is shared. Each spell has its own wait. Held spells start theirs when the hold ends. Quick Study multiplies spell waits by 0.8 and mana costs by 0.85 per pick, with no minimum for either.
- A fresh run starts with no grenades. Beyond the first room, F at the grenade peg buys a full pouch of four for 250 points. Full Pockets refills purchased pouches so a drop cannot skip the first purchase. Loud Noises still gives a grenade each round.
- Glow-ups make spells grow, not the altar.

## The twelve
| School | Spell (id) | Job | What it does |
|---|---|---|---|
| Fire | Fireball (`fireball`) | damage | flies, explodes, burns. For groups |
| Fire | Fire Wall (`firewall`) | control | held flame stream, sticks to floor, walls, door frames |
| Ice | Ice Patch (`frost_shot`, keep id) | control | **directional**: a breath of frost from the hand freezes a long strip in front of me, about 3.5 m wide and 11 m long, along the way I look, ragged frozen edge (no circle, no clean rectangle), follows stairs and slopes. Slows zombies, friends run faster on it |
| Ice | **Ice Wall** (`ice_wall`) | control | raises a solid wall of ice out of the ground, see below |
| Lightning | Chain Lightning (`chain_lightning`) | damage | tap for one chain, hold to steer a stream |
| Lightning | Thunder (`thunder`) | control | a clap blows everybody within 9 m in a cone of 80 degrees far back, and spreads fire and water lying in it. A flash and a wall of pushed air, no lightning to see |
| Holy | Holy Beam (`smite`) | damage | aim at the ground, a circle appears there, then a wide pillar of light comes down in it. An area (r about 3 m), extra on big ones |
| Holy | Healing Halo (`halo`) | team | ring on the ground that heals friends and burns the dead |
| Toon | **Toon Trouble** (`toon_trouble`) | damage | the gamble, see below |
| Toon | Pocket Hole (`pocket_hole`) | control | a hole of 2 m, up to 24 small ones really fall in and rain down elsewhere. Full = it closes. Big Lads get a leg stuck for a moment. No randomness |
| Shield | **Ward** (`ward`) | control | held wall in front of me, see below |
| Shield | Bubble Shield (`bubble`) | team | put down where I stand or aim, a safe area for a revive |

Out as spells: Fire Blast, Giant Snowball, Ice Lance, Thunderclap, Lightning Sprint, Guardian Angel, Boxing Glove, Shield Charge, Return to Sender, Anvil on its own. What they did comes back in glow-ups where listed. Their code and data stay in the repository, marked `off` like the knives.

### Blip
Q aims on press and jumps on release. The base wait lives in `data/blip.json` (25 mana, 5 s). The host checks it with one tick of tolerance and carries any early time into the next wait. The client predicts the move and shows the same countdown and refusal as the spell slots. Holding through the countdown still lets you aim.

- Hiccups halves the wait. The airborne kill signature clears it. A mana refund such as House Call leaves the wait in place. Spell-only reductions skip Blip. Ready again clears both books.
- One for the Road and the Frequent Flyer reward each give a free spare. Spend spares first, regain one every 12 s. The return glow-up lets a quick second tap go back once within 3 s, even while cooling. Hold Q to aim a new jump. The HUD shows Q available while a spare or return is usable.

### Chain Lightning
Tap for the original hit (35 mana, 0.30 walker health, six jumps losing 5% each). Keep holding to steer. Every 0.2 s the host finds a visible target under the crosshair, charges 4.4 mana and applies exactly the tap damage per mana. The last hit spends only what is left. Empty air costs nothing so you can sweep through a gap. The hand reaches forward, mana stops regenerating and the opener stays reserved until the first hit. Release without hitting anything returns the reservation with no cooldown or cast effects.

With no zombie under the crosshair but water (`waters` of the map or a puddle, no ice on it), it goes into the water: live water, `water_r` 3.5 m, 5 s, same price. Held, it drains the same mana and can be swept along. A ring shows where it would go in.

Walk and look freely. As with Ward, the gun stays down. Wait 6 s after release or 8 s after emptying the bar. Blip, swapping weapons or spells, losing the slot, melee, reload, grenade, rubber fists, teleport, going down, death, wheel, menus, chat, pause, focus loss and disconnect all end the hold. The host also stops after 0.7 s without a hold message.

One press counts as one cast. Cast effects and the hit point award happen once. An echo repeats the opener and a free cast pays no ongoing cost. All hits still use normal damage hooks, and kills across the stream and its single ball share one counter. Brain Fizz refunds half the amount paid so far on the third kill. Extra jumps apply to every hit. The bullet glow-up still works while carrying the spell.

With a target, 100 mana lasts 3 s. The 35 mana opener leaves 65 for the stream at 22 per second. Including the opener, one target takes 0.86 walker health and seven take 5.17 combined. Each boss takes at most 0.6% per 35 mana, or 1.71% over the bar. At seven targets that burst reaches 1.72 walker health per second before effect scaling. The lab's round 15 gun alone kills 1.74 per second. Refilling 100 mana at seven per second takes a further 14.3 s. Balance bots tap to keep Blip in reserve.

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
- Mana: 4 a second, plus .8 a second per weight. At 0 it bursts, 1.5 s stagger-free but no shield, then the 8 s cooldown. Letting go early starts a 5 s cooldown.
- I must feel it: feet dig in, wall bends and glows where they press, sound strains with the load, a load ring at the crosshair.

## Glow-ups for spells
Offers follow rounds 3, 6, 10, 14, 18, then every four. One shared roll per offer starts at 80/18/2 for the first two, then shifts 6 points to Spicy and 4 to Unhinged per offer. The first draw reserves an upgrade for a carried spell. Hounds still arrive every fifth round. The round 10 choice opens after the dogs die. Cards for a spell I carry are much more likely (weight x4), cards for a spell I do not carry are not offered. Still luck, not a guarantee. Every fifth round stays for now, Sam will test it.

| Spell | mild | spicy | unhinged |
|---|---|---|---|
| Fireball | hotter, longer burn | **Hold to charge:** up to twice as wide and hard | **Hold to charge to a mini nuke** (the old Fire Blast at full charge) |
| Fire Wall | longer line, burns longer | burning zombies explode when they die | the wall jumps to walls and zombies near it |
| Ice Patch | wider and longer | **Ice Slide** (weight x2, so it turns up often): keep holding and after .5 s the patch turns into the continuous ribbon I ride on (`slip_n_slay`); friends can ride it too. Or: **freezes solid** instead of slowing, frozen ones take +50% damage | frozen ones shatter when they die and take their neighbours along. Or: the ribbon stays and freezes who steps on it |
| Ice Wall | longer, thicker | hitting it chills them, and it bursts into shards that hurt when it breaks or ends | press again: it topples away from me and crushes what is behind it |
| Chain Lightning | more jumps | **while I carry it, my bullets chain** to 2 more | **ball lightning** stays, hops around things in the room and zaps for 8 s |
| Thunder | throws further and reaches further (2x); wider cone (140 degrees) | whom it hits is stunned for 2 s after landing | 360 degrees |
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

Base costs and damage, 2026-12-30. Damage uses one normal walker's health before upgrades, distance falloff and boss caps. A wait is in seconds. Independent cooldown reductions multiply.

| Ability | Mana | Wait | What one use does |
|---|---:|---:|---|
| Blip | 25 | 5 | Teleport up to 14 m |
| Fireball | 45 | 8 | 45% plus 6% burn per second for 4 s |
| Fire Wall | 20 + 3/m | 10 | 12% per second in fire |
| Ice Patch | 35 | 8 | 12% and chill |
| Ice Wall | 50 | 16 | Blocks the path |
| Chain Lightning | 35 + 22/s | 6 or 8 | 30%, then six jumps losing 5% each. Same damage per mana while held |
| Thunder | 40 | 10 | 20%, and a long throw. 30% more against a wall |
| Holy Beam | 45 | 9 | 60%, double against marked targets |
| Healing Halo | 55 | 18 | Heals 12/s and burns for 13% per second |
| Toon Trouble | 45 | 8 | Anvil 140%, mallet 160% or a fizzle |
| Pocket Hole | 50 | 16 | 60% on landing |
| Ward | 15 + 10/s + load | 5 or 8 | Blocks attacks and pushes. Each unit of load adds 1.2 mana/s. A full bar holds it 8.5 s with nobody at it, 3.5 s against twelve walkers |
| Bubble Shield | 55 | 18 | Stops 16 hits or lasts 6 s, then the wait starts |

### Moving crowd

Each cell gives **spell damage share / spell kill share**, both percentages rounded to whole numbers. `tools/balance.sh lab spells round=N skill=average seeds=2 secs=60` runs one bot with the gun of that round against 22 moving targets. Each column pools both runs. A kill belongs to the final hit. The table gives base spells only, so a zero can still mean a block, heal, stun or faster shooting.

| Spell | Round 3 | Round 5 | Round 10 | Round 15 |
|---|---:|---:|---:|---:|
| Fireball | 6 / 4 | 11 / 4 | 4 / 2 | 4 / 1 |
| Fire Wall | 2 / 0 | 5 / 3 | 1 / 0 | 2 / 2 |
| Ice Patch | 4 / 1 | 8 / 3 | 1 / 1 | 5 / 1 |
| Ice Wall | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 |
| Chain Lightning | 11 / 2 | 13 / 5 | 5 / 1 | 7 / 1 |
| Holy Beam | 16 / 6 | 24 / 13 | 8 / 2 | 12 / 3 |
| Healing Halo | 11 / 5 | 22 / 14 | 5 / 2 | 12 / 4 |
| Toon Trouble | 9 / 12 | 23 / 31 | 6 / 8 | 14 / 17 |
| Pocket Hole | 11 / 9 | 23 / 9 | 9 / 4 | 10 / 3 |
| Ward | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 |
| Bubble Shield | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 |

Fireball and Chain Lightning fall short of 10–25% of early finishing blows. The gun finishes many targets. Raising Fireball from 45% to 75% in a separate trial only brought its kill share to about 5% and 7% at rounds 3 and 5, and narrowed the reward for gambling on Toon Trouble. We kept 45%. Toon Trouble itself exceeded 25% in the round 5 sample. Two seeds give a rough comparison, especially for the random spell.

Quick Study cuts the wait by 20% and the mana by 15% per pick, both without a limit (at first it cut only the wait, and then the empty mana bar made it nearly worthless: 45 mana take 6.4 s to come back). Fireball: 8 s and 45 mana, after four picks 3.3 s and 23, after eight 1.3 s and 12. Lab, round 15, three seeds: Fireball makes 5% of the damage without it, 9% with four picks, 18% with eight. Kills a minute do not rise (110, 102, 107, within the error): the lab's crowd and the bot's aiming limit them, gun only makes about as many. Whether the all-in build feels strong has to be judged by hand.

### Full games

Normal difficulty, average skill, Classic, seeds 1–12 for each party size. Both runs used exactly the same frozen map files. They predate the grenade pegs, so the second run includes removal of round grenades but no purchases. In four separate games through round 7 on the updated map, all six bots bought grenades. They bought seven pouches and threw eight grenades. A concurrent fix to steering around fire corners also landed between snapshots. Both runs used the same player and zombie damage settings.

| Players | Mean round before | Mean round after | Median before | Median after | Spell damage before → after | Spell kills in rounds 2–5 after |
|---|---:|---:|---:|---:|---:|---:|
| 1 | 17.50 | 16.25 | 16.5 | 17 | 28% → 18% | 11 of 636 |
| 2 | 20.67 | 17.75 | 20.5 | 17.5 | 28% → 17% | 17 of 876 |
| 4 | 27.08 | 23.92 | 27 | 24 | 27% → 15% | 25 of 1,392 |

All 84 players took a spell after round 1. All 71 who finished round 14 had picked four glow-ups. The early kill counts include support and control picks. The bots also save spells for groups, which are rare early on. Solo remained inside the goal of rounds 15–20. The larger teams lost about three rounds with less spell damage and fewer grenades. We left the early zombie damage curve alone.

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
| | `cast` press with `seek`, then hold with current look every 0.2 s and release | the host sends `spell{a: "stream", targets, spent}` at 5 Hz. Target IDs in jump order drive a continuous mesh from the hand. Empty list means reaching into air. Only the opener sends the usual chain flashes |
| | `spell{a: "stream_end", hit, how, spent, cd}` | stop the loop and reconcile the local bill. The ball has a separate ID so its end cannot stop the hand |
| | `spell{a: "ball", pos, secs}` | ball lightning is there, about 0.5 m wide, 1.2 m above the floor |
| | `spell{a: "hop", from, to, secs, z}` | it hops in an arc to the next thing; `z` = 0 when it is a place, not a zombie. Its zaps are `chain{look: "ball"}` |
| | `spell{a: "end", pos}` | gone |
| Thunder | `spell{a: "land", pos, r, wide, yaw}` | the flash and the wall of air, `wide` degrees round `yaw`. My own is shown at once and not again when the host answers |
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

**Late joiners** get `surf{a: "list"}` with the same rows, `ward` rows come by themselves, `ball` is sent again. A live held spell sends its aged `cast` and current `stream` path. Joiners start the loop without replaying the opener.
