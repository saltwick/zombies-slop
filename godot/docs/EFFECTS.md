# Effects in the browser game and Dead Silly

## Second comparison

[Watch the changes at normal speed, 42.43 s](../.shots/effects/reel2.mp4). Each link below opens the full comparison. The adjacent JPG has six samples from each game. Columns are browser, Godot at the start of this pass, Godot after. The first pass is archived below.

| Effect | What I saw against the browser |
|---|---|
| [Violet](../.shots/effects/pass2/gun_violet.mp4) | **Equal** for volume. A continuous curved mesh and elongated soft edges fill the old gaps. The browser has a hotter white core. The gun now leaves violet walkers and corpses. |
| [Overdraft](../.shots/effects/pass2/card_debt.mp4) | **Equal**. The owner's big wallet bobs and cries in view, even after the card effects have been idle. It sits above the three-card hand so the cards leave its face clear. |
| [Gary](../.shots/effects/pass2/card_gary.mp4) | **Equal**. Water stays connected through the turn, with a wider foamy tip. The old straight beam could miss the bent spray. |
| [Hole in a Can](../.shots/effects/pass2/gun_hole.mp4) | **Better**. Broad pink bands with dark gaps stay readable while the disc tilts and draws things in. |
| [B Gun](../.shots/effects/pass2/gun_bees.mp4) | **Equal**. Fewer bees, larger silhouettes. One soft amber veil follows each swarm and fades by the camera. |
| [Spit](../.shots/effects/pass2/spit.mp4) | **Better**. Larger lime projectile, crown and splash. The warning ends at the sim radius of 1.8 m. The splash expands to that same radius on impact. The smaller stain left behind is cosmetic. |
| [Grenade](../.shots/effects/pass2/boom_grenade.mp4), [slam](../.shots/effects/pass2/slam.mp4), [Landlord](../.shots/effects/pass2/card_rent.mp4) | **Better** for impact and aftermath. Chunks, heat and rings are distinct. The grey mass breaks up earlier, even at the Landlord's feet. The browser has a gentler initial blast. |
| [Boss death](../.shots/effects/pass2/death.mp4), [burst alone](../.shots/effects/pass2/boss_dies.mp4) | **Better**. The sinking body, rising mint particles, waves and visible gibs carry the action through to the scar. The browser holds its violet sphere longer. |
| [Sugar Crash](../.shots/effects/pass2/llama_dies.mp4) | **Better**. Striped sweets and scattered paper take the colours of the llama's coat. Less pink smoke hides them. The browser falls over first and bursts later. |
| [Goo, gibs and stains](../.shots/effects/pass2/blood.mp4) | **Equal** overall. Larger pink and lime bits and a pooled three-part splat make kills easy to spot. The browser's individual chunks stay visible longer. |
| [Melee](../.shots/effects/pass2/knife.mp4) | **Equal**, kept. The quick knife and drawn slash have a clear sweep. This compares the swing, with hit effects checked separately. |
| [Heart and shield](../.shots/effects/pass2/heart.mp4) | **Better**. A pink pulse follows the beat under the tethered heart. The shield tears open in arcs when it dies. The heart is on the left in Godot to clear the pistol. |
| [Scream and summons](../.shots/effects/pass2/scream.mp4), [rot](../.shots/effects/pass2/rot.mp4) | **Equal** overall. The hoop from the mouth strengthens the scream and second form change. The browser's runners stand out sooner. In Godot they climb up from below the floor. |
| [Pickup](../.shots/effects/pass2/rune.mp4), [shrine and souls](../.shots/effects/pass2/quest.mp4) | **Better**. Three inward rings catch the shoe. The return starts clear of the camera. The souls and wave make the handoff clear. |
| [Dial](../.shots/effects/pass2/dial.mp4), [portal](../.shots/effects/pass2/portal.mp4), [win](../.shots/effects/pass2/win.mp4) | **Equal** dial motion, **better** portal opening. Kept the turning dial, turquoise spiral and confetti. Browser win showed no comparable world effect with the HUD hidden, so that verdict is open. |
| [Door](../.shots/effects/pass2/door.mp4), [barricade](../.shots/effects/pass2/boards.mp4) | **Equal** door, **better** boards. Added wood fragments to the swing. The browser throws larger pieces. Loose and nailed boards read clearly without further changes. |

### Visibility checks

The following clips show Godot before, Godot now and the dark look with flashes disabled. Nine live targets stand two metres beyond the detonation. The test emits real visual events without killing the targets.

* [4 m](../.shots/effects/pass2/near.mp4), [8 m](../.shots/effects/pass2/middle.mp4), [15 m](../.shots/effects/pass2/far.mp4) and [three grenades at 8 m](../.shots/effects/pass2/three.mp4). The salvo is spaced 1.5 m and 0.18 s apart to avoid duplicate rejection. Around 0.3 s after a single blast the crowd is visible through the old solid area. All smoke layers leave the same pixels open. This adds some fine grain. A target directly behind the initial star or bright fire can still be hard to see for a few frames.
* [Spit at 15 m](../.shots/effects/pass2/distant.mp4). The glob reads against the wall in both looks. Flight and the red warning end together. The radius test checks both against the sim data.
* [Orange beside violet](../.shots/effects/pass2/burns.mp4) originally used a local cue. The [host](../.shots/late_fire/host.png) and [late guest](../.shots/late_fire/guest.png) now read the same fire colour from bit 15 of each zombie's status. The gun colour wins while both burns last. If ordinary fire lasts longer, the walker turns orange again. The snapshot and 20-float renderer row keep their size.

The jets use a shared mesh per material with a continuous core in the same draw as the spray. The veil is one quad per active swarm. Stains, rings, rubble, gibs and particles reuse the pools. Stars, glows, glare and blast lamps share a 0.34 s gate. Flashes off suppresses these and the flame lamp. Fire geometry and warning rings remain visible. The tests check the event budget, without certifying the brightness of every frame or unrelated spells.

### How to repeat the comparison

Use the `effects_ab` command at the end of this file with the clip stems above. Use a fresh output folder for each take. Split long lists into small groups. Stage `door` first to keep the doors closed until its cue. The long shots face past the drain. Both games ran locally at night. Captures were sampled at 30 fps, cropped equally and played at real speed. Repeated frames occur under load. The violet clip trims a 35-frame stall before the jet appears. Card draws, sweep direction, props, animations and crowd positions can differ.

Gary and the Landlord were filmed with the original deck, then checked separately with the new hand. The final Overdraft shot uses a real play with the new hand. For a visual replay independent of the new deck and its sacrifices, pass `--stage-cards --only=card_gary,card_debt,card_rent`. This sends client cues, so it leaves the crowd alive. The wallet also handles the separate teammate cue. Gary reads each visit's duration and elapsed time, including a longer upgraded sweep and a mid-sweep join. These cases have component tests.

The rig stages the quest and boss events, including a second-stage transition for `rot` and three runner spawns after the scream. It bypasses progression and uses the client effects directly for several cues. These are visual comparisons, with no claim about end-to-end quest play, summon AI or multiplayer delivery. [The dark pass](../.shots/effects/pass2/dark.jpg) uses `--look=dark --flashes=0`. Violet, the salvo and staged card effects were also checked with flashes disabled in the current look.

### Cost on high

Measured on an RTX 3070 with Forward+, 1920 × 1080, 200 zombies, seed 5, 12 s of `bench_effects --pairs`. The camera stays still and the benchmark switches the extra effects on and off every 1.5 s. Values are viewport GPU medians in milliseconds.

| Run | Off | On | Difference |
|---|---:|---:|---:|
| Before this pass | 3.744 | 3.669 | −0.075 |
| Now, first run | 3.342 | 3.548 | +0.206 |
| Now, second run | 3.319 | 3.540 | +0.221 |

A separate local variant froze 200 zombies and sent burning and ignite cues before sampling. With the added effects off, GPU medians were 3.235 ms before and 3.230 ms after. Median crowd CPU was 1.055 and 0.634 ms respectively. The paired effects cost in that run was +0.280 ms after the change. The machine was running other heavy jobs throughout. Even the negative baseline is a sign of noise. I see no evidence of an increase in crowd cost. Confidence is moderate for staying within +0.7 ms on this workload and low for any precise crowd delta. These tests exercise the shared pools heavily. They do not bound a close-up of simultaneous jets and swarms.

## First comparison archive

These tables describe the earlier pass and its 70 s `reel.mp4`. The second comparison above supersedes the matching entries and the earlier gaps in filming. The first clips are under `.shots/effects/` with the stem given in each row.

### The toolbox

`ctx.fx` (client/fx/fx.gd) is the only door. Behind it: `bolts.gd` (lightning, tracers, pillars), `blasts.gd` (stars and glows, lumps of fire that turn to smoke,
streaks, chunks, rings, scars, three lamps, the glare), `moments.gd` (nuke, power-ups, lever, arrivals, used-up guns, what still crackles). All pooled, one draw
call per kind, motion in the shader.

| Call | For |
|---|---|
| `explosion(p, r, colour, power, {soot, chunks, smoke})` | everything that goes bang. Star for two frames, fire to smoke, ring, chunks, sparks, light, soot |
| `lightning(a, b, colour, {width, branches, lead, hit})` | a bolt that forks, strikes again and crumbles. `hit` = light, sparks, ring and an electric scar where it lands |
| `crackle`, `cloud`, `scorch` | what is charged, a storm cloud, burnt floor |
| `ring`, `shockwave`, `hoop`, `implode`, `pull` | flat ring, thick ring, upright ring that flies, rings that run inwards |
| `flare`, `shine`, `glare`, `pillar`, `rise` | wink, light on the room, light on the whole picture, light out of the floor |
| `pop`, `dust`, `rubble`, `impact`, `trail` | small bang, dust, stones, bullet on a wall, tracer |

Rules inside the toolbox, so nobody has to remember them: light and glare at least 0.34 s apart (never more than three flashes a second); with "flashes" off there is no
star, no glare, no lamp, and bolts strike once; near the camera the fire is smaller; glows fade out at the floor; `fx_quality` thins every count.

### Deck of Bad Ideas

| Card | Browser | Godot before | Godot now | Verdict | Clip |
|---|---|---|---|---|---|
| Unpaid Power Bill | cyan bolts from the sky, light, sparks | two thin pale blue lines | storm clouds, forked yellow bolts, ring, scars that crackle, light on the court | **better** | card_bill |
| Welcome Mat | explosion | ring and a boot | explosion, pink rings, boot | **better** | card_mat |
| Dust Bunnies | explosion with bits | rings and haze | fire, fluff, chunks, soot | **better** | card_bunny |
| Parking Enforcement | clamps drop, sparks | props, little impact | the same props, sparks and dust when they bite | **better** (props) | card_clamp |
| Second Opinion (nurse) | green ring, sparks | a heart | heart, mint ring, sparks that climb | **equal** | card_nurse |
| Overdraft | big wallet in my face, coins | nothing for me | burst of coins and notes | **equal**, browser has the wallet | card_debt |
| Lamp Lady Mothilda | lightning into the lamp | one thin line | lightning, light, a pop for each moth | **better** | card_moth |
| Kettle Wyrm | flies, explodes, steam | small puff | fire trail, explosion, steam | **better** | card_kettle |
| Gary, Sky Manatee | bold water jet | a few puffs | solid jet with a beam inside, splash | **equal**, the jet thins out in mid-sweep | card_gary |
| The Landlord | flash, dust, light | ring | flash, dust wave, rubble, cracks | **better** | card_rent |

### Lightning and big moments

| Effect | Browser | Godot before | Godot now | Verdict | Clip |
|---|---|---|---|---|---|
| Lightning that jumps (spell, gun mods, storm) | thick violet zigzag, light | flat yellow zigzag, no light | white-hot bolts, forks, light, scars. Drawn by client/abilities/lightning.gd with its own pieces (spell agent) | **better** | chain |
| Power on | six bolts from the lever, sparks | nothing | bolts from the lever, light, sparks | **better** | poweron |
| Nuke | two rings through the map, light | gibs only | glare, rings, a pop for each zombie as the ring gets to it | **better** | nuke |
| Power-up | three rings, light | nothing | rings, light, sparks in its colour | **equal** | powerup |
| Teleport | pillar, ring, sparks | the body bounces, no light | pillar, ring, light on the floor; my own: ring from my feet | **better** | tp |
| Revived, back in the game | pillar | the body bounces | pillar in green | **better** | revived |
| Borrowed gun used up | gold sparks, light | sound only | gold burst, star, light | **equal**, browser has more sparks | gunbreak |

### Explosions

Before: one flat orange blob for every weapon. Now each has its colour, a star, fire that turns to smoke, ring, chunks, soot.

| Source | Verdict | Clip |
|---|---|---|
| Grenade | **better** | boom_grenade |
| Ray gun (green) | **better** | boom_raygun |
| Void staff (violet) | **better** | boom_voidstaff |
| Goose (cream, feathers) | **better** | boom_goose |
| Yeet (turquoise) | **better** | boom_yeet |
| Crossbow (light blue) | **better** | boom_crossbow |
| Seeker | **better** | boom_seeker |

### Guns

| Effect | Browser | Godot before | Godot now | Verdict | Clip |
|---|---|---|---|---|---|
| Muzzle: pistol, shotgun, rifle | long forward cone, light | tiny flash | star, tongue, light on the room, never missed by a short frame | **better** | gun_pistol, gun_shotgun, gun_ak |
| Ray gun, void staff | glowing bolt, trail | flat coloured square in the face (a bug) | bolt, trail, explosion | **better** | gun_raygun, gun_voidstaff |
| Violet flamethrower | full, soft jet | pale puffs | magenta and white jet that lights the room | **weaker** in volume | gun_violet |
| Fart Cannon | upright hoop, green cloud, light | cloud | two hoops, bigger cloud, light | **equal** | gun_gust |
| Ice Cold Take | rings, ice bits | crystals | crystals, ring, cold light, splinters | **better** | gun_freezer |
| Ego Deflator | rings, sparks | thin hoops | everything is sucked in, then a wink | **better** | gun_shrink |
| Hole in a Can | black ball, bold rings | disc, often seen edge on | disc leans to the viewer, rings run in, bang at the end | **equal**, browser's rings are bolder | gun_hole |
| B Gun | 84 bees, honey haze | 26 small bees | 56 bigger, brighter bees, gold burst | **equal**, browser has the haze | gun_bees |
| Goose Launcher | goose, explosion, feathers | goose, orange blob | goose, cream explosion, feathers | **better** | gun_goose |
| Tracers, bullet on a wall | line, sparks | thin line, grey puff | tapered tracer, wink, sparks, plaster | **better** | gun_ak |

### Creatures

| Effect | Browser | Godot before | Godot now | Verdict | Clip |
|---|---|---|---|---|---|
| Boss slam | ring on the floor, explosion | good warning, weak hit | same warning; explosion, rubble, dust | **better** | slam |
| Spit | small glob, small splash | glob, stain | glob, splash, ring, stain | **equal**, small in both | spit |
| Boss dies | violet explosion, gibs, smoke | not filmed | mint explosion, smoke, big scar | not side by side, looked at in Godot only | |
| Llama bursts | paper and sweets | not filmed | bang, sweets and paper in pink, cyan, purple | not side by side, looked at in Godot only | |
| Blood, gibs, stains | red | lime goo, pink bits (the style of this game) | unchanged | not filmed | |
| Knives, melee | arc | arc | unchanged | not filmed | |
| Heart, scream, rot, summons (boss) | client/boss/fx.js | bursts, rings | same places, new rings, light and lightning | not filmed | |

### Around the map

These call the toolbox, so rings, sparks, light and dust changed with it. Compared in the code, not filmed.

Doors and barricades (world/view/openings.gd) · shoes, souls, dial, portal, win (client/quest_fx.gd) · surfaces that catch fire, freeze or carry current
(client/surfaces.gd; live water and shocked zombies now crackle) · perk machines, bar, slot machine, box, sips · slide, wave, dance floor.

### Only in Dead Silly

Surfaces and their reactions, slide, wave, slot machine, board, steam, confetti. They have no browser twin.

**Spells** are not in this table: they are being made again from scratch, client/abilities/ keeps its own list. Films of the browser's powers for that work: `.shots/effects/browser_spells/`.

### First comparison timings

Measured with 200 zombies, `tests/scenarios/bench_effects.gd`, on a machine that was busy with other tests (one run says little).

| | Before | Now |
|---|---|---|
| Fight, high, GPU | 3.5 to 4.1 ms | 3.3 to 5.0 ms |
| Fight, medium, GPU | 2.14, 2.16 ms | 2.18, 2.10 ms |
| Effects on against off, high (ten explosions a second), GPU | +0.04 to 0.27 ms | +0.05 to 0.26 ms |
| Effects on against off, medium / low, GPU | | +0.04 / none measurable |
| CPU of the fx module | 0.024 ms | 0.058 ms |

Not measured again after the last three additions (hoops, 56 bees, used-up gun). They use pools that exist; a swarm is about 5,400 triangles.

## Film it again

`tools/run.sh --dev --scenario=effects_ab --only=card_bill,chain --out=<folder> [--flashes=0] [--look=dark]` writes numbered pictures. For the second pass use the stems in the links above. The short visual regression tests are `tools/test.sh fx_pieces`, `tools/test.sh fx_crowd` and `tools/test.sh toyclient_views`.
