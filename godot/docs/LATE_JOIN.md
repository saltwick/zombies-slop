# Joining a round already in progress

A client must be able to forget every earlier event. The same rule applies when a connection comes back. On `welcome` discard the previous views and interpolation buffers. The first `g` supplies the map and player rows. In play the host sends the joining client a `roster` with the current snapshot rows before sending effects that refer to those bodies. Normal `s` packets go through interpolation and can arrive after those effects.

In the table, **row** means an entry in `g.players`. **Join** means the owning simulation module sends its current objects to that client in `on_join` or `join_events`, including on reconnect. It uses the same reliable, ordered stream as live changes. An object with a deadline sends its time left or its age. No event history is needed. A dropped snapshot heals on the next one.

## Zombies and weapons

| Event | What lasts | How a new client learns it | Audit |
| --- | --- | --- | --- |
| Spawn, `zhit`, `react`, elemental hits | Type, pose, HP, scale, normal fire, frost, ice, shock, marks, flattening, pinning, dancing and other statuses | Snapshot zombie row, including action and 16 status bits | OK |
| `flame`, `ignite`, `zdie`, `fall` | Violet flame on a living, falling or dying zombie | Burning is bit 0. Bit 15 selects violet while that burn is active. Both the body and its particles use it. Death carries the bits at the hit, including between snapshots. A lethal flame hit also identifies itself. | Fixed |
| `dummy` | A line above a talking zombie | Snapshot action for poses. Join sends the live line and time left. | Fixed |
| `wonder`, `swarm` | Hole in a Can, moving bee clouds and targets | `g.fields` keyed by field ID, with position, target, owner, radius and remaining life. Reconcile with predicted shots and retire missing fields. | Fixed |
| `lid`, `block` | Bin lid in flight or held in front | Join sends the current leg and flight clock. Snapshot flags show blocking. | Fixed |
| `deck`, `card`, `gunbreak` | Owner's hand, draw pile and cards on the floor | Join sends the held deck to its owner. Weapon rows and drops show possession and location. | OK |
| `cfx` mat, bun, sum, gary, rent, fusion | Mats, bunnies, moths, kettles, pals, monitors, fused creatures, Gary and pending rent | Join sends current objects, IDs, equipment and targets. Hidden partners stay hidden. Fixed a first-frame reset that discarded this list. | Fixed |
| `cfx` clamp | Boots on victims, even big ones that only slow down | Join sends active clamps by zombie ID with remaining time. Other pinning effects do not put boots on a zombie. | Fixed |
| `cfx` ready, heal, wallet | Pending rescue, revived players, balances | The host keeps pending rescues. The heart and wallet are short cues. Player rows show the outcome. | OK |
| `summon`, `pets`, `coins`, `candy` | Decoys, pets, other summons and their loot | Join sends live summons with position, owner and life. Movement reports continue and loot is in `g.drops`. | OK |

## Spells and ground

| Event | What lasts | How a new client learns it | Audit |
| --- | --- | --- | --- |
| `surf`, `react` | Patches, burning walls, pools, strips, morphs, holes, exits and auras | Join sends each surviving patch with current shape, kind, modifiers, owner and time left. Clear old movement patches and sound loops on welcome. | Fixed |
| `dome`, `surf` | Bubble, rolling shell, spikes, charge and wear | The surface carries type, follower, spikes and both original and remaining hits. | Fixed |
| `wall` | Rising and damaged ice walls, solid blocks | Join sends walls, age and surviving block health. The same rows rebuild collision and art. | OK |
| `ice` | Ice ride and trails | Join sends strips with point ages and active riders with time left. Leaving stops a personal ride. | OK |
| `cast`, `spell`, `ward` | Held spells, shield stance, ward pressure, rolling snowball and sprint | Join sends the active cast, age and spell parameters, including current rolling position, blocks and ward load. No extra payment or cast input. | Fixed |
| `spell` ball, exit, pop | Lightning ball, Pocket Hole and its way out | The ball has its own catch-up. The patch has the exit and the player row has the time to move it. | OK |
| `angel`, `spell` Rush | Halo and running shoes | Initialize from row `angel` and `rush` once the roster is present. | Fixed |
| `cd`, `boon`, `blip` | Spell cooldowns, spent charges, buffs and return window | On reconnect send remaining cooldowns and used charges from the ledger. Rows carry buffs. A teleport, including re-entry, cancels the old Blip return. | Fixed |
| `safe`, `push`, `fling`, `drain` | Host immunity, changed velocity or resources | Immunity is a host damage check. Positions and health come from snapshots and player rows. Never apply an old impulse or mana drain twice. | OK |

## Players, loot and progression

| Event | What lasts | How a new client learns it | Audit |
| --- | --- | --- | --- |
| `join`, `leave`, `tp`, `respawn`, `dmg`, `down`, `revived`, `died` | Presence, position, weapons, health, bleed, revive progress and spectator state | `g.host`, player rows and snapshot positions and flags. Welcome clears stale bodies before the roster. | Fixed |
| `chair`, `emote` | Occupied seat and dance | `g.chair`, row chair time and snapshot flags. Remaining dance time comes from the row. | Fixed |
| `buy`, `picked`, `tier`, `mod`, `wash`, `learn`, `spot`, `blade` | Money, guns, knife, gloves, tiers, upgrades, perks, spell slots and station stock | Player rows include loadout, active slot, sources, plan, bench and purchases. Equipped gun and tier also travel in snapshots. | OK |
| `glow`, `glowquest` | Pending choice, owned upgrades and progress | Join reopens an outstanding choice for its owner. Rows carry upgrades and quest counts. | OK |
| `bar`, `gum` | Drinks, next drink, noodle arms and raised fists | `g.bar` and row `drinks`, `gum`, `fists`. Both local and remote arms read the rows. | OK |
| `powerup`, `loot`, `ammo`, `banana`, `box` | Timed bonuses, sale, drops, gun offers, bananas and claw machine rolls | `g.fx`, `fireSale`, `sale`, `box`, `drops` and player rows. Ammo refill is immediate. | OK |
| `case`, `unbox`, `case_got` | Spinning and opened cases, prizes, equipped knife or gloves | `g.cases` with elapsed and remaining time. Join also sends the owner's private spin with elapsed time. | OK |
| `round`, `roundend`, `over` | Round, intermission, special wave, final board and awards | `g.round`, `left`, `special`, `inter`, `phase`. The host freezes finishers, counters and victory in `g.result` before sending the final state. Joining at results needs no loaded game. | Fixed |

## Resort, quest and music

| Event | What lasts | How a new client learns it | Audit |
| --- | --- | --- | --- |
| Layout, `door`, `board`, `poweron` | Lift variant, open paths, window planks and power | Compile `g.layout` seed and picks, then apply `doors`, `boards` and `power` to the grid and views. The lift is a layout choice. | OK |
| `crank`, `pump` | Hands turning a wheel, powered pumps and boiler | Join sends current workers and time left. `g.pumps` supplies switches and lamps. | Fixed |
| `surge` | Wave and steam warnings, motion and rest rounds | `g.surges` plus join phase, elapsed time and activator. Clear the previous ride on welcome. | Fixed |
| `slide`, `spring`, river | Routes, riders, moving zombies, current and landings | Layout and map motion define the routes and current. Snapshot positions, flags and actions place riders. The launch and splash are cues. | OK |
| `slot` | Reels, delayed last stop, jackpot, payout and cooldown | `g.reels` supplies phase, elapsed time, stops, symbols and near miss. Resume the loop and use `g.drops` for payouts. | Fixed |
| `goose`, `toilet`, `duck` | Bribes, rewards, collected ducks and secret song | `g.goose`, `drops`, `ducks` and remaining `duckSong`. Refill checks stay on the host. | Fixed |
| `quest`, `rune`, `soul`, `dial`, `tp` | Quest step, carried and placed pieces, shrine, clues, dials and portal trip | `g.quest`, `runes`, `portal` and player positions | OK |
| `boss`, `slam`, `spit` | Body stage, rage, hearts, shield, rise, transitions, stun, death and attacks | `g.boss` and roster bodies. Join resumes poses, waves, beam sweep, pull and charge using elapsed time. Rain impacts identify themselves. | Fixed |
| `llama` | Round boss health, rage and charge | Boss bar and snapshot health, plus join charge destination and wind-up left | Fixed |
| `win`, score changes | Victory, celebration, fight and round music | Quest step 6 persists. Join sends the remaining celebration. Audio selects the track from boss stage, special wave, intermission and song time. Playback is local. | Fixed |

Short impacts, muzzle flashes, dialogue cues, camera shakes, bullet marks, fading corpses, particles and sounds are local presentation. Their history is never replayed. A player who actually sees a death uses the host's death row. A player arriving afterwards sees the survivors. The host still owns delayed damage, pending payouts and timers that have no client view.

## Regression checks

- `tools/test.sh late_join` compares two real client module trees fed encoded host packets, then reconnects one after fields expire. It also checks moving boss attacks and joining at results.
- `tools/test.sh toys_flame` and `tools/test.sh fx_crowd` check the 18-byte row, overlapping burn times, the renderer and deaths between snapshots.
- `DISPLAY=:0 godot --path . -- --dev --scenario=late_fire --port=8467 --res=1100x620` connects a WebSocket guest after ignition. The guest renders its own world in a second viewport. Compare `.shots/late_fire/host.png` and `.shots/late_fire/guest.png`.
