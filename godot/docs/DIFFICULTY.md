# Difficulty

Numbers: `data/difficulty.json`. Maths: `core/difficulty.gd` (`class_name Difficulty`). Tests: `tools/test.sh difficulty`.
The late game figures below come from a paper model. What bots measured is in BALANCE.md, and that is the newer truth.

## Damage in the first rounds (2026-12-30)

A normal zombie took a third of the health from round 1 on, as in the browser game; too hard for somebody without Big Lunch. Now 6 hits at round 1, 5 to round 5, 4 to round 9, 3 from round 10, and from round 12 on nearly the old curve. (Call of Duty for comparison: 60 of 100 on every round, so 2 hits, but healing starts after about 2.4 s and is instant; ours starts after 4 s at 40 a second.) Bots alone on Normal, 12 games: 5 ended at round 6 or 7 before, 1 after; the later rounds did not move (median 17 before, 22 after). Speed, spawn interval and shares are still the formulas of the browser game. Alone a player has 125 health instead of 100 (`solo_hp`, about one hit more: 7 to round 3, 6 to round 5, 5 to round 8, 4 to round 12), until a friend or a bot joins. Healing starts 3 s after the last blow (was 4). Tests: `test_hits_a_new_player_survives`, `test_alone_a_bit_more_health`.

## Using it

`Difficulty.make(preset, overrides)` gives an independent instance; queries never write. `Difficulty.presets()` lists the lobby choices.

| Call | Returns |
|---|---|
| `zombie_hp(r)` | round health, before the type's `hp` factor |
| `zombie_dmg(r)` | multiplier on the type's damage |
| `zombie_speed(r, type)` | multiplier on the type's speed. Pass the type: walker and runner have their own curves, others stay 1. No type means walker |
| `count(r, players)`, `alive_cap(r, players)` | wave size, most alive at once (never above 150) |
| `spawn_interval(r, players)` | seconds. Hound rounds are 0.7x of this; the caller applies it |
| `mix(r, players)` | `{walker, runner, spitter, hound}` shares of a normal wave, sum 1. Brutes and dummies are swapped in after |
| `brutes(r, players)`, `dummies(r)`, `hounds(r, players)` | how many; `hounds` is the pack size of a hound round |
| `boss_hp(r, players)` (per stage), `llama_hp(r, players)` | |
| `price(r)`, `income(r)`, `tier_luck(r)` | price factor, kill points factor, chance of a box tier above native |
| `special(r)`, `llama_round(r)` | `"hound"` or `""`; bool. Counted in real rounds, so `ramp` does not move them |

Dev panel: `curve(name, players)` (rounds 1-60, names in `Difficulty.NAMES`), `explain(name)`, `describe()` (every knob with path, label, unit, meaning, value, min, max, step), `set_knob(path, value)`, `to_dict()`, `to_json()`, `save()`. Saving writes only what differs from the parent preset.

## Schema

Top level: one entry per preset, plus `_meta` (lobby order, labels, units, ranges). A preset has `inherits`, `name`, `desc`, the masters, `curves` and `cadence`. Dictionaries merge with the parent; a `segments` list replaces it whole.

Masters: every curve is read at the **effective round** `1 + (round - 1) x ramp + offset`. `pressure` multiplies count, alive cap, pack size and spawn speed. `toughness` multiplies all health. `cruelty` multiplies damage.

A curve, applied in this order:
1. `start`: 0 before this effective round.
2. `base`, then `segments` in order. Each runs from its `from` round to the next one's, and adds `linear` (+ `linear_per_player` per extra player) or multiplies by `exp` once per round.
3. `per_player` (x), `divide_per_player` (/), `add_per_player` (+), `bonus_every_players`.
4. `cap` + `cap_per_player` x players, which can grow from `cap_from` by `cap_linear`. Then `max` + `max_per_player` x players.
5. Master knob, `limit` (hard), `min`, `round` (`nearest` or `floor`).

## Normal up to round 12

Health, count, alive cap, brutes, dummies, boss and llama equal `data/original/curves.json` for 1, 2, 4 and 8 players. Speed, damage, spawn interval, spitter and runner shares and hound packs equal the formulas in `../server/game.js`. One detail: the browser game scales damage only on melee swings at players in the open, not on window swipes or spit. That is the sim's choice to make.

## After round 12

Player damage stops being linear around here: tiers (up to 5x over an uncommon AK), the machine (2.5x), mods and glow-ups multiply each other. The browser game's 11.8% health per round was built for a pack-a-punch and two perks.

### Model

Assumptions:
- One reference gun, bought on a sensible schedule. Average damage per bullet including a 30% headshot rate: pistol 56 (round 1), wall AK 120 (5), Double Slop 240 (8), rare 360 (10), a mod and a glow-up 436 (12), machine and epic 1850 (14), unreal 3130 (18), bananas 5460 (24), late glow-ups 5900 (30), 6200 (35). No abilities, grenades, reactions or second gun, which all help the player.
- Zombie health is a runner's (0.9 x round health).
- Each player fires 10 bullets per second on target half of the time.
- Income: 500 start, then per kill 10 per extra hit plus 72 (about 30% headshot kills). No boards, drops, double points, revives or llama.
- Spending, per player: 2k by round 4, 8k by 8, 14k by 12, 22k by 14, 31k by 18, 50k by 24.

| Round | Health (browser) | Bullets per kill | Solo: wave / earned / spent | 4 players: wave / earned each | Solo arrive vs kill /s | 4 players arrive vs kill /s |
|---|---|---|---|---|---|---|
| 4 | 450 (450) | 7.2 | 15 / 6k / 2k | 35 / 4k | 0.6 vs 0.6 | 1.1 vs 2.5 |
| 8 | 850 (850) | 3.2 | 24 / 15k / 8k | 55 / 9k | 0.9 vs 1.3 | 1.5 vs 5 |
| 12 | 1328 (1328) | 2.7 | 32 / 26k / 14k | 76 / 16k | 1.2 vs 1.7 | 2.1 vs 6.7 |
| 16 | 2574 (2074) | 1.3 | 52 / 41k / 22k | 123 / 24k | 1.7 vs 2.5 | 2.9 vs 10 |
| 20 | 4990 (3240) | 1.4 | 72 / 62k / 31k | 170 / 37k | 2.4 vs 2.5 | 4.0 vs 10 |
| 25 | 9608 (5660) | 1.6 | 97 / 99k / 50k | 229 / 58k | 3.7 vs 2.5 | 6.1 vs 10 |
| 30 | 18499 (9886) | 2.8 | 122 / 149k / 50k | 288 / 88k | 5.5 vs 1.7 | 9.2 vs 6.7 |
| 35 | 29793 (17267) | 4.3 | 147 / 222k / 50k | 346 / 131k | 8.4 vs 1.0 | 12.5 vs 4 |

"Arrive" is 1 / spawn interval, "kill" is what the reference guns can do with whole bullets. When arrivals pass kills, the crowd grows until the alive cap and the players have to live by moving.

### Why these shapes
- **Health** grows 18% per round from 13 to 20, 14% after (the softer 10% from round 31 went out after the bot runs: teams never ended). The reference gun needs about 1 to 5 bullets from round 5 through 35, so it never turns into a sponge. A player one purchase behind (epic and machine at 20, about 2000 per bullet) needs 3; one without the machine (about 700) needs 7 and feels why they should buy it.
- **The machine is a spike on purpose**: bullets drop to about 1 right after buying it, then creep back up.
- **Count** grows by 5 per round instead of 2.2 (times the player factor) and the old 34+17n ceiling rises with it, so kills, money and crowd all keep growing.
- **Alive cap** grows by `1.6 + 0.8 x extra players` per round: solo 57 at round 30, four players 150 at about 40, eight players 150 at about 25.
- **Speed and mix**: runners keep speeding up, a bit faster from 25, to 1.75x (8 m/s, as fast as a sprint) from about round 43, hounds join normal waves from 16 up to 12%, spitters reach 25%, brute ceiling rises past the old one.
- **Damage** keeps the browser slope to round 20, then adds 0.12 per round (2.1x at 25, 2.7x at 30, 3.9x at 40), ceiling 8. With the old ceiling of 2.2 a third of the bot games never ended.
- **Effect power**: spells, statuses, cards and glow-up effects hit for a share of a walker's health, so unlike guns they never fell behind. `effect_power` takes 8% per round off from 21 (0.43 at round 30, 0.19 at 40), floor 0.12.

The model crosses over at about round 18 solo and 28 for four players, which is where DESIGN wants those runs to end. Money is slightly tight for eight players around round 14 to 18 (about one round behind schedule) and piles up for solo after 25.

## Presets

| | ramp | offset | pressure | toughness | cruelty | other |
|---|---|---|---|---|---|---|
| Casual Friday | 0.8 | 0 | 0.8 | 0.85 | 0.75 | income 1.15x, fewer spitters and hounds |
| Normal | 1 | 0 | 1 | 1 | 1 | |
| Unpaid Overtime | 1.2 | 1 | 1.2 | 1.1 | 1.25 | more hounds late |

Casual and Overtime are starting guesses. Overtime compounds: at round 25 it has about the health Normal has at 31.

## What a bot run should check
1. The round where solo and four player bots die on Normal (targets 15-20 and 25-30).
2. Bullets per kill and round length from 13 to 30 with real purchases, mods and glow-ups.
3. Whether teams of 4 and 8 see any crowd between rounds 14 and 24. The model says arrivals are well below what they can kill; if it is dull, raise `count` or lower `spawn_interval` late (`spawn_interval.segments`, `divide_per_player`).
4. Whether hp at 13-20 punishes a team that opened the map before buying the machine.
