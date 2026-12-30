# Task board

Kept by the lead. Owner folders are exclusive while a task runs. *open* files take small additive edits from anybody: `sim/modules.gd`, `sim/actions.gd`, `core/effects.gd`, `data/stats.json`, `data/sounds.json`, `data/assets.json`, `client/modules.gd`, `core/enums.gd` (append).

## Wave 1: foundations (parallel)
| Id | Task | Who | Owns | Status |
|---|---|---|---|---|
| W1-SIM | Sim core: loop, players, damage path, statuses, surfaces, rounds, combat messages, base data tables | Opus 5.6 | `sim/{sim,players,combat,status,surfaces,actions,rounds,snapshot}.gd`, `data/{weapons,knives,gloves,crates,cards,powerups,zombies,tiers,statuses,surfaces,reactions,stats}.json` | done, 32 tests, 4 bots reach round 10 |
| W1-AI | Zombie brains, spawning, dummy, llama, Rotfather, quest | Opus 5.6 | `sim/{zombies,spawner,dummy,llama,boss,quest}.gd` | done, 33 tests, boss and quest play through headless; worst tick 13.6 ms |
| W1-SHOP | Rules and economy: doors, boards, wall guns, box, power, drops, crates, offers, chair, goose, ducks, toilet | Sonnet 5.6 | `core/rules.gd`, `sim/{shop,box,drops,crates,offers,silly}.gd`, `data/economy.json` | done, 33 tests |
| W1-TOYS | Special weapons, sim side: deck, pickle, lid, flamethrower, wonder guns, ice ride | Sonnet 5.6 | `sim/{cards,gum,lid,flame,wonder,ice_ride}.gd`, `data/{gum,lid,ice_ride}.json` | done, 48 tests, nothing seen on screen yet |
| W1-WORLD | Grid, nav, layouts, validator, both old maps as data | Opus 5.6 | `world/*.gd`, `data/maps/`, `data/house_rules.json`, `docs/MAPS.md`, `tools/maps/` | done, 16 tests, 800 golden rows match, not walked on screen yet |
| W1-NET | App flow, transports, sim host thread, tunnel, ctx, player movement, remote entities, interact | Opus 5.6 | `net/`, `client/{app,game,ctx,modules,player,interact,camera}.gd`, `client/entities/`, `tests/scenario.gd` | done, two processes play together; cloudflared tunnel unpublished by Cloudflare (530), retry |
| W1-GUNS | Weapons on the client: input, hits, projectiles, viewmodel animation, knives, scope | Opus 5.6 | `client/weapons/` | done, all 30 looked at, plays in greybox |
| W1-CROWD | Crowd renderer, FX pool, settings and quality presets, performance harness | Astra | `client/crowd/`, `client/fx/`, `core/settings.gd`, `assets/shaders/crowd*`, `tools/bench*`, `docs/PERF.md` | done, 200 zombies avg ~317 fps in a test scene, 1% low 66-78 while the machine is busy: recheck when quiet |
| W1-UI | Theme, main menu, lobby, HUD, Tab, settings screen, pickers | Opus 5.6 | `ui/` (not `ui/dev`), `assets/{fonts,icons}`, `data/strings/ui.json` | done, looked at by lead |
| W1-ENV | Look of the world: shaders, painted textures, architecture kit, world builder, light and sky | Opus 5.6 | `world/view/`, `assets/{shaders,textures}`, `assets/models/kit/`, `tools/blender/kit*` | done, 1080p High 2.2-2.4 ms mean, worst room 3.5 ms (RTX 3070), runs on all three maps |
| W1-CHAR | Characters: zombies with variants, players, dog, llama, Rotfather, goose | Opus 5.6 | `assets/models/chars/`, `tools/blender/chars*` | done, looked at by lead, not yet seen in play |
| W1-ARMS | All guns, knives, gloves/hands, projectiles | Astra | `assets/models/arms/`, `tools/blender/arms*` | done, 68 models, looked at by lead |
| W1-PROPS | Machines and interactables: mystery box, vending machines, altars, bench, The Machine, crates, furniture | Astra | `assets/models/props/`, `tools/blender/props*` | done, 137 models, looked at by lead, not placed in a map yet |
| W1-AUDIO | Sound design and music, sound player | Astra | `assets/audio/`, `tools/audio/`, `client/audio.gd`, `data/sounds.json` | done, not listened to yet |
| W1-AUDIT | IP audit of the browser game and of the new plan, rename map | Sonnet 5.6 | `docs/IP_AUDIT.md`, `data/renames.json` | done |
| W1-DIFF | Difficulty system and curve maths | Sonnet 5.6 | `core/difficulty.gd`, `data/difficulty.json` | done, 10 tests |
| W1-CONTENT | Content as data: perks, glow-ups, mods, signatures, schools, spells, blip, reactions wishlist | Opus 5.6 | `data/{perks,glowups,mods,signatures,schools,spells,blip}.json`, `docs/CONTENT.md` | done, lint passes, balance is arithmetic only |

## Wave 2: features
| Id | Task | Who | Owns | Status |
|---|---|---|---|---|
| W2-DEV | Dev panel behind `--dev` | Sonnet 5.6 | `ui/dev/`, `sim/dev_tools.gd` | done, 15 tests, 28 pages looked at; clicking and some cheats untried |
| W2-EFFECTS | Effect engine, perks, glow-ups, bench, Gun Wash (sim) | Opus 5.6 | `sim/{hooks,actions,perks,glowups,bench,gun_wash}.gd`, `core/{effects,stats}.gd` | done; full suite 372 tests, its own all pass |
| W2-MAGIC | Six schools, Blip, altars, reactions (sim) | Opus 5.6 | `sim/{abilities*,blip,altars,surfaces}.gd` | done, 63 tests; 2.3 ms a tick with 150 zombies and 4 full casters, goal was 1.5; not seen on screen by its author |
| W2-COPY | Flavour text, menus, announcer, signs, tips | Gemini Neon | `data/copy/`, `docs/COPY.md` | done, read and merged by lead |
| W2-RESORT | Soggy Bottom Resort: layout, variants, quest spots | Opus 5.6 | `tools/maps/src/resort.map`, `docs/RESORT.md` | done: validator clean on 1,208 sampled layouts, 22 Blip lines, 3 stuck zombies in 10 bot games; no human has played it |
| W2-TOYCLIENT | Deck, lid, noodle arms, flame, wonder guns on screen | Opus 5.6 | `client/toys/`, `client/weapons/kinds/` | done, 15 tests, clips looked at by lead; 0.5-0.9 ms a frame on a busy machine, re-measure; wonder guns look too big |
| W2-ICONS | 118 missing icons | Astra | `assets/icons/`, `tools/icons/` | done, looked at by lead |
| W2-SPELLCLIENT | Blip, six schools, patches and reactions on screen | Opus 5.6 | `client/abilities/`, `client/surfaces.gd` | done, 11 tests, all 19 spells and Blip filmed from both sides; most single upgrades not pictured |
| W2-CREATURES | Boss, piñata, teammates, quest moments, final crowd bake | Opus 5.6 | `client/entities/`, `client/crowd/`, `client/boss/` | done, 14 tests; boss, piñata, teammates and quest seen on screen; live Classic with 200 zombies 273 fps average, 169 for the 1% low |

## Wave 3: make it one game
| Id | Task | Who | Owns | Status |
|---|---|---|---|---|
| W3-BUILD | Linux and Windows builds: `tools/build.sh`, `tools/build_check.sh` | lead | `export_presets.cfg` | both export in 15 s, 240 / 274 MB; two copies of the Linux build play together; Windows never started (no Windows here) |
| W3-PARITY | Browser version against Godot, row by row | Opus 5.6 | `docs/PARITY.md`, `tests/test_parity_*` | done: 129 rows, 72 same, 26 fixed, 24 changed on purpose, 1 different, 2 missing, 4 not judged; full suite 471 tests green |
| W3-PLAY | Autopilot plays the real client on all maps, finds and fixes | Opus 5.6 | `tests/play_*`, `tests/scenarios/play_auto.gd` | done: all three maps play from menu to end screen and back; its open list was handed out |
| W3-SIMSPEED | Sim tick: average and worst ticks with late builds and big hordes | Astra | hot paths in `sim/`, `world/map_grid.gd` | done: 200 zombies with late builds 7.7 to 3.5 ms mean, p99 19 to 9 ms, worst 24 to 16 ms; overlapping magic still has 35 ms ticks |
| W3-BALANCE | Bots that shop, learn and cast; difficulty over rounds 1 to 40 on all maps; fair builds | Opus 5.6 | `tests/balance*`, `tools/balance.sh`, numbers in `data/`, `docs/BALANCE.md` | done: numbers tuned from bot games, 4 bugs fixed |
| W3-FRAMES | 160 fps in the real game: hitches, crash at exit, 1% lows | Astra | `client/` hot paths, `docs/PERF.md` | done: loading off the main thread, shader warm-up, clean exits; averages above 160 at High on all maps while other work runs, 1% lows only to be judged on a quiet machine; one heap corruption never reproduced |
| W3-TOUR | Every tier, mod, signature, glow-up, altar upgrade, cheat and setting on screen | Sonnet 5.6 | `tests/scenarios/tour_*`, `docs/TOUR.md` | done: 594 checks on screen, 15 faults fixed, open list closed by the lead |
| W3-ART | Rooms distinct, landmarks, cover, readable fights | Opus 5.6 | `world/view/`, `tools/blender/`, `tools/maps/src/` | done: every room its own look, boss and far zombies readable, +0.1 ms on average; roof and river have little cover |

Still to hand out: final performance numbers on a quiet machine · sound pass.

Doors (lead, 05:20): `--scenario=doors_all` stands in front of every door of a map, 330 spots: all 46 closed doors of the three maps show their prompt and open with the key, the resort Spa included. Far outline of zombies softened by a third.

## Last round (lead, 07:30)

- Tinker Bench sells ammo for the held gun (`Progress.ammo_cost`), box guns included. Bots that live on box guns: round 20.6 before, 27 after (8 games).
- Sleeve Surprise: a ground stab hits up to three. Mind Over Splatter never eats the mana of one Blip.
- Performance on a quiet machine: see PERF.md, goal met. Final run: 498 tests, 0 failed; both release builds made, the Linux one hosts and joins.
- Host crash seen once ("free(): chunks in smallbin corrupted"): `tools/join_soak.sh`, 78 joins into three hosts with poisoned memory, no crash. Not explained, not seen again.

Open for Sam: softer first llama for solo players (round 7)? Four players last to about round 37 on Normal with bots, the design says 25 to 30. A name for the game. Nobody has played or listened yet.

## Updater (2026-12-30)

| Id | Task | Who | Owns | Status |
|---|---|---|---|---|
| UPD | Updates from GitHub Releases, release script | Opus 5.6 | `core/{boot,updater,update_info}.gd`, `ui/screens/update_note.gd`, `data/updates.json`, `data/strings/update.json`, `tools/release*`, `tools/update_check.sh`, `docs/UPDATES.md` | done on Linux, never started on Windows. On the 10:57 checkpoint plus the updater: 513 tests, 0 failed (one timing test needed a second, quiet run). `.builds/{linux,windows}` and the friends zip are that state, without the work begun after 10:57 |

The GitHub project is saltwick/zombies-slop (2026-12-30). Release 0.1.0 is ready there as a draft; publishing it is one command, `tools/publish.sh 0.1.0`. Copies made before that have no update address and never update.

### When all agents of 2026-12-30 are done (lead)
1. Full `tools/test.sh` and `tools/check.sh` green (a mid-edit snapshot had 24 failures from crates, slide and wave pool work).
2. `Protocol.VERSION` raised if old and new copies can no longer play together.
3. Rebuild `.builds/*` and the zip: they are from the 10:57 checkpoint. Hand nothing out before `github` in `data/updates.json` is set, such copies can never update.
4. With a repository: `tools/release.sh --full 0.1.0`, keep `.builds/base/0.1.0/`. Then `docs/UPDATES.md`.
5. Left from the bar/slots report: failing in the shared tree on 2026-12-30: test_start_patches (ice at 24,6,23), test_every_line (Blip at the Big Slide), missing text prompt_pump_, two fire doorway tests, test_net_app_calls in the full run only. `spot_tile.gd` logs a missing `full`. `float_ball` has too few triangles for the model check. copy_check had 2 errors.
6. Arcade: haze from a lamp over the left slot machine, the giant joystick hides the second one from some angles.
7. Crate report: `ui/hud/capsule_panel.gd` is unused. Weapon wheel, speed and `test_net_app_calls` to be rerun on a quiet machine.
8. Slide report: rerun slide tests once the tree compiles, look at tumbling zombies (12% smaller), waxed variant and low camera shake. Hall lamps are listed by hand in `resort.map` now.
9. Stations report: run `tour_settings`; tutor prompt touches its price tag at 1.5 m; autopilot got stuck once in the lobby after buying at the tutor; have Gemini Neon go over the `short` texts.
10. See `docs/CRASHES.md` for crashes. Board/river/wave report: ONE UNEXPLAINED CRASH when a run was restarted mid-session (not seen in two later restarts): restart many times in the final check. Bullets pass through the wave button and steam valve. Dive splash small from afar. Wave warning banner can come late behind other banners. 11 of 648 tests failing (magic, spell client, fx, copy, sim core).
11. Enemies report: `get_height on a null value` once in a dark resort run, not repeated, source unknown: watch the log. Runner hard to tell from walker at 20 m. Look at the player body if `chars_human.py` is rebuilt (coat weights changed). A live fight with the new bodies not tried.
12. Effects report: `test_bots_big` failed there every time, passed for me at 13:29: watch it in the full run. `test_speed_classic`, `test_eight_players_speed`, `test_net_app_calls` need a quiet machine.
13. Magic report: balance numbers rest on 2 short runs per spell, Shattering Ice maybe too strong solo (1.3 to 1.7x kills), resort roof altar on a narrow rim by the broken skylight (move it), `test_eight_players_speed` 0.67 ms against 0.5 on a busy machine, `tour_altars` outdated, explorer page to be rebuilt.
14. Crash hunt done (`docs/CRASHES.md`). In the final check: many restarts with a window. Headless runs can fail at random because of an engine fault.
15. Effects report: someone who joins late sees violet fire as orange until the next ignite; fire and stars can hide zombies for a moment; flashes of all effects together were never measured against the flash limit.
16. Spells report: listen to the new sounds; Ward milky when a crowd presses on it; big fight on classic 122 fps before, 109 to 115 now on a busy machine: measure `tools/fight.sh` again when quiet (goal 160 on High); four full Fire Walls online not measured; one 3.1 s stall in the first run, not repeated.
17. Deck report: very strong against dense crowds, play full rounds with it; not every fusion pair looked at.
18. FINAL CHECK, 2026-12-30 14:35: 694 tests pass (one crowd test got 80 s instead of 60, slow walkers were still on their way), 636 scripts, 11 autopilot and tour runs on all maps, 9 restarts and 222 joins with a window, builds host and join (41 joins). `Protocol.VERSION` 3. Fixed on the way: resort roof altar moved off the skylight rim; E and Z beside an altar buy only after a quarter second of looking and with nobody in the way (they bought Rush for 2,500 in a fight). Frame rate with a training job on 12 threads: classic 155, big 173, resort 165 with 200 zombies on High; measure again when quiet. Points 1 to 17 that are still open: sounds never listened to, texts of the last days not gone over by Gemini Neon, balance of Shattering Ice and the deck in full rounds. Explorer page: Astra.
