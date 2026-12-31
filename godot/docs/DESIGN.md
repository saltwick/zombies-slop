# DEAD SILLY: game design

Working title, set in one place (`data/strings/ui.json` → `title`). Up to 8 friends, round based horde survival, cartoon horror comedy. This file says what to build and why. `ARCHITECTURE.md` says how. Numbers here are starting values to tune, not findings.

## The experience
You and your mates are badly equipped idiots holding out against an endless crowd. You should laugh, get rich, become absurd, and then lose to something you saw coming. Three feelings carry it:
1. **Scramble** (rounds 1-6). Few points, weak guns, shared doors. Decision: spend now to be safer, or save to open the map.
2. **Build** (rounds 6-20). Every run hands you different glow-ups, map layout and altars. Decision: which few things do I commit to, and how do they fit what my friends took?
3. **Spectacle** (20+). Everybody's silly combination goes off at once. Decision: where do we hold, who sets up the reaction, when do we run?

The central verb is **positioning**: kite a crowd into a shape, then spend something on that shape (a magazine, a fire wall, an anvil). Every system must feed this. Things that only raise a number are the filler, not the point.

### Predictions to check in play
- Players mix guns and abilities each round. If a bot or person clears rounds 10-20 with one of them only and never needs the other, the costs are wrong.
- Two players who took different schools cause at least one reaction a minute without planning it.
- Two runs on the same map open doors in a different order, because of the layout roll.
- A starter pistol that got all the love (tier, mods, machine) is within 25% of a boxed epic at round 25.

## Rules that own behaviour (no special cases elsewhere)
- **One damage path.** Everything that hurts a zombie is a Hit: source player, amount, tags (`bullet`, `explosive`, `melee`, `ability`, `fire`, `ice`, `shock`, `holy`, `toon`, `shield`...), effects. One resolver, one order.
- **One modifier system.** Perks, gloves, glow-ups, weapon tiers, weapon mods, machine signatures, power-ups are all lists of *effects* in data. Two kinds: `stat` (add or multiply a named stat) and `hook` (when X happens, do Y with these numbers).
- **One status system** on zombies: burning, chilled, frozen, wet, shocked, marked (holy), flattened (toon), tiny. Each has stacking and duration rules in one table. Bosses take reduced versions.
- **One surface system** on the ground: patches of ice, water, fire, live water, holy ground, hole. Patches meet, reactions happen. That is what makes abilities of different players combine.
- **One curve file** for difficulty.

## Difficulty
`data/difficulty.json`. Every scaling number is a curve over an *effective round*:
`effective = 1 + (round - 1) * ramp + offset`. Master knobs per preset: `ramp` (how fast time passes), `pressure` (multiplies count, alive cap and spawn speed), `toughness` (hp), `cruelty` (damage). Then single curves for zombie hp, damage, speed, count, alive cap, spawn interval, share of runners/spitters, brutes, boss hp, price and income. A curve is a base plus segments (`linear` per round or `exp` factor) with an optional cap and a per extra player factor.
Presets: **Casual Friday**, **Normal** (exactly the browser game's numbers up to round 12, see `data/original/curves.json`), **Unpaid Overtime**. The host picks in the lobby. The dev panel draws every curve, compares presets, explains each in words and lets you edit live and save.
From round 12 on player power grows much faster than before (tiers, mods, glow-ups), so Normal climbs steeper there. Tune with bots so that a full team with sensible purchases sits near round 25-30 and a solo player near 15-20.

## Weapons
**Tiers**: common (grey), uncommon (green), rare (blue), epic (purple), unreal (orange-red), bananas (yellow, animated). Damage multiplier: 1, 1.4, 2, 3, 4.5, 7. Reserve ammo +10% per step.
Each weapon has a *native* tier it is balanced for. Pistol, SMG, shotgun, carbine common; the wall AK, twin barrel, dualies, disposable gun uncommon; big revolver, hand cannon, PDW, assault rifle, LMG, sniper rare; minigun, crossbow, blade, golden gun, seekers, shield, wonder weapons epic; ray gun class, goose, staff unreal. Base damage tables stay as in the browser game, tier multiplies *relative to native*: `mult(tier)/mult(native)` where a weapon never drops under its native tier.
**Underdog rule** (why low tiers stay viable): mod slots = 4 for common-native, 3 uncommon, 2 rare, 1 epic and unreal. Raising a cheap gun is also cheaper (price × native factor .7/.85/1/1.2/1.4). So a boxed epic is strong at once, a loved pistol is a build.
**Where upgrades come from**
1. *Tinker Bench* (2-3 per map, needs power): raise the held gun one tier for points: 1500, 3000, 6000, 12000. Bananas additionally needs one **Golden Banana**, dropped by minibosses and hidden in the map. Or buy a random mod (pick 1 of 2) for a free slot, 2000 + 1000 per filled slot.
2. *Glow-ups*: some give a mod or a tier to the held gun or a whole class.
3. *The Machine* (old Pack-a-Punch, moves with the layout; new name in strings): 5000, once per gun. Always: ×2.5 damage, +50% ammo, new name and look. If the gun is **epic or higher** it also gets its *signature*: a unique effect per gun, not a stat. Below epic it gets a random element (fire, ice, shock) instead, and the signature wakes up by itself once the gun reaches epic. So a pistol raised to epic earns the pistol's signature. Second visit for 10000 rerolls the element.
4. *Mystery box*: rolls the gun and the tier it comes in. Odds of a bonus tier rise with the round.
**Mods** (~18, one effect each, all through hooks): e.g. ricochet, every 5th shot explodes, last bullet ×6, kills reload 2, vampire, leaves ice puddle, headshots chain lightning, ammo from the air, slower but huge bullets, crowd bonus per zombie within 5 m, piñata (kill drops candy points), knockback, homing nudge.
Signatures: one per weapon, written to fit its joke. Existing pack names stay unless the audit objects.

## Perks (vending machines, 5 slots, 9 perks)
Same familiar base boost, each with a twist that asks you to *do* something. Names final in `perks.json`.
| id | Base boost | Twist |
|---|---|---|
| jug | +150 max hp | Above 75% hp you bulldoze: sprinting knocks small zombies aside |
| speed | reload 2x faster | Reloading an empty gun pops a knockback ring, bigger the bigger the magazine |
| dtap | every bullet counts twice | Every 8th kill in a row without missing for 3 s gives a second free magazine |
| revive | revive 2x faster, one solo self revive | Both of you get 5 s of invulnerable high five and a small shock ring |
| stam | +25% speed | Sliding through zombies trips them; tripped zombies take +50% |
| mana | mana regen 2x, abilities +40% | Killing 3+ with one cast refunds half its mana |
| bounce | no self or fall damage, higher jump | Landing from over 3 m slams: damage and knockback grow with the height |
| magnet | pick up drops from 6 m, drops last 2x | Every 25th kill drops a coin pile worth more the longer you leave it |
| luck | better box, bench and glow-up rerolls (1 per offer) | 4% of kills are "jackpot": pay ×5 |

## Glow-ups (the "augments")
After round 1 everyone gets a private choice of three free spells. Glow-ups come after rounds 3, 6, 10, 14, 18 and every four rounds thereafter (`progress.glow.rounds`). Each offer stretches the break to 25 s. The team rolls one rarity, starting with 80% Mild, 18% Spicy and 2% Unhinged. The odds rise from the third glow-up onward. Cards differ per player. No pick in time: random. Downed and dead players pick too. Late joiners get one pick per missed offer, one after the other.
- About 60: 20 stats, 20 passives, 8 quests, 6 weapon, and for each of the twelve spells about three that belong to it (only offered while I carry it, weight ×4).
- **Quests** show progress on Tab and a small tracker; the reward is a verb, not a number: kill 5 while in the air → double jump; hit 3 zombies with one bullet ten times → bullets pierce everything; get downed and revived three times → explode when downed; 30 kills on surfaces somebody else made → your patches last twice as long.
- Stacking stated on the card. A quest counts for the player, some count for the team.
- Tab screen lists everything on you: perks, glow-ups, quests with progress, weapon mods, ability upgrades, gloves and knife, timed power-ups. The HUD keeps only timed things.

## Abilities
**Out of date since 2026-12-30: `docs/MAGIC.md` wins (twelve spells, two slots, no schools to own, upgrades as glow-ups).** Mana 100, as before. **Blip** (our blink) is always there, on Q. One **school** at a time on E plus wheel (X). You can own two schools. First altar of a school: buys it and its first spell. **Every altar of a school, and the neutral Tutor altar, sells upgrades between and during rounds.** Upgrades are a small tree per school: 3 spells, about 6 improvements, one rare capstone that needs three others first. Which schools a map offers and where is map data; the layout roll moves them.

**Blip** restyled: no smoke and whale ink. You pop like a badly drawn cartoon: a flat paper cut-out of you stays behind for half a second, a "POP", confetti and a squeaky landing. Upgrades: longer range, shorter cooldown, landing knockback, second charge, cut-out stays as a decoy for 3 s, landing on a zombie flattens it.

| School | Spell 1 | Spell 2 | Spell 3 | Capstone |
|---|---|---|---|---|
| **Fire** | Fireball: straight, explodes, burns | Fire wall: hold to spray a line on the ground (skyrim style), 8 s, zombies will not cross willingly, those who do burn | Mini nuke: 2.2 s charge, you are slow and glowing, wipes 9 m around you | Everything burning explodes when it dies |
| **Ice** | Frost shot: slows zombies on the hit, leaves an ice patch that speeds players up | Bigger patches, more slow, then full freeze (upgrades) | Ice lance / shatter: frozen zombies shatter into shards | **Slip 'n' Slay**: ride the ice where you look, as in the browser game |
| **Lightning** | Chain lightning: 5 jumps, weaker each | Thunderclap: huge knockback around you | Lightning sprint: 5 s absurdly fast, shocks what you pass | Every third cast calls a storm that follows you |
| **Holy** | Smite: a pillar of light on the aimed spot, +100% to marked and elite zombies | Halo: a ring on the ground, heals friends 12/s, burns the dead, 8 s | Guardian angel: throw it to a friend, next death blow is ignored and they get wings (glide) for 6 s; revives a downed friend at range | Your halo revives everyone inside slowly |
| **Toon** | Anvil: a shadow grows, then an anvil. Flattens zombies: they waft about like paper, slow, +50% damage | Pocket hole: a hole on the ground, small zombies fall in and rain out of the sky 3 s later. Friends who jump in come out of the second hole | Boxing glove: giant spring glove, one line, sends everything into the wall, wall hits hurt | Anvil becomes a random heavy thing (piano, safe, fridge, cow) with its own effect |
| **Shield** | Bubble: 6 s dome, zombies slide off, friends shoot out | Shove-it: run with a plate in front, carry zombies along, slam at the end | Return to sender: absorb hits for 3 s, give back 5x around you | Bubble becomes a hamster ball: roll over things |

**Reactions** (data table `reactions.json`, names pop up in the world, the finisher gets a bonus):
fire+ice → water and steam (blind zombies wander) · shock+water → live water, stuns and hurts all in it · ice+water → big ice sheet · thunderclap+fire → the fire spreads outward · fire+holy ground → holy fire, hurts more, heals friends · toon hole+fire → fire geyser out of the exit · shock+bubble → tesla dome · fire+bubble → flaming dome · ice+hamster ball → double speed · burning+frozen zombie → shatter burst · flattened+thunderclap/glove → paper planes, they fly and hit others · wet+shock → double chains.
Allies' patches never hurt friends. Own mini nuke does not hurt the team.

## Maps
- **Soggy Bottom Resort** (new, the flagship). A condemned water park hotel, half flooded, neon at night. Why: pools give water for reactions, slide towers and balconies give Blip its height, the lazy river is a kiting loop, drained pools are arenas, and every room is a joke. Three real levels, walkable bridges *over* other rooms.
- **Gallows Court** starts at the Soggy Elbow. Buy into the open yard or out onto the docks. Cross below the gallows through the tunnel or climb to the library above it.
- **Pier Pressure** starts at the ticket counter. The western pier leads to the power station. The claw arcade leads to the circus and the glass walk above the aquarium. The wheel and carousel mark two distinct circuits.
- Every run begins in a single room. Only the two starter guns are for sale inside. The two 750 exits lead to different grenade pegs and different schools. The resort also sells an upstairs route for 1,000.

Good zombies space, as rules the validator checks: every room gets a second exit once its doors are bought; no dead end over 12 m; each area has one training loop of at least 25 m; max two spawn entries per 90 degrees of view where you would camp; high spots reachable by Blip are strong but not safe (climb links or spitters answer them within 6 s); start room pays for the first door by round 2.
**Layouts**: a map has *variants*. Each group picks one option per run from a seed: a bridge is whole or broken, a hallway is blocked by rubble, the machine sits in one of three spots, the pool is drained, flooded or frozen. Plus one or two **house rules** (power on, fog, double boxes, low gravity, all prices up but income up). Adding a variation is one entry in the map file. The validator checks starting boundaries across the variant groups and samples larger layouts for power, machines, boxes and altars.

## What stays from the browser game
Rounds, points, windows and boards, doors, wall guns, mystery box, fire sale, power, bench loot crates, knives, gloves, Deck of Bad Ideas, bin lid shield, flamethrower, Elastic Pickle, chair, goose, ducks, toilet, dummy zombie, LLAMAGEDDON, THE ROTFATHER in three stages, the quest, bunny hop, slide, rocket jump, dances, chat, reconnect, kick, leader. Same feel, same numbers unless this file changes them.

## Tone and look
Jokes are short, dry and aimed at us, never at people. Colour: deep indigo night, warm lamp gold, one loud accent per area. Chunky low poly shapes with bevels, trims, stickers, hand painted grime, readable silhouettes. **Reserved colours**: red-orange = danger to you, yellow = jump over it, cyan = ice/help, magenta-violet = magic, tier colours only for tiers.
Feedback order of importance: threat > hit confirm > reward > decoration. Zombie telegraphs at least .4 s. No more than 3 flashes a second; shake and flash sliders in settings.

## Decisions after the originality audit (2026-12-30, these win over anything above)
`docs/IP_AUDIT.md` + `data/renames.json` are adopted. All display names come from renames.json, internal ids stay. In short:
- The Machine is **The Gun Wash** (a car wash tunnel for guns: brushes, foam, ding). The box is the **Claw Machine**. Wall guns hang on **peg boards**. Perks are sold at **snack stalls**, not soda machines. Power-ups are parcels and buckets with our icons. Knives and gloves come from **one hidden weapon case per map**, Unattended Luggage, with a running reel. Sam asked for that by name on 2026-12-30, which overrules the capsule dispenser; the case, reel, names and finishes are our own.
- Arena = The Overflow (inside the plumbing), forge room = The Boiler Room, portal = The Plughole, shrine = The Big Drain, runes = lost flip-flops. LLAMAGEDDON becomes **SUGAR CRASH**, a pinata llama that looks like the browser game's (purple, pink, cyan paper, a chest of gold on its back; Sam's wish of 2026-12-30, it was a donkey-bull before) (id `llama` stays). Deck whale = Gary, Sky Manatee (id `gary`). Pickle arms = Noodle Arms, pool noodles strapped on, no rubber-man expression.
- Guns change look with their names: `raygun` The Reheater = microwave on a pistol grip; `golden` Participation Trophy = sports trophy with a trigger; `blade` Sleeve Surprise (out of the box since 0.1.2, Sam) = spring loaded back scratcher; `voidstaff` Royal Plunger; `minigun` Leaf Blower; `crossbow` Toothpick Cannon; `p90` Bug Sprayer; `smg` Burp Gun; `ak` Tea Break; `awp` The Apology; `rifle` Jobsworth Carbine; `pistol` Tetanus. Knives you can find are real knife shapes with our own finishes: bowie, falchion (dunes at sundown), bayonet (a walker's map), balisong (stained glass wing), karambit (jade mended with gold); the kitchen ones rest, see CONTENT.md. Gloves: oven mitts, dad's driving gloves, leech mittens, golden mitts.
- Capstone ice ride = **Ice Slide**. Fire nuke = **Fire Blast**. The tier item is the **Emergency Banana** (a plain banana in a break-the-glass case, id `banana`), not a golden one.
- Round counter = flip card pool scoreboard. Announcer = bored pool tannoy with a two note chime. Hound round keeps the wrong poodles, but with a klaxon, no thunder.
- Kept on purpose although the browser game had none of it: climbing low things, cooking a grenade by holding G (a tap still throws at once), only some zombies attacking at once and reacting a little late, damage per round that also counts for window swipes, spit and the pinata.
- Hounds bite after 0.3 s like in the browser game, the one exception to "telegraphs at least .4 s".
- Running does not spoil hip shots, like in the browser game. `sprint_fire` (Jogging Permit, Drive By Complaints) therefore makes them steadier: half the spread.
- "Keep it smooth" (on by default) lowers the render scale and then the quality below 40 fps and goes back up by itself. A quality picked by hand is never changed, only the render scale.
- `assets/orig` never ships in an export.

## No menus while they are coming (2026-12-30, after Sam's play test, wins over anything above)
Players of the browser game all complained about the "which gun do you replace" menu. Rule: **during a round everything is look, press F, run on.** The mouse is never freed, the player never stops, the prompt says before the press what happens and what it costs. Target: under one second from arriving to leaving, one press.
- **Choice is where you look, not a list.** A station shows its choices as things standing in the world, one crosshair width apart, each with icon, price and a few words. The same grammar everywhere.
- **Altar**: one object per spell, always in the same place, one press. Which spells and what happens with full slots: `docs/MAGIC.md`.
- **Tutor**: one object, the next upgrade for Blip.
- **Bench**: ammo, tier up, two mods on show. Same F.
- **Hands full** (guns, gifts, claw machine, crate): what is in your hand is what goes. The prompt names it. Never a question.
- **Menus are for the quiet**: between rounds, or with at most one zombie left. Then *holding* F at a bench or the tutor opens the full page, and F behind Tab the planner: Blip's upgrades and which comes first, gun order. It never opens by itself and closes the moment the next round starts. Nobody ever needs it.
- Glow-up cards stay: they come between rounds.

**Names of magic (2026-12-30, Sam: "I don't want stupid stuff like that, like, lit")**: schools and spells are called what they are: Fire (Sam's own joke name on the altar: "Burn Shit"), Ice, Lightning, Holy, Toon, Shield; Fireball, Fire Wall, Fire Blast, Frost Shot and so on. No internet slang anywhere in player text (lit, lol, vibes, slay, yeet ...). A joke may sit in the flavour line, never in the word a player has to find in a hurry.

## What belongs to a map and what belongs to the player

- **The map owns its people.** The enemy classes (walker, runner, brute, spitter, dog, idiot) are the same everywhere: same health, speed, size, silhouette and clips, so what somebody learned on one map holds on the next. The bodies are not: every map has its own set. Soggy Bottom Resort: the hotel's staff, in uniform, with pool floaties. Gallows Court and Pier Pressure: their own townspeople and pier people. No body, hat or float of one map shows up in another.
- **The player owns the gear.** Guns, knives, gloves, cards, perks go along to every map and therefore carry no resort, town or pier jokes in their shape.
- The two bosses are guests: the same everywhere.
