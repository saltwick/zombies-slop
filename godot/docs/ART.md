# Art direction

**One sentence:** a hand painted toy box left out in a haunted night. Chunky, colourful, a bit wrong, and full of small jokes when you look closely.

Keep from the browser game: low poly silhouettes, big angry eyebrows, uniforms and hats on zombies, fat outlined-looking guns, warm lamps against indigo night, wood and stone you can read from across the room.
Add: bevels on every hard edge, trims and skirting where surfaces meet, stickers, posters, bolts, stitches, dents, moss, puddles, cables, bunting. Three scales of detail: silhouette (10 m), medium shapes (3 m), surface marks (1 m). Do not add noise; add things.

**Materials**: one shared stylised shader family (`assets/shaders/`): albedo texture or vertex colour, hand painted gradient (darker to the floor), soft rim, 2 tone light ramp that still takes shadows, optional emission. Tileable painted textures 1024 px, limited palette, brush strokes visible, no photo textures. Models use vertex colours or one 256-1024 px palette/atlas per kit so they batch.
**Light**: indigo ambient, warm practical lamps, one accent colour per area, visible glow on neon only. Fog has colour. Night must still be readable: a zombie at 25 m stands out from its background on Medium.
**Reserved**: red-orange = hurts you, yellow = jump it, cyan = ice/help, magenta-violet = magic, tier colours (grey, green, blue, purple, orange-red, animated yellow) = tier only.
**Budgets**: zombie 5-7k tris near, 1.8k mid, 500 far. Player 8k. Boss 25k. First person gun 6-12k. Prop 100-1500. Wall/floor module 20-300. One material per prop where possible.
**Characters**: proportions 4.5 heads, large hands and heads, readable at a glance by silhouette and colour: walker slouches, runner leans, brute is a fridge, spitter has a belly and a hose neck, hound is a wrong poodle, dummy is proud and lost. Clip names: idle walk run attack hit death climb stun flat (flattened) fall.

## Spells: how they are painted

Everything is in `client/abilities/`: a file per school decides when, these decide what it looks like. Clips: `.shots/spells/`.

- **vfx.gd** is the shared toolbox: one MultiMesh for soft bits (flame, smoke, sparks, stars), one for solid chips, one for stains on floor and wall, a few lamps. `explode`, `smoke`, `dust`, `mark`, `lamp` all scale with a radius, call `whose(mine)` first: what friends do is drawn thinner and dimmer. `material(shader, order)` gives a paint with clock, noise and the light of the world.
- **looks.gd**: streams from the hand (`jet`), bolts, pillars, swirls, orbs. **props.gd**: solid things (anvil, piano, halo) with an ink line.
- **fire_lines.gd**: the wall of fire. Tongues stand close enough to overlap, away from the surface they burn on and bent upwards; `fire_soot` paints embers and soot on whatever solid the depth buffer shows. The soot stays seven seconds longer than the fire.
- **ride.gd** and **frost_breath.gd** share one stream: held for half a second the breath hands it over to the ribbon, it never stops.
- Rules: volume before lines, at most three flashes a second, never a veil over a zombie for longer than a moment (my own ward is at most a third covered), no plain colour over a whole zombie (burning = soot with glowing cracks, iced = ice with a rim). Hand poses, gadgets and auras are rows of `data/spell_feel.json`.
- A new single mesh in a pool is warmed up by itself on the loading page (`client/game_load.gd`, `_warm_spells`); a new prop needs a place in the list there.

## Rooms: what makes each one its own

`world/view/themes.json` is the look of a theme, `world/view/rooms.json` the look of one room on one map: colours, light, lettering and the **one big thing you can shout in voice chat**. Its fields replace those of the theme (`like` borrows the colours of another room, `bare` drops the theme's set pieces, `swap` gives map furniture another model, `any` holds for all maps). Fields of a `sets` entry: `WorldSetPieces._sets`.

- **Landmarks and cover** are built by `tools/blender/kit_landmarks.py` (`tools/blender/kit.sh landmarks`). Cover in a map is an invisible collider plus a `decor` row with the model at true scale, or a `prop` block with a `swap`. Centre a collider on a cell: across a cell border it blocks two and the validator complains.
- **classic and big get no new solids**: their grid must match the browser game. Only things on walls, overhead, or flat on the floor.
- **Lettering**: words of `rooms.json` and the room names over the doors are letters of `letters.glb` stamped into the static mesh, no draw call. Label3D only for what changes (prices). Floor paint needs `tall: 2.4`, it is read from far off.
- **Bodies stand out** by `figure_light` in `world_light.gdshaderinc`: from 5 m on the outline gets wider and stronger, in a colour the room does not have (`WorldView._rim_of`: warm before cold walls and at night, pale blue before warm walls; `rim` overrides it). Same on every quality level.
- **Enemies belong to their map** (`cast` in the map file, `tools/blender/chars_cast.py`): clothes and props change, class, face, height and silhouette do not. Each class keeps its mark everywhere: brute = size, spitter = glowing green belly, runner = red skin and tongue. In the crowd the outline takes on the colour it runs around, so this still reads at 20 m. Compare with `tools/run.sh --dev --scenario=enemies_maps --map=big [--look=dark]`.
- **A hit** lights the edge and lifts the colours of the body for a tenth of a second. Whole bodies in one colour are kept for a status.
- **The arena** is dark and cool, he is lit warm from behind with a haze card behind him. Red on the floor = leave, yellow = jump. Nothing else there may be red.

Look at it: `env_tour --views=x,y,z/x,y,z+..` (places by hand), `--scenario=art_fight` (real crowd at 8, 14 and 20 m, then all hit; `--old` shows the look before this pass), `--view=art_cost --maps=..` through `tests/env_view.tscn` (what `rooms.json` costs per room). Compare costs only this way: the graphics card changes its clock by a factor of three, two separate runs differ by more than any room. The glow of a set piece casts no shadow; `"baked": true` keeps it out of the real lamps, use it where a room gets more than two.
