# Shaders

Darker at strength 0.6 is the default in the game, on the title screen and in the lobby. The menus grade the paper artwork and map postcards separately so the text and buttons stay clear.

Open **F2 → Shaders** to try Darker, Bright, Cold night, Sickly green, Old film or Comic ink. The dock leaves the scene visible even when the solo game is paused. Click a colour for its RGB controls. Exposure, contrast, saturation, fog density, lamp brightness, bloom and outlines multiply the values of the current look. Bloom follows the glow setting. Film grain and vignette are off by default. **Copy these values** puts the settings on the clipboard. **Back to default** restores Darker at 0.6.

Only the owner saves changes on this computer in `user://dev_look.json`. A zero written by an older build gives the new default. Choosing Bright now saves an explicit zero. A source run with `--dev` and no owner key previews changes for that session. Source tools and the owner can override the saved look at launch with `--look=dark|today|0.6`.

- **Numbers** are in `world/view/look.json`. The presets and saved settings live in `world/view/look.gd`. The `world_look` group refreshes the scene without loading it again.
- **Compare all six** with `tools/run.sh --dev --scenario=dev_shaders --map=classic --quality=high --res=1280x720 --port=8340`. Pictures land in `.shots/dev_get/`.
- **What reads `dark`**: `assets/shaders/world_light.gdshaderinc` (contrast, cold shadows, warm light), `world.gdshader` (wet floors, peeling walls, verdigris, tide mark), `prop.gdshader`, `crowd.gdshader` (hollow amber eyes, dead skin (only the runner's red stays, it is the mark of the class), leaning shoulder), `client/entities/char.gdshader`. Every sixth lamp stutters, not with reduced flashes. Screen space reflections only from quality high up.
- **Compare**: `tools/run.sh --dev --scenario=look_ab --map=resort --port=8271 --quality=high --res=1600x900`, pictures in `.shots/look_ab/`.
- **Cost** (resort, high, 1080p, 200 zombies, two runs each, other work on the machine): GPU 3.3 and 3.4 ms today, 3.8 and 3.9 ms dark. Frames per second the same within noise (109, 102 and 119, 103).
- **Open**: tuned in the lobby and the wave pool. The "WELCOME" letters stay bright, and zombie clothes have bright edges.
