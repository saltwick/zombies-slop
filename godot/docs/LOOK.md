# The darker look

Asked for by Sam on 2026-12-30, after the concept art in `docs/concept_dark/`. Nothing was modelled or painted again: it is one number, `dark` (0 today's look, 1 the darker one), read by the shaders, plus the sky, fog and lamps. Default is 0.

- **Pick it**: start with `--dev`, F2, page *Look*. Works in the menu and in a running game, is kept for the next start with `--dev`, and is each player's own. `--look=dark|today|0.6` wins over the saved choice.
- **Numbers**: `world/view/look.json`. Paint and wetness per texture layer, sky, fog, lamps, wet mirror. **Code**: `world/view/look.gd` (`WorldLook.choose`, group `world_look`).
- **What reads `dark`**: `assets/shaders/world_light.gdshaderinc` (contrast, cold shadows, warm light), `world.gdshader` (wet floors, peeling walls, verdigris, tide mark), `prop.gdshader`, `crowd.gdshader` (hollow amber eyes, dead skin (only the runner's red stays, it is the mark of the class), leaning shoulder), `client/entities/char.gdshader`. Every sixth lamp stutters, not with reduced flashes. Screen space reflections only from quality high up.
- **Compare**: `tools/run.sh --dev --scenario=look_ab --map=resort --port=8271 --quality=high --res=1600x900`, pictures in `.shots/look_ab/`.
- **Cost** (resort, high, 1080p, 200 zombies, two runs each, other work on the machine): GPU 3.3 and 3.4 ms today, 3.8 and 3.9 ms dark. Frames per second the same within noise (109, 102 and 119, 103).
- **Open**: tuned in the lobby and the wave pool. The "WELCOME" letters stay bright, and zombie clothes have bright edges.
