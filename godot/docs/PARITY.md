# Browser game against Godot

72 same, 26 fixed, 24 on purpose, 1 different, 2 missing, 4 not judged. Paths on the left are in the browser game, on the right in `godot/`.

- **same**: both sides read. **fixed**: was missing or different, now the same (test named). **on purpose**: a design document says so (`DESIGN:n` = line of its section).
- **different**, **missing**: open. **not judged**: at least one side was not looked at.
- "read only" = nothing was run for this row. Line numbers are from 2026-12-30.
- `tools/parity/compare.py` compares the numbers, `tools/parity/events.py` the events, sounds and texts. Tests are in `tests/test_parity_*.gd` unless another file has them. For gum, ice and lid `compare.py` only finds out that a number exists somewhere in the new table, so read those rows with the tests beside them.

## Rooms, joining, leaving

| What | Browser | Godot | Status | Proof |
|---|---|---|---|---|
| Room code of 4 letters without vowels, empty rooms close after 120 s | `server/rooms.js:9` | `net/game_server.gd:122` `net/game_server.gd:133` | same | test_net_rooms_by_code |
| Host gone: 10 s grace, then the lowest id leads | `server/rooms.js:26` | `sim/players.gd:195` | same | test_parity_leader_gone_ten_seconds |
| Only the leader starts, restarts, kicks, picks the map, hands over | `server/rooms.js:64-69` | `net/room.gd:21` | same | test_parity_only_the_leader, test_net_kick_and_host_leaves |
| Player who hosts the game leaves: game ends for the guests with a clear screen | `server/rooms.js:26` (own server, game goes on) | `net/game_server.gd:161` `client/app.gd:336` | on purpose | ARCHITECTURE; test_net_kick_and_host_leaves |
| 8 players, 9th refused | `server/game.js:73` | `sim/players.gd:72` | same | test_full_and_host |
| Unique names, unique colours | `server/game.js:94-95` | `sim/players.gd:216` `sim/players.gd:229` | same | test_parity_names_and_colours |
| Late joiner: points min(9000, 500 + 400 per round), smg from round 5, ak from 10, 4 s safe | `server/game.js:87` | `sim/players.gd:133` | same | test_parity_late_joiner |
| Reconnect within 180 s keeps the seat | `server/game.js:23,73-93` | `sim/players.gd:72` | same | test_reconnect, test_net_reconnect_keeps_seat |
| Reconnect during the boss fight lands in the arena | `server/game.js:89-91` | `sim/portal.gd:105` | fixed | test_parity_reconnect_in_the_fight_lands_in_the_arena |
| Reconnect below after the trip ended lands at the start | `server/game.js:89-91` | `sim/portal.gd:105` | fixed | test_parity_reconnect_below_after_the_trip_goes_to_the_start |
| Client tries again after 0.4 s, doubling, at most 4 s | `client/net.js:42` | `net/net_client.gd:101` | same | test_parity_reconnect_waits_longer_each_time |
| Chat typed while offline is sent later | `client/net.js:24` | `net/net_client.gd:51` | same | test_parity_chat_waits_for_the_line |
| Snapshots per second | `shared/constants.js:8` (15) | `net/room.gd:79` (20) | on purpose | ARCHITECTURE; read only |
| Invite: link with ?code= | `client/hud.js:59-130` | `ui/screens/lobby_screen.gd` (invite code or explicit LAN address) | on purpose | ONLINE.md and tests/scenarios/online.gd |
| Web hosting only: rooms survive a server restart, page reloads for a new version | `server/rooms.js:45-60,98` `client/net.js:57` | - | missing | web hosting only, not planned; read only |
| Default name "Slopper n" | `server/game.js:94` | `sim/players.gd:216` | fixed | test_parity_names_and_colours |

## Lobby and menus

| What | Browser | Godot | Status | Proof |
|---|---|---|---|---|
| Join screen: name, colour, code | `client/hud.js:59-130` | `ui/screens/main_menu.gd` `ui/screens/player_slot.gd` | same | read only |
| Lobby: players, leader, map choice, start | `client/hud.js:64-199` | `ui/screens/lobby_screen.gd:141` `ui/screens/lobby_screen.gd:243` | same | test_parity_lobby_buttons |
| Chat in the lobby and after the game, Enter opens it | `client/hud.js:249-264` | `ui/screens/ui_screen.gd:43` `ui/screens/over_screen.gd:18` | fixed | test_parity_lobby_shows_chat (the box was there and stayed empty) |
| Map vote | - (leader picks, there is no vote) | `ui/screens/lobby_screen.gd:224` | same | test_parity_lobby_buttons |
| Difficulty | - (none) | `core/difficulty.gd` | on purpose | DESIGN:26; test_difficulty |
| Pause menu: volume, mouse, field of view, leave | `client/hud.js:69` | `ui/screens/pause_menu.gd` `ui/screens/settings_screen.gd` | same | read only |
| Defaults: volume 0.7, mouse 1, field of view 80 upright | `client/main.js:22` | `core/settings.gd` (volume 0.8, mouse 1, 110 across = 78 upright) | different | tiny; read only |
| Picture gets cheaper below 40 fps | `client/main.js:51-66` (never comes back) | `core/keep_smooth.gd:47` `core/settings.gd:170` | fixed | test_parity_smooth_*; scenario parity_smooth in a real window. Now also goes back up |
| Game over: points, kills, heads, downs, revives per player | `client/hud.js:202-217` | `ui/screens/over_screen.gd:66` | same | gallery picture over_won |
| Game over sorted by kills | `client/hud.js:209` | `ui/screens/over_screen.gd:11` | fixed | test_parity_game_over_by_kills_and_awards |
| Awards: one each | `client/hud.js:202-208` | `ui/screens/awards.gd:21` | on purpose | COPY.md |
| Awards for melee, doors, boards, box, flushes, Blips, slides, goose, spent could never be won | - (new) | `sim/tally.gd:36` | fixed | test_parity_every_award_can_be_won |
| Award for the worst connection (120 ms and more), award for the fewest kills | `client/hud.js:205-206` | `ui/screens/awards.gd` | fixed | test_parity_game_over_by_kills_and_awards |

## Keys and communication

| What | Browser | Godot | Status | Proof |
|---|---|---|---|---|
| WASD, Shift, Space, C, R, F, V, 4, T, Q, G, E, X, 1 2 3 + wheel, H, Tab, B, Enter, Esc | `client/hud.js:18-19` | `core/controls.gd` | same | test_parity_keys |
| Y calls for help, 4 s apart | `client/hud.js:266` | `ui/hud/hud_events.gd:212` | same | test_parity_help_every_four_seconds |
| Arrow keys turn the view | `client/player.js:152` | `client/player.gd:271` | same | test_parity_arrow_keys_turn |
| Honk (H) and dance (B): a quarter second apart, not when dead, no dancing on the floor or in the chair | `client/hud.js:268-274` | `client/player.gd:254` | fixed | test_parity_emote_rules |
| Power wheel: tap 0.18 s, dead zone 26, leash 110 | `client/wheel.js:5` | `ui/hud/hud_wheel.gd:55` `ui/hud/hud_wheel.gd:62` | same | test_parity_wheel |
| Chat 5 at once then 1 a second, 140 letters; emotes 6 then 3 | `server/game.js:352-353` | `sim/players.gd:532` | same | test_parity_chat_and_emote_limits |
| Feed: 6 lines, 7 s | `client/hud.js:241` | `ui/hud/hud_feed.gd` | fixed | test_parity_feed_and_streaks |
| Captions at 3, 4, 5 kills in 4 s; a feed line at 5, 10, 20, 35 in a row | `client/hud.js:319-329` | `ui/hud/hud_events.gd:49` | fixed | test_parity_feed_and_streaks. The line is only seen by yourself, like before |

## HUD

| What | Browser | Godot | Status | Proof |
|---|---|---|---|---|
| Health, mana, points, ammo, round, zombies left | `client/hud.js:359-396,448` | `ui/hud/hud_vitals.gd` `ui/hud/hud_gun.gd` `ui/hud/hud_ticket.gd` | same | gallery pictures |
| Hit markers, damage arrows, point pops | `client/hud.js:285-299` | `ui/hud/hud_aim.gd:26` `ui/hud/hud_edge.gd` `ui/hud/hud_labels.gd` | same | test_parity_hit_marks_and_arrows, point pops read only |
| Buy prompts and hold-to-use, reach | `client/hud.js:292` `client/interact.js:23,64` | `client/interact.gd:151` `client/interact.gd:82` | same | test_shop_prices, test_solid_and_usable |
| Room name when you walk in | `client/hud.js:452` | `ui/hud/hud_place.gd` | fixed | test_parity_room_name |
| Time left on a trip below | `client/hud.js:453` | `ui/hud/hud_place.gd` | fixed | test_parity_trip_timer |
| Quest line says which rooms hold the clues and where the portal is | `client/hud.js:219-232` | `ui/hud/hud_scoreboard.gd:73` | fixed | test_parity_quest_says_where |
| Quest line in the fight: kill the hearts, or "yellow: jump, red: get out" | `client/hud.js:229` | `ui/hud/hud_scoreboard.gd:53` | fixed | test_parity_quest_line_in_the_fight, gallery picture hud_boss1 |
| Hint for the blade in the air, first three times | `client/hud.js:387` | `ui/hud/hud_gun.gd:50` | fixed | test_parity_blade_hint_three_times |
| Teammate markers, downed marker with time | `client/hud.js:409,420-428` | `ui/hud/hud_markers.gd` `ui/hud/hud_down.gd` | same | read only |
| Tab: scoreboard | `client/hud.js:456` | `ui/hud/hud_scoreboard.gd` `ui/hud/tab_screen.gd` | same | gallery picture |
| Running effects shown on the left | `client/buffs.js` | `ui/hud/tab_screen.gd` | on purpose | DESIGN:63; read only |
| Two guns offered: swap panel | `client/offer.js` | `sim/offers.gd` `world/view/pickups.gd` | on purpose: no panel, the gun lies next to you and F swaps it | test_a_gift_with_full_hands |
| Crate reel | `client/reel.js` | `ui/hud/reel_panel.gd` | on purpose: smaller and higher up, never takes the mouse, F takes the item at the case | scenario crate_open |
| No connection sign | `client/hud.js:437` | `client/app.gd:284` | same | read only |
| The others read and hear what somebody learned | `client/hud.js:327-351` (powers bought) | `ui/hud/hud_events.gd:96` `client/audio.gd:562` | fixed | test_parity_feed_says_who_learned_what, test_parity_learning_is_heard (that the sound is hooked up, not how it sounds) |

## Moving

| What | Browser | Godot | Status | Proof |
|---|---|---|---|---|
| Walk, sprint, jump, gravity, step, crawl, aim and back speed | `shared/constants.js:10` `client/player.js:160-190` | `data/movement.json` `client/mover.gd:122` | same | compare.py, test_net_move_speed_and_jump |
| Slide | `client/player.js:93-105` | `client/mover.gd:161` | same | compare.py, test_net_move_slide |
| Slide hop, top speed | `client/player.js:105-120` | `client/mover.gd:181` | same | compare.py, test_net_move_hop_cap |
| Thrown and pushed | `client/player.js:80-88` | `client/player.gd:169` `client/player.gd:190` | same | compare.py, test_parity_rocket_jump |
| Camera sway, landing, tilt, slide view | `client/player.js:192-199` | `client/player.gd:341` `client/camera_rig.gd:41` | same | compare.py (sway), rest read only |
| Watch the others when dead, left and right change | `client/player.js:39-43,125` | `client/player.gd:380` | same | test_parity_watching_the_others. New: you see yourself fall for 2.2 s first |
| Climb over low things | - (none) | `client/mover.gd:354` | on purpose | kept by decision, DESIGN last section; test_net_move_mantle |

## Guns and hands

| What | Browser | Godot | Status | Proof |
|---|---|---|---|---|
| Every number of every gun: damage, pellets, rate, magazine, reload, spread, recoil, range, price | `shared/guns.js:2-25` | `data/weapons.json` | same | compare.py |
| Knives, gloves, stab, walking speed with a knife | `shared/guns.js:27-63` | `data/knives.json` `data/gloves.json` | on purpose: four knives and four gloves in play, with effects and damage that grows with the round | test_melee.gd |
| Which zombie and part a shot hits | `client/weapons.js` | `client/weapons/hitscan.gd:61` | same | test_same_as_browser |
| Damage falls off, head shots, walls | `server/game.js:385` | `sim/combat.gd:65` `sim/damage.gd:7` | same | test_shotgun_like_js, test_damage_order |
| Hip spread does not change while you sprint | `client/weapons.js` (no such rule) | `client/weapons/weapons.gd:190` `data/gun_feel.json` | fixed | test_parity_hip_spread_does_not_care_about_running |
| Two guns and a handgun, wheel, empty gun reloads by itself | `client/weapons.js:150-190` | `client/weapons/slots.gd:36` | on purpose (Sam, 2026-12-30): three guns of any kind, no forced handgun | test_every_gun_shoots_and_reloads |
| Seeker, blade dive, scope 0.13 s | `client/weapons.js` | `client/weapons/kinds/` | same | test_seeker_charges_three, test_scope_waits |
| Grenade: damage, reach, price, count | `shared/constants.js:36` | `data/combat.json` `sim/combat.gd:269` | same | compare.py, test_grenade_falloff |
| Holding G cooks the grenade (a tap throws at once, as before) | - (new) | `client/weapons/weapons.gd:382` | on purpose | kept by decision, DESIGN last section; test_grenade_cooks |
| Fire rate perk: guns 1.2x as fast | `client/weapons.js:300-373` | `data/perks.json:14` | fixed | test_parity_second_helpings_shoots_faster |
| Upgrade machine: x2.5 damage, x1.5 ammo, 5000 | `shared/constants.js:34` | `sim/gun_wash.gd` `data/economy.json` | same | compare.py, test_machine_and_case_prices |
| Gun tiers, mods, bench, signatures | - (new) | `sim/bench.gd` `data/mods.json` | on purpose | DESIGN:32; test_bench |
| Gun looks and animations in the hand | `client/viewmodels.js` `client/knives.js` | `client/weapons/` | not judged | drawn new; browser side not read |

## Points, shops, box

| What | Browser | Godot | Status | Proof |
|---|---|---|---|---|
| Points for hits, kills, boards, start money | `shared/constants.js:85` | `data/economy.json` `sim/damage.gd:122` | same | compare.py, test_validation |
| Wall guns, doors, boards with a cap per round | `server/game.js:457` | `sim/shop.gd:125` `sim/shop.gd:108` | same | test_wall_gun_and_ammo, test_door, test_boards_and_round_cap |
| Every item and door of both maps can be used and costs the same | `shared/maps/` | `data/maps/` `sim/shop.gd:49` | same | test_every_item_and_door_of_the_maps |
| Box: 950, odds, 10 s to take, moves away, money back | `shared/constants.js:39` `server/game.js:327-342,488` | `sim/box.gd:106` `sim/box.gd:163` | same | compare.py, test_shop_box |
| Fire sale, insta, double, max ammo, nuke, carpenter | `server/game.js:214` | `sim/drops.gd:98` | same | test_powerups, test_fire_sale_ends_cleanly |
| Crates for knives and gloves | `server/game.js:430-442` | `sim/crates.gd` | on purpose: one hidden case instead of two boxes, mostly guns, no drops | test_crate.gd |
| Emergency Banana | - (new) | `sim/drops.gd` | on purpose | DESIGN:101 |

## Perks, powers

| What | Browser | Godot | Status | Proof |
|---|---|---|---|---|
| Perk prices | `shared/constants.js:41` | `data/perks.json` | same | compare.py |
| Five slots, a twist each, three new perks, mana x1.4 instead of power damage | `shared/constants.js:41` | `sim/perks.gd:5` | on purpose | DESIGN:44; test_fx_progress |
| More health perk fills you up when bought | `server/game.js:469` | `sim/perks.gd:8` | fixed | test_parity_big_lunch_fills_up |
| Blink with its limits | `client/powers.js:28,139` | `sim/blip.gd` | on purpose | DESIGN:65 (now Blip, Q); test_like_the_browser |
| Other powers (gale, time, rats, tether, shade) | `client/powers.js:157-259` | `sim/abilities.gd` | on purpose | DESIGN:65; test_magic_* |
| Free spell after round 1 and glow-ups from round 3 | - (new) | `sim/glowups.gd` | on purpose | DESIGN:58; test_offer |

## Staying alive

| What | Browser | Godot | Status | Proof |
|---|---|---|---|---|
| 100 health, heals after a pause, 45 s bleeding, 3 s revive, alone the revive perk gets you up once | `shared/constants.js:10` `server/game.js:139-146` | `sim/players.gd:316` `sim/players.gd:419` | same | compare.py, test_regen, test_parity_revive, test_solo_self_revive_and_over |
| Dead players come back next round | `server/game.js:108` | `sim/players.gd:403` | same | test_parity_dead_come_back_next_round |
| Going down keeps perks and guns, bleeding out loses them | `server/game.js:139-145` | `sim/players.gd:361` `sim/players.gd:388` | same | test_down_keeps_perks, test_parity_dead_come_back_next_round |

## Zombies and rounds

| What | Browser | Godot | Status | Proof |
|---|---|---|---|---|
| Health, speed, damage, count per round up to round 12 on Normal | `shared/constants.js:62-81` | `core/difficulty.gd` | same | compare.py, test_normal_matches_browser_formulas_to_round_12 |
| Steeper after round 12 | `shared/constants.js:74` | `core/difficulty.gd` | on purpose | DESIGN:26; test_steeper_after_round_12 |
| Windows, boards, climbing in | `server/ai.js:112` | `sim/ai_moves.gd` | same | test_window_and_boards, test_climbs_ledge |
| Hound round every few rounds, crawler, brute, spitter | `server/game.js:149-175` | `sim/spawner.gd:190` `sim/rounds.gd:74` | same | test_normal_matches_browser_tables_to_round_12 |
| Wind-up before a hit: 0.42 s, hound 0.3, brute 0.7, llama, boss 0.8 | `server/ai.js:174-175` | `data/ai.json` | fixed | test_parity_windups (the hound had 0.4) |
| Round with hounds starts with thunder | `client/audio.js` | `data/sounds.json` (klaxon) | on purpose | DESIGN:102 |
| Only some attack at once, they react late and come from the sides | - (all attack) | `sim/ai_attacks.gd` | on purpose | kept by decision, DESIGN last section; test_attack_slots |
| Damage growth also counts for window swipes and spit | `server/game.js:146,179` (bites only) | `sim/ai_attacks.gd` | on purpose | kept by decision, DESIGN last section; read only |
| Stuck zombies are moved | `server/game.js:176` | `sim/spawner.gd:185` | same | test_relocates_when_stuck |
| Friendly dummy with brains | `server/quest.js:29` | `sim/dummy.gd:33` | same | test_dummy_is_harmless_then_clever |
| Dummy talks in a speech bubble (at most 4, 3 s, within 28 m) | `client/entities.js:260-273` | `sim/dummy.gd:25` sends `dummy`, drawn since W2-CREATURES | fixed | events.py |

## Llama, quest, boss

| What | Browser | Godot | Status | Proof |
|---|---|---|---|---|
| Llama round, health, spit, reward | `server/quest.js:81-118` `shared/constants.js:79` | `sim/llama.gd:155` | same | test_llama |
| Quest: power, pieces, souls, dials, portal, trip, win | `server/quest.js:50-80` | `sim/quest.gd:47` | same | test_quest_classic, test_quest_big |
| Names and things of the quest | `server/quest.js` | `data/strings/` | on purpose | DESIGN:96 |
| Boss: health, stages, hearts, shield, all attacks | `server/boss.js:16-112` | `sim/boss.gd:55` `sim/boss_moves.gd:98` | same | test_full_fight, test_every_attack_hurts, test_soak_and_shield |
| Fight start ends cards and fields still running | `server/boss.js:16-23` | `sim/boss.gd:55` `sim/wonder.gd:14` | fixed | test_parity_fight_clears_cards_and_fields |
| Llama hits grow with the difficulty preset | - (always the same) | `sim/llama.gd:151` | on purpose | DIFFICULTY.md; same on Normal |
| Boss effects on screen | `client/boss/` | `client/boss/` | not judged | running task, not looked at |

## Toys

| What | Browser | Godot | Status | Proof |
|---|---|---|---|---|
| Deck: 10 cards, odds, chain of five, what each does | `server/cards.js:44-157` | `sim/cards.gd:267` | same | compare.py, test_toys_cards |
| Gum: 30 s, reach, punches, gatling, rocket | `server/gum.js:8-30` | `sim/gum.gd:140` | same | test_toys_gum; numbers only "exists somewhere" in compare.py |
| Pickle that lands inside the window | `server/gum.js:18` | `sim/gum.gd:86` | fixed | test_parity_pickle_lands_inside_the_window |
| Lid: throw, ricochet, recall, block | `server/shield.js:16-49` | `sim/lid.gd:82` `core/lid_rules.gd:61` | same | test_toys_lid; numbers only "exists somewhere" |
| Lid stops at the top of a doorway (3.65 m) | `shared/shield.js:21` | `core/lid_rules.gd:96` | fixed | test_parity_lid_ducks_under_door_frames |
| Flamethrower: cone, burn, spread | `server/flame.js:5-27` | `sim/flame.gd:17` | same | test_toys_flame |
| Five wonder guns | `server/wonder.js:13-80` | `sim/wonder.gd:57` | same | test_toys_wonder |
| Ice ride: speed, turn, life, freezing | `server/ice.js:7-33` `shared/ice.js:5` | `sim/ice_ride.gd:73` `core/ice_rules.gd` | same | test_toys_ice; now the ice capstone (DESIGN:65) |
| Toys in the hand and on screen | `client/gum.js` `client/cards.js` `client/shield.js` `client/flame.js` `client/ice.js` | `client/toys/` | not judged | running task, not looked at |

## Silly things

| What | Browser | Godot | Status | Proof |
|---|---|---|---|---|
| Chair: the sitter gets 20 for every kill of somebody else, a hit throws you out | `server/quest.js:15-28` | `sim/silly.gd:37` `sim/silly.gd:60` | same | test_chair_pays_the_sitter |
| Goose: three bribes, then its launcher | `server/quest.js:124` | `sim/silly.gd:123` | same | test_goose_ducks_toilet |
| Three rubber ducks: 100 each, 2000 for all | `server/quest.js:119` | `sim/silly.gd:141` | same | test_goose_ducks_toilet |
| Duck line says who and which | `client/hud.js:327-351` | `sim/silly.gd:141` `data/strings/ui.json` | fixed | test_parity_duck_says_who |
| Toilet: points, drop, sale, or somebody comes out | `server/quest.js:128` | `sim/silly.gd:154` | same | test_goose_ducks_toilet |
| Whoever comes out counts for the round | `server/quest.js:128-136` | `sim/rounds.gd:112` | fixed | test_parity_toilet_tenant_joins_the_queue |
| Dance for 4 s with the camera outside, anything useful ends it | `client/player.js:67-75` | `client/player.gd:154` `client/player.gd:160` | same | test_parity_emote_rules |
| Dev commands | `server/game.js:495` | `sim/dev_tools.gd` | on purpose | ARCHITECTURE; test_dev_tools |

## Maps, look, sound

| What | Browser | Godot | Status | Proof |
|---|---|---|---|---|
| Walls, floors, heights and paths of both maps | `shared/maps/` `shared/world.js` | `data/maps/` `world/map_grid.gd` | same | test_world_golden (sample points), test_preview_has_storeys |
| Things standing at new places, new upper floors, third map | - | `data/maps/` | on purpose | DESIGN:83; test_old_maps_change_only_there |
| Names over heads, medic sign, poses of teammates | `client/entities.js:213-411` | `client/entities/player_sign.gd` `client/entities/remote_player.gd` | same | read only, remote_player.gd partly |
| Art style | `client/` | `world/view/` `client/crowd/` | on purpose | DESIGN:92 |
| Every browser sound name has a sound or a replacement | `client/audio.js` | `data/sounds.json` | same | events.py (names only) |
| How it sounds: levels, music, room echo | `client/audio.js:256-496` | `client/audio.gd` | not judged | nobody listened |
