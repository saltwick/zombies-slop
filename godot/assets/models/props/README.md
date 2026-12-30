# Boardwalk props

Load the PackedScene at `Data.t("assets")["props"][id]`. Every GLB uses metres, +Y up, +Z front and a floor origin. For wall decor, the origin is at the bottom of the panel. Set yaw from the facing vector with `atan2(fx, fz)`. Coordinates below are model-local (X, Y, Z). Left and right refer to the view from in front of the model.

Each scene has a `body` and, where listed, separately pivoted sibling meshes. Cache the named nodes and their initial transforms after instantiation. Rotations below are in radians, relative to those transforms. The client drives motion, inserts weapon models and labels, and changes powered state. The map supplies collision. No scripts, physics, lights or gameplay state are embedded.

* `paint` uses COLOR_0 for the palette and baked vertical shading. Keep the linear vertex color when batching.
* `glow` is a separate emissive surface. Match by resource name, since surface order varies. Use a per-instance override to dim unpowered props.
* `glass` uses alpha blending for capsule windows, the emergency case and puddles. Keep it outside opaque batches.
* The import metadata binds `props_import.gd` to preserve vertex albedo on every surface in Godot 4.7.

## Claw Machine

`box` is 2.28 m across the wing tips, 1.72 m at the base and 2.6 m high. The empty `box_spot` has the same origin. Hide the marker while occupied.

| State | Suggested motion |
|---|---|
| Idle | Keep legs tucked. Ease `claw` at (0, 1.87, 0) across ±0.38 X. The eyes look worried at rest. |
| Roll | Sweep the claw over ±0.49 X and dip it up to 0.33 m. Cycle centred weapon previews at `prize` (0, 1.2, 0.12). A weapon pointing down −Z turns sideways with yaw π/2. Fit to 1.26 m across and 0.45 m high. |
| Ready | Park the claw high. Move `prize` out by +0.53 Z to present the gun at 1.2 m. Ease the prize back before hiding it. |
| Leaving | Rotate `browL` by −0.75 Z and `browR` by +0.75 Z at (±0.15, 2.327, 0.55). Raise the scene by 0.54 m while lowering `legL` and `legR` by 0.59 m from (±0.485, 0.75, 0). Swing them out of phase by ±0.36 X. Move the root along the departure path and show `box_spot`. |

## Upgrades, snacks and tricks

| Key | Child pivots and suggested motion |
|---|---|
| `machine` | The Gun Wash has `brushL` and `brushR` at (±0.629, 1.17, 0.249). Spin around Y in opposite directions. Put the gun along Z on `tray` (0, 0.699, 0.557) at local (0, 0.29, 0.19), then retract 0.42 m and return. Bob `foam` (0, 1.62, 0.162) by 0.09 Y. Squash `bell` (0, 2.124, 0) in Y on completion. |
| `bench` | The vise and oil can flank the clear work area at (0, 1.04, 0.12). |
| `power` | Rotate `lever` (0, 0.92, 0.468) from 0.22 to 2.79 X. Spin `wheel` (0, 1.987, 0) about Z. Bounce `hamster` (0, 1.569, 0.073) independently by 0.025 Y. |
| `perk_<id>` | All nine stalls have `tap` (−0.175, 1.338, 0.157) to pull by −0.4 X and `topper` (0, 1.695, 0) to wobble by ±0.08 Z. IDs are `jug speed dtap revive stam mana bounce magnet luck`. |
| `altar_fire` | Pulse `flame` (0, 1.22, 0) in Y by 10%. |
| `altar_ice` | Pull either `handleL` or `handleR` (±0.304, 1.119, 0.486) forward by 0.64 X. |
| `altar_lightning` | Bounce `spark` (0, 1.872, 0) up by 0.07 m. |
| `altar_holy` | Tilt `mic` (0, 1.357, 0.265) by ±0.16 Z. |
| `altar_toon` | Wave `handL` and `handR` (±0.97, 1.39, 0.061) about Z. |
| `altar_shield` | Rock `lid` (0, 1.72, 0.261) by ±0.17 Z. |
| `altar_tutor`, `tutor` | Swing the teacher's `pointer` (0.754, 1.097, 0.229) about Z. |

## Quest, rewards and fixtures

| Key | Placement or motion |
|---|---|
| `portal`, `exit` | Spin `whirl` (0, 1.588, 0) around Z. Fit the client effect behind the vanes at Z −0.08, radius 1.25 m. |
| `shrine` | The Big Drain takes five flip-flops around a 0.56 m radius at Y 1.28. Set `gauge` (−0.402, 0.523, 0.647) scale.x to the fraction filled. Hide at zero. |
| `rune`, `flipflop` | Both keys load the same lost flip-flop. Float and yaw the whole scene. |
| `dial` | Turn `dial` (0, 0.794, 0) about Z. Attach a `dial_<symbol>` insert at local (0, −0.39, 0.28). Use `eye duck crown rat hand moon` in quest order. Reuse inserts as matching wall clues. |
| `wallbuy` | Mount the weapon across the pegs at (0, 0.61, 0.21). Put a label over the strip at (0, 0.171, 0.2). |
| `case_knife`, `case_glove` | Not in the game since 2026-12-30, kept. Rattle the dispenser, slide drawer `lid` (0, 0.472, 0.334) by +0.39 Z, then move `capsule` (0, 0.556, 0.388) by +0.53 Z and pop it up by 0.8 Y. Hide it when showing the reward. |
| `case_stash` | The weapon case. Swing `lid` back by −1.85 X; `world/view/case_view.gd` hangs the item 0.95 m up. |
| `case_drop` | Open the Soggy Parcel with −1.32 X on `lid` (0, 0.284, −0.241). |
| `banana` | Pull `banana` (0, 0.317, 0.286) through the glass by +0.32 Z on collection. |
| `pickup_<id>` | Keep the ring on the ground. Bob `drop` (0, 0.49, 0) ±0.07 Y and rotate about Y. IDs are `maxammo insta double nuke carpenter zoomies firesale crate gum banana`. |
| `chair`, `goose_stand`, `toilet` | Seat height 0.60 m. Place the separate goose character at Y 0.91 on the stand. Shrink `flush` (0, 0.697, 0.17) on X and Z over 0.6 s. |
| `slot_machine` | Pull `lever` (0.703, 1.014, 0) forward by 1.12 X, then spring back. |

## Scenery by placement key

| Area | Models |
|---|---|
| Tavern | `table stool bar bottle bottles keg piano` |
| Court | `bench_park fountain statue lamp lamp_post cart` |
| Plant room and ward | `vat valve conveyor bed trolley surgery curtain washer drum` |
| Library | `bookshelf stack globe ladder` |
| Pier | `crate barrel barrels net boat buoy rope bollard` |
| Crypt and fair | `coffin candles urn duck duck_stall balloon_cart bumper_car chips` |
| Pool | `lounger parasol palm palm_small pool_float pool_duck noodles diving_board lifeguard_chair slide_tower slide_straight slide_curve slide_exit` |
| Hotel | `tiki_bar suitcase luggage_cart reception_desk slot_machine game wedding_arch pew buffet hob freezer_door boiler pipe pipe_elbow towels vending` |
| Routes | `barricade_small barricade_medium barricade_large rubble_small rubble_medium rubble_large bridge_end_left bridge_end_right` |
| Signs and damp floors | `sign_left sign_right sign_up neon_frame neon_tall puddle puddle_long puddle_slime` |

The two old maps use `game` for arcade cabinets, `stack` for short shelves, `hob` for ranges and `chips` for casino tables. Stack two crates at Y 0 and 1.4 for the 2.8 m blocker. The booth and statue may overhang their bases. Measure clearance against each scene's mesh bounds.

Slide paths run downhill toward +Z. The tower deck is at 3.2 m. Align the **inside floor** of the trough at each joint. The cross section is 1.78 m wide at its outer lips. Rotate the next piece by +π/2 Y after the bend.

| Section | Start (X, Y, Z) | End (X, Y, Z) |
|---|---|---|
| `slide_straight` | (0, 1.141, −2) | (0, 0.141, 2) |
| `slide_curve` | (−1, 0.891, −1) | (1, 0.141, 1) |
| `slide_exit` | (0, 0.409, −1) | (0, 0.141, 1) |

## Regeneration and checks

Run from the Godot project root. The Blender build refreshes only the props section of the asset registry. Append `-- claw shop perks schools toys town pier pool resort blocks` with just the desired batches for a partial rebuild.

```sh
blender -b -t 4 --factory-startup --python-exit-code 1 -P tools/blender/props.py
tools/blender/props_import.sh
tools/blender/props_sheets.sh
DISPLAY=:0 godot --path . --script tools/blender/props_review.gd
```

The locked import step installs the per-file import hook and runs the Godot scene, floor, color, emission and triangle checks. The generated `.shots/props/metrics.json` maps each model to [triangles, width, height, depth]. The Blender sheets fit each asset to its own cell. The Godot night sheet instead uses the projected size at 20 m for a 1080p camera with 75° vertical FOV. Both are studio tests. Actual game visibility depends on map lighting, fog and occlusion.
