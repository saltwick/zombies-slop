# Maps: how to make one

A map is one JSON file, `data/maps/<id>.json`. Sim, client, bots and validator all read it; there is no hidden geometry elsewhere. Draw it as text (`tools/maps/src/<id>.map`), build, check, look:

```
python3 tools/maps/build.py example          # .map -> json, says which character is wrong and where
tools/maps/validate.sh classic big resort    # exit code 1 means a promise was broken
tools/maps/sight.sh                           # which rooms see each other -> data/sight.json. After every change of a map (under a minute)
tools/maps/door_views.sh classic             # check the rendered shell through every door, repeat for big and resort
tools/maps/preview.sh example --seed=7       # docs/maps/<id>.png, one picture per level. --ascii prints text
python3 tools/maps/build.py classic big resort
```
The three shipped maps are generated from `tools/maps/src/{classic,big,resort}.map`. Edit those sources. Rebuild, validate, regenerate sight and pictures, then check the doors on a display.

## First round

Eight player positions share a room with four repair windows. The rifle and shotgun cost 500 each. Every other shop, including grenade pegs and the tutor, goes beyond the starting room and out of purchase reach through walls. Two doors cost 750 each. Prices here are base prices, before any house rules.

| Map | First route | Second route | Return route |
|---|---|---|---|
| Gallows Court | Docks for revive, then Gravy Works or the tunnel beneath the yard | Gallows yard for health, with the ward to the east and library upstairs | Return through the crypt or down from the library gallery. The tunnel meets the crypt one floor below the yard. |
| Pier Pressure | Pier for revive and the stairs down to power | Claw arcade for the tutor, then carousel or circus | Return from the casino through the glass walk and Flea Circus, or circle the Wheel of Regret back to the pier through the power station. |
| Soggy Bottom Resort | Arcade for revive, then 750 to the Laundry stairs and 1,000 to the pumps | Wave Pool for the bridge, stage and kitchen | The lobby stairs sell a third door for 1,000 to the Mezzanine and Spa. Some games add a paid lift shaft to the pump room. |

Each cheap route has its own grenade peg and one altar. There is one further peg in the works, power station or ballroom. The six `altar_sites` rows are `[room, cell x, cell z, facing]`, with the two cheap routes first. Each row of `tools/maps/src/altars.json` deals one school per site. One early route gets fire, lightning or toon, the other ice, shield or holy. Each school appears once on each map. To move a stall edit its site. To change the shuffle edit the shared deals.

The opening check in `world/map_validator.gd` runs separately from the larger layout sample. It walks with all doors in their initial state, combining the variant groups that can alter the starting boundary. Each possible placement of each shop is checked against that whole room, including height. This conservative check can flag a shop in a mutually exclusive combination. Use the map tests to check actual door rays, collision, navigation and Blip.

## Door views

After importing, run `tools/maps/door_views.sh <map>` on a display. Allow about a minute. It starts three games in one process (seeds 1, 2 and 3). Use `--seeds=5,11,16` for other layouts, `PORT=8372` for a different port. The run opens every door in each rolled layout, including doors added by variants. Locked passages count as blockers. The default run fails if any base door was missing from all three games. F6 notes record the seed and picks.

The camera crosses each threshold in both directions, down the middle and 48 cm from either jamb, every 25 cm from a metre before the opening to a metre beyond it. At each step 22 rays sample the opaque static meshes with room culling off. The first front-facing triangle on each ray must belong to a chunk still visible with the game's room switching on. Teleport-only rooms (`apart`) live outside the walkable world and are excluded. Lighting, moving leaves and pixels between rays are outside this check. In thick passages the floor and both side walls must also be present with culling off. A gap there used to show the sea through a solid wall.

A failure prints the seed, door, eye and direction. Look in `.shots/door_views/` for the first bad view per door and the same view with all rooms on (`_all`). Check a real purchase and walk too when changing the doors.

## Surface survey

Run on a display from the Godot directory. The first run needs `uv` to get NumPy, Embree (`embreex`) and Pillow. The labels use DejaVu Sans Bold. The default seed is 5. A nonzero `--seed=N` rolls a different layout.

```
tools/maps/survey.sh classic                 # also big, resort, or all (one game at a time)
tools/maps/survey.sh all --seed=7
tools/maps/survey.sh shot resort 41,1.65,51,0,5 lobby
tools/maps/survey.sh recheck resort .shots/survey_before/resort   # the old cameras again, before | after, what got darker
tools/maps/survey.sh shot classic 41,1.65,57,-45,0 doorway --closed --seed=5
tools/test.sh survey
```

Look in `.shots/survey/<map>/` for numbered sheets, full 1280×720 pictures and `index.txt` / `index.json`. Each sheet has up to six 960×540 tiles in reading order. The level is the floor height in metres, including the actual step height on stairs. Copy a pose from the text index to `shot` with the same seed. Positions are eye coordinates, yaw and pitch are Godot degrees (zero faces −Z, positive yaw turns left, positive pitch looks up). Add `--closed` for SHUT tiles. Single pictures go in `shots/` and survive a new survey. Each survey rebuilds the map and replaces the previous survey for that map.

The scenario runs the game's WorldView and attractions at rest with power on, windows unboarded, no HUD, actors, fog or steam, and the dark look at 1.35× exposure. It tries a standing eye per 4 m square per room and level, stair centres and raised corners of tall halls. Mesh probes reject cramped eyes. Forty directions per eye include steep views of floors and ceilings. The planner samples the transformed triangles at two points per square metre on average, including decorative meshes without collision. It traces rays against the meshes and checks the room visibility switch, angle, distance (24 m or less), projected size and frustum margin. A separate pass with doors shut scores only the shut leaves within 10 m. Other surfaces count once, with doors open.

Coverage is the fraction of area samples seen by at least one candidate that the chosen pictures also see. Greedy selection adds the most new area, aiming for 86% (87% for shut leaves) or stopping below 9 m² of additional area (2 m² shut). A reverse pass drops redundant views. Gains use selection order, before grouping by room. Room totals use the surface's room where known, so looking into another room counts there. The indexes list the largest 4 m cubes of missed candidate-visible area and of area outside all candidates. The latter also includes buried and overlapping geometry. Culling warnings flag possible missing surfaces along clear rays with room switching disabled. Replay a listed pose with and without `--uncull` on `shot` to compare. Showing all rooms may also change lighting and reveal intentionally separate teleport destinations. A warning alone does not establish a hole.

This estimates visibility, not walkable reachability or a proof that every pixel is correct. Small props can fall between samples. The sky dome, glow sprites, glass overlays, particles and shader motion are outside the estimate. Water is treated as a surface, so submerged bottoms can be obscured. Screenshots retain the actual shaders, including time-dependent reflections. Use the door crossing test too when changing openings.

The whole round (pictures, cheap reviewers, what counts as a fault, repairs, proof) is the project skill `.agents/skills/map-review/`, for Claude Code, Codex and Antigravity.

## Space
Cells of 2 m, `x` to the right, `z` down the page, heights in metres. A cell holds zero or more **spans**: an open space with a floor and a ceiling. A room makes one span per cell it covers, so a room at `h` 4 over a room at `h` 0 gives two storeys. The lower one automatically ends 0.3 m below the upper floor. Everything not covered by a room is solid rock.

People: radius 0.4, 1.8 m tall, step 0.6 m, jump about 1.1 m, Blip 14 m. Zombies walk steps and stairs, climb any open ledge (slowly) and drop anywhere. They do not cross rails. Give a stair or ramp at least 1 cell per metre of height. Upper floors need `h` at least 2.8 over the floor below.

**Thin walls.** Where two *different* rooms touch, a 0.3 m wall appears by itself. The room field `edge` changes that: `"rail"` (1 m high: stops walking and low shots, people jump it) for bridges and balconies, `"open"` for none. Rows in `edges`, `doors` and `windows` win over both. Rooms with a solid cell between them get a thick wall and need nothing.

## Fields
Cells: `x0 z0 x1 z1` are inclusive, `cx cz` or `x z` is one cell, `at: [x, y, z]` is metres. On maps with storeys say which one with `room` or `y`. `line: [x0, z0, x1, z1]` is a straight line of *grid corners*, so x=6 is the edge between cells 5 and 6.

| Field | Rows |
|---|---|
| `id name size` | `size: [cells x, cells z]`, at least as big as the picture. The rest is rock |
| `cast` | whose zombies walk here: `resort`, `town` or `pier` (bodies `client/crowd/baked/<kind>_<cast>.res`). Missing or unknown = resort |
| `rooms` | id -> `{name, theme (look), zone (sound and music), h, ceil, sky, rects: [[x0,z0,x1,z1]], edge, access, passage, dead_end, apart, oval}`. `sky`: no ceiling, you can shoot over the outer walls. `passage`: no training loop expected. `dead_end`: one exit is intended. `apart`: only reached by teleport (arena, machine room). `oval {cx,cz,rx,rz}` clips the rects |
| `plats` | raised floor `{x0,z0,x1,z1,h,room}` (absolute height) |
| `ramps` | `{x0,z0,x1,z1,room, dir: 1 +x, 2 -x, 3 +z, 4 -z (uphill), lo, hi, stairs: true}` |
| `props` | one-cell blocks you can stand on `{x,z,h,kind,room}` |
| `pillars`, `holes` | cells turned back into rock (`x,z` or a rectangle) |
| `doors` | `{id,a,b,cost,label, line, h: 2.8}` thin, or `{..., x0,z0,x1,z1}` a filled gap through a thick wall. `open: true` starts open |
| `edges` | `{line, kind: wall, rail, open; y, h}`. `open` with `h` is an arch. A rail with `shots_pass: true` stops bodies and lets shots through |
| `windows` | `{id, x, z, dx, dz, room, y}`: the cell *outside* and the direction into the room. Works in rock and between two open cells |
| `blockers` | shut until `grid.set_open(id)`: `{id, look, line or x0.., room}` |
| `links` | extra ways `{kind: ladder, vault, pipe, slide, drop, from, to (metres), secs, both, who: all, zombies, players, needs: door id, cost}` |
| `slides` | closed water slides, see below: `{id, r, from, head, path, posts, jam, waxed, look}` |
| `colliders` | `{at, h, r}` cylinder or `{at, h, size: [x, z], yaw (degrees)}` box, plus `look`, `id` (removable), `shots_pass` |
| `waters` | `{id, x0.., level}` water surface height, or `deep` above the floor |
| `items` | `{id, kind, cx, cz, fx, fz, room, ...}`. It hangs on the wall behind it and faces `fx,fz`. Free standing: `at` + `yaw`. `off: true` hides it, `blip: true` says it is meant for Blip only |
| `spawns` | `players` (8), `ground [{x,z,room, only: ["hound"], weight: 2}]` (last two optional), `arena`, `forge`, `boss`. Points are `[cx, cz]` or `[cx, cz, y]` |
| `quest` | `runes`, `ducks` `{id,cx,cz,dy}`, `clues {id,room,cx,cz,y,fx,fz}`, anything else is passed on as it is |
| `schools` | `offered` ids and `spots` (altar item ids). Every offered school needs an altar in every layout |
| `surfaces` | patches from the start `{kind: ice, water, fire, holy.., cx, cz or at, r}` |
| `lights`, `decor` | looks only. `lights {at, color, energy, range, room, power, lamp}`, `decor {kind, at, yaw, scale}` |
| rooms: `sees` | list of rooms that stay visible from this one although the sight rays miss them (down a stairwell) |
| `start_boxes`, `arena {room,z0,cx,cz,rx,rz}`, `menu_cam`, `hints`, `fog {density,color}`, `sky`, `flags` | |
| `loose_ceilings` | browser maps only: ceilings never stop you sideways, no automatic walls. Do not use |

A grenade peg uses `{"id":"frags_docks","kind":"grenades","cx":3,"cz":22,"fx":1,"fz":0,"room":"docks"}`. Use a free wall like a gun peg, outside the starting room. The coordinates are an example. Omit `weapon` and `cost`. The price and pouch size come from `data/combat.json` under `grenade` (250 points for 4).

Item kinds: `grenades wallbuy {weapon,cost} perk {perk} altar {school} tutor bench machine power box portal exit goose shrine dial {dial} chair toilet case {crate} banana bar {top, back} slots surge {surge, zone, feed} pump {pump}`.
`bar` stands in front of a counter: `at` = where one leans on it, `top` = height of the counter, `back` = metres from there to the turntable. `slots` hangs on the wall like a perk stall and wants a few metres of free floor in front for its jackpot.

### A water slide
```json
"slides": [{"id": "big_slide", "r": 1.3, "from": [17, 8, 20.6], "head": 270, "jam": "slide_jam",
	"path": [{"len": 1.2, "drop": 0.06}, {"turn": 90, "r": 3.4, "drop": 0.28}, {"len": 8.15, "drop": 0.45}, {"turn": 685, "r": 3.6, "drop": 6.36}],
	"posts": [[18.0, 4, 17.0]]}]
```
`from` = lowest point of the entry in metres, `r` = radius inside, `head` = where it goes in degrees (0 = +x, 90 = +z). `path`: straight pieces (`len`) and bends (`turn` in degrees, + = clockwise seen from above, `r`) with the metres each one drops. More than a full turn is a corkscrew and gets a mast; leave 3 m of drop per turn. `posts`: feet of the supports. `jam`: id of a blocker that closes it for everybody. `waxed`: faster. `look`: colours and rhythm, defaults in `data/slides.json`.
`world/slide_path.gd` makes the curve, `world/slide_build.gd` its bodies and the two links (kind `slide`, down for all, up for zombies), `world/view/slide_mesh.gd` the picture. Walls it goes through are opened by `world/view/slide_holes.gd`: keep doors and signs 0.4 m away. Lamps hang without looking: move them with `lights` rows. The entry needs an open edge and a flat place in front, the exit free ground for 3 m. The sign is the text `slide_sign_<id>` in `data/strings/slides.json`.

### Things that move people
```json
"springboards": [{"id": "diving_board", "room": "board", "x0": 16, "z0": 4, "x1": 17, "z1": 4, "dir": 1}],
"currents": [{"id": "lazy_river", "waters": ["river_n", "river_e"], "path": [[8, 8], [22, 8], [22, 34]], "loop": false, "speed": 1.3, "width": 4}],
"items": [{"id": "wave", "kind": "surge", "surge": "wave", "feed": "pump_blue", "zone": {"room": "hall", "x0": 13, "z0": 2, "x1": 28, "z1": 18, "dir": 3}, "room": "gal_w", "cx": 13, "cz": 4, "fx": 1, "fz": 0},
	{"id": "pump_blue", "kind": "pump", "pump": "blue", "at": [32.5, -4, 47], "yaw": 90, "room": "pump"}]
```
- `springboards`: `dir` from the fixed end to the tip (1 +x, 2 -x, 3 +z, 4 -z). It lies on an ordinary room of its own with `edge: open`; `"no_climb": true` there keeps zombies from climbing up its sides. Check the landing in every layout: water, dry tiles and ice are all fine, a wall is not.
- `currents`: `waters` = rows of `waters` that flow, `path` = middle line in metres, downstream, `loop` closes it, `width` = metres from bank to bank, `floats` = things that drift along. 1 to 1.5 m/s is a drift, above 2 zombies arrive late.
- `surge` clears a whole room. `surge` = row in `data/surges.json` (shape `wave` or `cloud`), `zone` = cells it fills, `dir` = where a wave runs (1 +x, 2 -x, 3 +z, 4 -z), `feed` = id of the pump it waits for (leave it out and power is enough). Zone rules: `core/surge_zone.gd`. Put the button outside the zone or above the crest. It has no body of its own, unlike a `pump`: give it a thin row in `colliders`.
- `pump` = row in `data/pumps.json`, started once per game.
- An edge with `"look": "glass"` is a pane from floor to ceiling. A room with `"no_floor": true` in `world/view/rooms.json` draws no floor, for one that something else draws, like the board.

## Layouts
`variants` is a list of groups; every run takes one option of each. `do` is a list of edits to this very file, so whatever you can write in a map you can vary.

```json
{"id": "bridge", "name": "The bridge", "options": [
	{"id": "whole", "w": 2},
	{"id": "broken", "w": 1, "say": "The bridge is out.", "needs": ["pool.flooded"], "not": ["power.tower"],
	 "flags": {"bridge_out": true}, "do": [{"op": "block", "id": "gap", "room": "bridge", "x0": 7, "z0": 3, "x1": 8, "z1": 4}]}]}
```
| Edit | Does |
|---|---|
| `{"op":"add","to":"colliders","rows":[..]}` | adds rows to any list (`quest.runes` works) |
| `{"op":"set","in":"items","id":"power","v":{..}}` | changes fields of a row or room; without `id` the table itself (`fog`, `hints`) |
| `{"op":"drop","from":"edges","id":".."}` | removes a row |
| `{"op":"block", id, line or cells}` / `{"op":"unblock", id}` | closes or frees a way |
| `{"op":"door","id":"d_x", open / cost / mul / locked, look}` | `locked` takes it off the market |

`say` is told to the players. `w` is the weight. **House rules** (`data/house_rules.json`) are the same thing for every map, plus `effects` for all players (source `house:<id>`). A map limits them with `house_rules: {count: [min, max], pool: [ids]}`. Flags end up in `grid.flags`: `*_mul` multiply, `*_add` add, others overwrite. In use: `power_on fog boxes_mul box_move_mul gravity_mul price_mul income_mul hounds_mul hound_pay_mul blackout light_mul`.

Test a combination: `Layout.roll(map, seed, {"bridge": "broken", "rules": ["fog"]}).apply(grid)`.

**The luggage case**: one `case {crate: "stash"}` per map and a variant group `luggage` with three or four places for it. A corner people pass, 3.5 m or more from any door, not on a training loop, and never a sign, light or marker. The validator checks that it can be reached, not that it stands well: look at it with `tools/run.sh --dev --scenario=crate_open --map=<map> --spot=<place> --only=where`.

## What the validator insists on
Errors: power, a box, a machine, every offered altar, tutor, bench, perks, grenades and wall guns reachable on foot with all doors bought; no needed thing only by Blip; a place to stand before every item, no two in one spot; quest spots on foot or by Blip; nobody can get trapped; every room has two separate exits (or `dead_end`); every window and ground spawn leads to the players; no option that can never be rolled.
Warnings: no training loop of 25 m, dead end over 12 m, more than two windows in a quarter of the view, places no zombie reaches. Also: every step of the flow field is free for a body, nothing you press F on hangs in a door or window, a machine that moves in a layout blocks no way. Up to 2,000 layouts are all tried. Above that the validator covers every combination of groups affecting geometry, every pair of options and a sample of other rolls.
It cannot see fun: walk the map. A room flag `blip: true` says only a Blip goes there.

**Solid things.** `data/bodies.json` gives machines, stalls, altars, benches, the lever, the tutor, the shrine, the goose and crates a body, on every map. Nobody can stand on top. A claw machine's body is the block `body:<id>` and is only there while the machine is (`grid.show_boxes`). `"bodies": false` in a map leaves them all out.

**Access.** A room defaults to its own paid area. Set `access` to the main room id on each part of a free loop, such as the Ballroom Balcony or the Shark Walk. Frame level crossings between main rooms with an arch. The Draughty Tunnel stays with the Crypt because the Docks gate already pays for that corridor. Shark Walk stays with the Flea Circus because the Casino gate controls its far end. The validator checks adjacent spans on every storey for an open route around a door, a hop or drop into another area, a low rail on level floor or an unframed opening. It also checks links between areas. Use the movement tests for angled jumps and Blips.

**Rails** between two areas with their own door need `"h": 2.2` or a wall: 1 m is a hop.

Tools that play or measure (`<map> [--group=option]`), all for one map in under a minute:

| Tool | Says |
|---|---|
| `godot --headless --path . res://tools/maps/playtest.tscn -- <map> --seed=3 --rounds=12 --bots=4` | bots play it: stuck zombies, doors per round, kills per area, downs. `--mortal --poor --open --from=20` |
| `python3 tools/maps/heat.py <map> out.png` | heat maps of all those games, one row per storey |
| `godot --headless --path . -s tools/maps/probe.gd -- <map> --seeds=1,2` | seconds from every way in to every area, how fast high spots are answered |
| `godot --headless --path . res://tools/maps/leaks.tscn -- <map>` | ways past shut doors: over a rail or with a Blip |

## Worked example
`tools/maps/src/example.map` (shortened, open it for the header): a hall under a bridge, a store room behind a thin wall, stairs to a tower, a ladder to a loft.

```
=== floor 0            === marks 0            === floor 1            === marks 1
################       ################       ################       ################
#SSSSHHHHHHHHHH#       #..B........W..#       #UUUU#######TTT#       #...........P..#
#SSSSHHHHHHHHHH#       #..........@@..#       #UUUU#######TTT#       #...........u..#
#SSSSHHHHHHHHHH#       #...........t..w       #UUUUbbbbbbbTTT#       w...oo.....pp..#
#SSSSHHHHHHHHHH#       #M.............#       #UUUUbbbbbbbTTT#       #...oo.....pp..#
#SSSSHHHHHHHHHH#       #...dd........j#       #UUUU#######TTT#       #..............#
#SSSSHHHHHHHHHH#       #...dd..g......#       #UUUU#######TTT#       #..............#
#SSSSHHHHHHHHHH#       #..............#       #UUUU#######TTT#       #..............#
#SSSSHHHHHHHHHH#       #.n.....////.A.#       #UUUU#######TTT#       #..............#
################       ######w#########       ################       ################
```
- Letters come from `legend` (`"S": "store"`), marks from `marks`: `"d": {"to": "doors", "id": "d_store", "cost": 750}`.
- `doors` and `edges`: mark the cells on *both* sides, the line runs between them. `o` and `p` open the bridge's rail where it meets the loft and the tower.
- `ramps plats waters blockers holes`: all cells of one character are one rectangle. A second ramp needs a second character.
- `items`: the wall behind is found by itself; in a corner say `"face": "s"`. Several cells with one mark get ids `x0, x1, ...`.
- `windows` go in the solid cell, facing the one room next to it.
- A line between two pictures (stairs in the hall, tower above) cannot be marked: write it in the header, `"edges": [{"kind": "open", "line": [12, 8, 12, 9], "y": 4}]`.
