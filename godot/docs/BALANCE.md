# Balance, measured by bots

Bots play the real headless sim: same messages as a client, same rules, own ammo and mana. Code: `tests/balance/`. Run: `tools/balance.sh`. Raw results: `.shots/balance/*.jsonl` (not needed by anything).

## Ice Cold Take, 0.1.2

Hold a line through a doorway. The ray stops at the first wall, reaches 24 m and adds 34 cm to each side of the aim line. The first three bodies take 100%, 75% and 55% of the cold and damage. The first takes 40 damage per second before bonuses. Two players add their cold together.

A normal zombie freezes in 2.5 s, a Big Lad in 4 s. The slow grows to 82%. Bosses only slow, by up to 40%. Look away for 0.35 s and partial frost starts dropping by 45 percentage points per second. Solid ice lasts 4 s. Any direct hit breaks it. A held beam leaves it intact. Pause for 0.35 s and pull again to break it yourself.

* The box still offers it at Epic with weight 2. One tank lasts 6.5 s at 10 fuel per second. There are six spare tanks, as with the shells. Reload takes 1.8 s. Max Ammo refills the tank and reserve.
* Each tier above Epic adds 12% of base cooling and the usual damage and reserve bonuses. Absolute Zero multiplies cooling by 1.3 and uses the usual wash bonuses of 2.5× damage, 98 fuel and 585 in reserve at Epic. Smash Hit still bursts when the gun breaks a frozen target, dealing 35% of round health within 3.5 m and chilling survivors for 3 s.
* Fire rate boosts cooling and damage per second without burning extra fuel. Loud Noises adds 12% to reach and width. Fat Payload adds 20% to both and 35% reserve. One mod slot uses the same pool as Violet Behaviour. Hits, kills and reloads trigger normal hooks. Double Bagged adds 60% to the tank and 20% to reload time. Ammo mods return fuel.

### Solo lab

Run `tools/balance.sh lab guns only=freezer round=10` and repeat at 15 and 25. Average bot, four seeds, 90 measured seconds per seed, 22 enemies, endless reserve. Both builds include Hot Wash, Crowd Pleaser and four perks including Second Helpings. “Native” here means Epic with a wash. The bot pauses after the snap to break the ice. Kills include reactions, burns and melee. Frozen counts distinct zombies that reached solid ice, once each. All figures are rates per minute.

| Round | Shells, kills / frozen at either tier | Ray, Epic kills / frozen | Ray, Unreal kills / frozen |
|---|---:|---:|---:|
| 10 | 180.8 / 180.0 | 62.3 / 9.8 | 69.8 / 11.7 |
| 15 | 164.7 / 162.2 | 49.2 / 10.8 | 56.3 / 13.5 |
| 25 | 155.8 / 157.2 | 35.0 / 14.7 | 41.8 / 14.5 |

The shell used to freeze almost every kill. Partial slows, time bought for a teammate and the cost of keeping aim under pressure need a human playtest.

## Map redesign, 0.1.1

Normal, average skill, team plans, no house rules. Mean round reached, with the median in parentheses. The samples share the same seed and loadout schedule. Each solo column has 12 games per map. Four-player columns have three, so a single run moves the mean substantially.

| Map | Solo before | Solo after | Four before | Four after |
|---|---:|---:|---:|---:|
| Gallows Court | 11.50 (10.5) | 15.58 (17.5) | 24.67 (22) | 25.67 (27) |
| Pier Pressure | 13.00 (13) | 13.83 (15) | 24.00 (24) | 20.33 (19) |
| Soggy Bottom Resort | 13.17 (11.5) | 13.17 (11.5) | 26.33 (26) | 27.67 (28) |

The solo means span 2.42 rounds. Only Gallows reaches the goal of 15–20 on mean round. Pier has a long tail in both directions, including four runs that ended in rounds 6–7. Four-player Pier also warrants human testing at the power station stairs and at the turn off the pier.

For the paired pass, freeze the game build including the first free spell, substitute only the old map data for the control, then run `tools/balance.sh maps players=1,4 seeds=3` and `tools/balance.sh maps players=1 seeds=9 first=4` on both. The second batch restarts the plan rotation. The table uses the first paired results for Gallows and Pier, then the same plans on the final Resort geometry after correcting the bot's choice of fighting spot. These are measurements of that snapshot. Later spell bot changes and a fix for a blocked drop at the slide mouth are outside the paired run.

The first closed-lobby Resort pass averaged 8.42 solo. Its squads reached 19, 18 and 28, with the second game stalled. After the route and gate changes the squads finished at 28, 28 and 27. See [last downs, loops and approach times](MAP_RUNS.md) for the diagnosis and the limits of the comparison.

## How to run

| Command | What | Time |
|---|---|---|
| `tools/balance.sh` | 8 average pairs, Normal, classic | 1 min |
| `tools/balance.sh teams seeds=4` | 3 difficulties x 1, 2, 4 players x 3 skills | 16 min |
| `tools/balance.sh plans` | 11 builds x 2 skills | 20 min |
| `tools/balance.sh maps seeds=5` | classic, big, resort | 12 min |
| `tools/balance.sh lab guns` (`schools perks mods glow`) | finished builds against a crowd that never ends, `round=25` | 1 to 5 min |

`tools/balance.sh lab spells round=15`: each of the twelve spells next to the gun of that round, results in `docs/MAGIC.md`, "Numbers".

More words: `map= difficulty= players= skill= plan= seeds= rounds= from= purse= first= out=name`. `patch=file.json` tries numbers without touching `data/`: `{"difficulty": {"normal": {"cruelty": 1.2}}, "weapons": {"ak": {"dmg": 90}}}`. Same seed, same data, same game (`tests/test_balance_bots.gd`).

**Skill**: `new`, `average`, `good` differ in aim error, headshots, reaction, how well they run in circles, what they notice behind them, how fast they shop (`SKILLS` in `bal_bot.gd`). **Plan**: pistol, wall, box, toys (melee, lid), mixed, or one of the 6 schools. `team` = different people together, another mix per seed.

**Read with care.** Most cells are 4 to 8 games and single games of one cell are 7 to 34 rounds apart. A difference under about 4 rounds means nothing. "40+" = still alive when the run was cut off.

## Rounds reached, before and after

Median round, classic, 4 games per cell, same bots and seeds. Solo on Normal, after: 16 games.

| Difficulty | Players | new | average | good |
|---|---|---|---|---|
| Casual | 1 | 25 → 21 | 40+ → 33 | 39 → 36 |
| Casual | 2 | 40+ → 40+ | 40+ → 39 | 40+ → 40+ |
| Casual | 4 | 40+ → 40+ | 40+ → 40+ | 40+ → 40+ |
| Normal | 1 | 8 → 8 | 8 → 14 | 27 → 23 |
| Normal | 2 | 17 → 21 | 22 → 25 | 30 → 28 |
| Normal | 4 | 40+ → 35 | 40+ → 39 | 40+ → 37 |
| Overtime | 1 | 4 → 4 | 11 → 14 | 7 → 12 |
| Overtime | 2 | 7 → 7 | 15 → 14 | 19 → 17 |
| Overtime | 4 | 21 → 18 | 37 → 28 | 40+ → 28 |

- Games cut off alive: 49 of 108 before, 30 of 108 after. What is left is nearly all Casual. Casual with 4 players and the limit at 65: all 4 games ended, rounds 56 to 62, a bit over an hour.
- Average pairs on Normal over 16 games: 21.5, good ones 27 (best 38). **Aim was 15-20 and 30+**: average is slightly easy, good slightly hard.
- Maps, Normal, 5 games each: 2 players classic 22, resort 24, big 17. 4 players 33, 32, 31.

## Builds (2 players, Normal, 8 games per skill, mean round)

| Build | average | good | | School | average | good | both |
|---|---|---|---|---|---|---|---|
| toys | 24.0 | 27.5 | | lightning | 27.0 | 29.4 | 28.2 |
| mixed | 18.6 | 25.2 | | ice | 25.1 | 30.4 | 27.8 |
| box | 20.6 | 22.6 | | toon | 20.8 | 27.4 | 24.1 |
| wall | 17.0 | 24.0 | | shield | 18.4 | 25.2 | 21.8 |
| pistol | 15.2 | 20.6 | | holy | 19.0 | 24.1 | 21.6 |
| | | | | fire | 18.8 | 23.6 | 21.2 |

Schools are within +17 % and -12 % of their mean (before: +23 % and -19 %). Holy, lightning and fire were run again with the final spell numbers; the others are from the run just before.

## Pace (Normal, average and good pairs)

| Round | 1 | 2 | 3 | 4 | 8 | 12 | 16 | 24 | 28 |
|---|---|---|---|---|---|---|---|---|---|
| seconds | 36 | 41 | 46 | 51 | 84 | 66 | 64 | 62 | 46 |
| earned each | 610 | 680 | 800 | 980 | 2080 | 3390 | 4100 | 5370 | 7470 |

First time (average pair, round and minute): wall gun 1 (0.4), door 2 (1.0), power 3 (1.7), perk 6 (4.8), altar 7 (7), mod 12 (12), machine 12 (12), tier 14 (15). Rounds are never long because of health alone: 8 of 4461 rounds took over 4 minutes, and the ones looked at had a bot running from a crowd with an empty or useless box gun.

## Guns against an endless crowd (kills per minute, average aim, 4 perks)

| | round 25 | round 30 |
|---|---|---|
| pistol, common, plain | 10 | 4 |
| pistol, washed, unreal / bananas | 73 / 96 | 49 / 56 |
| AK, washed, unreal / bananas | 102 / 122 | 65 / 82 |

A loved common pistol takes 1.3 to 1.5x the time of a loved AK, and about the same as a washed epic burst rifle, LMG or hand cannon (93 to 98). That aim is met.

## Knives as a choice (`tests/balance/melee_bench.tscn`)

One player with 250 health stands in an open field, does not run, and fights a crowd that never gets smaller. Each cell: seconds for one fresh walker (0 = the first blow) / biggest crowd lived through for 30 s / kills a minute at that crowd. Median of 3 seeds, so one crowd step up or down is noise.

| | R5 | R10 | R15 | R20 | R25 |
|---|---|---|---|---|---|
| ordinary gun of that round | .76 / 2 / 49 | 1.37 / 0 / 26 | 1.78 / 0 / 17 | 1.65 / 0 / 23 | 2.03 / 0 / 18 |
| good gun of that round | .53 / 2 / 60 | .65 / 0 / 49 | .57 / 0 / 80 | .82 / 0 / 54 | 1.46 / 0 / 30 |
| Sharpish Knife (start, unchanged) | 1.95 / 2 / 27 | 3.25 / 0 / 16 | 7.8 / 0 / 4 | 17.6 / 0 / 0 | 34.5 / 0 / 0 |
| `falchion` before | .65 / 4 / 66 | 1.30 / 2 / 47 | 2.6 / 0 / 26 | 5.9 / 0 / 2 | 11.7 / 0 / 0 |
| `falchion` now, Wide Berth | .60 / 9 / 103 | .60 / 4 / 72 | .60 / 4 / 73 | .60 / 2 / 55 | .60 / 4 / 86 |
| `m9` before | 0 / 9 / 132 | .60 / 2 / 50 | 1.8 / 0 / 26 | 4.8 / 0 / 7 | 9.6 / 0 / 0 |
| `m9` now, Right of Way | 0 / 9 / 141 | 0 / 4 / 115 | 0 / 2 / 95 | 0 / 2 / 95 | .65 / 2 / 49 |
| `butterfly` before | 0 / 13 / 218 | .40 / 4 / 92 | 1.2 / 4 / 61 | 2.8 / 2 / 23 | 5.2 / 2 / 13 |
| `butterfly` now, Social Butterfly | .80 / 13 / 136 | .80 / 6 / 103 | .80 / 6 / 104 | .80 / 4 / 81 | 1.15 / 2 / 49 |
| `karambit` before | 0 / 9 / 155 | .50 / 2 / 59 | 1.0 / 2 / 41 | 2.5 / 0 / 27 | 5.0 / 0 / 8 |
| `karambit` now, Small Claws Court | .50 / 9 / 97 | .50 / 4 / 79 | .50 / 4 / 78 | .50 / 4 / 83 | 1.00 / 2 / 43 |

Guns look worse here than they are, because nobody runs. The same AK in `tools/balance.sh lab guns` (bot that keeps moving, average aim, 4 perks, kills a minute), rounds 10 / 15 / 20 / 25: native 127 / 85 / 39 / not run, washed and unreal 263 / 189 / 138 / 102. So a found knife sits between a plain gun and an upgraded one, and well under the upgraded one, without ammo but with your nose in it. **Not measured: a person with a knife who runs, and knife plus perks and glow-ups.** Butterfly and karambit lost their early one-blow kills on purpose: round 5 with one lucky case was over before it began.

## Every number changed

| File | Was | Is | Why |
|---|---|---|---|
| `difficulty` zombie_dmg | cap 2.2 | from round 21 +0.12 per round, cap 8 | hits stopped getting harder, perks and healing did not |
| `difficulty` runner_speed | cap 1.45 | from round 25 +0.022 per round, cap 1.75 | everybody could outrun everything for ever |
| `difficulty` zombie_hp | 10 % a round from 31 | stays at 14 % | the last softening was what kept Casual going |
| `difficulty` effect_power | new curve | 1 to round 20, then x0.92 per round, floor 0.12 | spells, burning, cards and glow-up effects hit for a *share* of a walker's health, so they never got weaker. 4 players lived off them for ever |
| `ai` attack.gap.hound | none | 0.55 s | playtest: six dog bites in 1.6 s took 250 health. A victim now gets one bite per 0.55 s |
| `ai` stuck.idle_after | none | 12 s | see bugs |
| `ai` llama.wedged_after | none | 9 s | see bugs |
| `perks` Second Helpings | every 8th kill 100 % of the magazine | 40 % | with 72 rounds it was 9 free bullets a kill, about what a walker costs at round 30 and more than that before |
| `weapons` Bin Lid of Justice | dmg 1300 | 450 | best gun in the game (259 kills a minute) without ammo. Now 176, still near the top |
| `lid` washed hits | 31 per throw | 8 | same |
| `weapons` Leaf Blower | dmg 68, spread .035 | 100, .028 | an epic below the pistol: 51 / 60, now 50 / 75 (native / unreal). **Only the unreal one got better, it is still weak** |
| `weapons` Sleeve Surprise | dmg 420 | 800 | 15 to 22 kills a minute, now 24 to 25. On the ground it stays weak: one target per stab |
| `spells` Chain Lightning | k 0.36 | 0.30 | lightning was the best school |
| `spells` Thunderclap | cd 10 | 12 | same |
| `spells` Holy Beam | k 0.6, mana 30 | 0.65, 26 | holy was the worst |
| `spells` Healing Halo | dot 0.1 | 0.13 | same |

Rounds 1 to 12 of the Normal curves are untouched: they equal the browser game and a test holds them there.
DESIGN.md says base weapon damage stays as in the browser game. The Bin Lid, Leaf Blower and Sleeve Surprise now break that rule on purpose.

Tried and left alone: a softer llama after round 12 (32 games each way, no difference); a slower deck (it is limited by its 50 cards, not by its speed).

## Bugs the bots found (fixed, each with a test unless noted)

- Walkers circled a crate in the Docks for minutes while a player stood still upstairs. No progress for 12 s now brings them back out of a nearer hole.
- The llama wedged itself behind courtyard furniture and spat over the wall, seen by nobody, for ever: each attack reset its stuck clock.
- `surface_work.gd`: script error when a patch turned into another kind (water to ice) while it was working on a zombie. No test of its own.

## What gives too much or nothing (lab, round 25)

- Perks: Second Helpings x1.47 kills, Blip mana x1.39, Jitter Juice x1.11 (before the magazine change). The rest keep you alive, which the lab does not show.
- Mods: needle, ricochet and fifth_bang are best (up to x1.7). For kills these do nothing: nosy, overtime, mercy_rule, hot_sauce, pinata, bouncer, snack_reload. Some of them are not about kills.
- Glow-ups: low_ceiling x1.52, glass_ego x1.46 (and 1.45x the damage taken), divine_delivery x1.40, couch_potato x1.38, everything_gun x1.37. Nothing breaks the game.
- `mana_shield` eats the Blip mana, and the player then takes 2.8x the damage. Reads as a gift, plays as a trap. Not changed.
- No gain seen: hydra_breath, on_the_house, pilot_light. Movement and economy ones cannot be judged, the bots do not play around them.

## Still open

1. **Solo on Normal is a coin flip at the first llama** (round 7), mostly for people without Big Lunch by then. The early curves are fixed to the browser game, so this needs a decision: a softer solo llama, or leave it.
2. **Llama rounds are 1 in 5 but 4 in 10 defeats** (65 of 165). Bots dodge it worse than people probably do.
3. **Four players last to about 37 on Normal**, DESIGN wants 25-30. Bots revive each other almost perfectly. Look at a real four before making it harder; `cruelty` is the knob.
4. **Box guns cannot be refilled**, wall guns can. A solo player whose box gun runs dry ends up with the pistol and runs.
5. **Late money has no use**: people in teams of 4 hold about 11k to 16k each after round 30.
6. The sim allows three targets per ground stab with the Sleeve Surprise, the client sends one. Sending three would fix the gun better than damage.

## What bots cannot tell

Whether it is fun, whether a hit can be read before it lands, how human aim holds up under stress, whether a build *feels* absurd. They never slide, never use air kills or walls for movement, do not talk, and never panic-buy. Trust the comparisons more than the absolute round numbers.

## After this report

Points 4 to 6 and `mana_shield` are done: the bench sells ammo (prices `progress.json` bench.ammo, bots use it, box plan with average skill 20.6 → 27, 8 games), the ground stab sends three targets, one Blip of mana is never eaten. The tables above were made before that.
