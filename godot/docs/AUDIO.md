# Dead Silly audio

## Playing and tuning

The game loads `client/audio.gd` through ClientModules. It registers itself on the supplied Ctx, reads `data/sounds.json` and subscribes to events. A normal headless run creates no players and opens no sound assets. Two test scenarios opt into the dummy mixer.

```gdscript
ctx.sound("headshot")
ctx.sound("pistol", {"pos": muzzle, "vol": 0.55, "rate": 1.08})
var h: int = ctx.audio.loop("surface_fire", {"pos": point})
ctx.audio.move(h, new_point)
ctx.audio.stop(h, true)
```

`vol` and `rate` are linear multipliers. `bus` overrides the default route. Omit `pos` for local audio. A returned zero means the trigger was culled, muted or missing. Loop keys have `loop: true` in the catalogue. A handle is specific to one playback, even when the player node is reused. A missing key or file warns once and stays silent.

For the **persistent menu UI**, create a second instance from the UI root's ready method. The normal game module only lives while a game scene exists. The menu instance watches App state, fades away during a game and recovers the Ui sound hook on return.

```gdscript
var music := preload("res://client/audio.gd").new()
add_child(music)
music.setup_menu()
```

The catalogue has 396 primary cue names and compatibility aliases. Every variant is listed explicitly. Volume is in dB, pitch is a ratio range, distance is in metres, and cooldown is in milliseconds. Aliases share the primary cue's variation history and limits. Edit the catalogue for tuning. Keep durable defaults in `tools/audio/bank.py` and the individual renderers, since baking replaces generated rows.

* Fire locally by weapon ID. Remote shots arrive through `fire`. Reload animation markers use `gun_<cue>` and select the held weapon's class. Generic reload starts the handling layer. The viewmodel decides when the magazine, shell, bolt and pump actually move.
* Local footsteps accept `material` or use the floor zone and water/ice state. Seven surfaces have five variants each. A runner behind the listener uses the high runner voice. Initial crowd voices are limited by proximity, and state transitions into ATTACK start a warning before contact.
* Spell keys use the spell ID followed by `_cast`, `_loop`, `_impact` or `_end`. Capstones accept their upgrade ID or `<school>_capstone_<stage>`. Send `cast` with `pid`, `spell`, optional `pos`, and either `stage` or `a` set to press, hold or release. A repeated hold keeps the same loop. End or impact retires it. Blip has a separate landing. Reaction keys are `react_<id>`. GroundPatches owns the lifecycle of continuous surface sources, including late joins.
* A coin, motor and plastic impact identify the Claw Machine. Brushes and foam end with the Gun Wash ding. Snack stalls use mouth calls. Power-ups use a two-note public address chime, with no speech synthesis dependency. The flip scoreboard, whistle and kazoo mark round starts. Hounds get a klaxon and a multi-kill gets an air horn.

## Mix

24 spatial voices, 16 local 2D voices and eight stereo players serve a client. Per-cue limits, debounce, no immediate variant repeats and priority with a distance penalty keep the nearest danger audible. Occlusion tests use at most two grid rays a frame, revisiting each emitter after 170 ms. Obstructed paths go through a 1.35 kHz low-pass and lose 3 dB. Outdoors the reverb send falls to 1.8%. Indoors ceiling height drives room size and wet level.

Master, SFX, UI, Music and Voice follow Settings. Ambience uses its own bus and follows the SFX preference where no ambience slider exists. Weapons route through SFX with a 5 dB cue trim. Threats lower weapon levels a further 8 dB over 20 ms and recover over about 270 ms. Major cues lower music 8 dB over 50 ms with a 400 ms return. Master has a 4 dB safety trim and a hard limiter at −2 dB.

The original score **The Pool Is Closed** uses 16 bars of 4/4 at 120 BPM. Each stereo loop is exactly 1,536,000 frames. Related material moves between toy piano, wobbly theremin, organ, tuba, brushes and plucked surf guitar. All three combat players start in one locked mixer block. A quiet layer keeps running at zero gain so danger changes can bring it back at the correct beat. Nearby enemies fade in guitar and hats, then organ and percussion. Boss stages override Sugar Crash, the secret duck song, hounds and ordinary combat. The third duck starts a 60-second secret. Intermission is sparse. Over and win are finite stings. Each map zone has a stereo bed. Resort, hotel, pool, slides, river and boiler are available to the new map.

### Measurements

805 clips at 48 kHz, 673 Vorbis and 132 PCM WAV. Short latency-sensitive cues use WAV. Source payload is 24.6 MiB. These are decoded file measurements before the catalogue and bus gains. LUFS is the median integrated loudness. Short clips are zero-padded to one 400 ms block. Peak is the highest 4× oversampled peak in each group. The last column shows median fractions of total mono energy in dB for 20–200 Hz, 200–2500 Hz and 2500–18000 Hz.

| Group | Files | LUFS | dBTP | Low / middle / high |
|---|---:|---:|---:|---:|
| bed | 30 | -39.1 | -24.0 | -6.6 / -1.3 / -23.2 |
| boss | 40 | -25.1 | -3.8 | -9.2 / -1.3 / -15.2 |
| confirm | 12 | -27.0 | -11.2 | -43.4 / -1.3 / -5.9 |
| creature | 48 | -25.1 | -8.8 | -16.6 / -0.2 / -15.0 |
| danger | 24 | -18.1 | -2.0 | -14.0 / -1.3 / -14.4 |
| foley | 66 | -32.0 | -11.6 | -8.5 / -3.1 / -9.8 |
| gun | 110 | -22.0 | -2.6 | -6.7 / -1.7 / -10.9 |
| magic | 180 | -24.0 | -2.6 | -10.7 / -1.2 / -13.4 |
| mechanism | 141 | -29.1 | -9.6 | -16.5 / -1.4 / -7.9 |
| moment | 8 | -20.0 | -7.7 | -6.8 / -2.0 / -16.7 |
| player | 21 | -22.0 | -7.0 | -11.8 / -0.5 / -14.2 |
| reward | 68 | -25.0 | -10.4 | -20.8 / -0.5 / -12.8 |
| score | 11 | -27.0 | -11.1 | -2.5 / -4.3 / -12.2 |
| sustain | 31 | -32.0 | -10.6 | -24.2 / -1.2 / -9.5 |
| ui | 15 | -28.0 | -10.5 | -35.4 / -0.2 / -16.1 |

* All 733 one-shots crossed 2.5% of their own peak within 0.875 ms of the first sample. Median onset was 0.104 ms. This excludes driver and input latency.
* Across 72 loops, the largest boundary difference was 0.744 times the local 99.9th percentile sample difference in a 100 ms window around the seam. All score files matched the expected frame count.
* Among 634 variant pairs, the median absolute correlation was 0.162 and the maximum was 0.969, measured over the shorter of half a second and the shared duration. Eleven families received articulation changes after an initial pass identified excessively similar takes.
* The 30-second simulated fight measured −22.41 LUFS and −7.94 dBTP at default settings. In eight warning windows, 700–3800 Hz RMS during the first 270 ms went from a median −2.9 dB relative to the rest of the mix to +3.2 dB after weapon attenuation, ducking and warning trims. The weakest window went from −8.4 to +1.1 dB. The script approximates panning, distance and fades. It does not render Godot's reverb, listener occlusion, device latency or live random event timing.
* A Godot test with 150 simultaneous attack states used six to seven voices including music and ambience. The three combat playback positions agreed in the dummy driver test. The map test moved a looping emitter behind a wall and back, and verified the actual bus change.

The spectral and waveform sheets support technical inspection. They cannot establish whether a joke lands, a timbre is tiring, a room sounds plausible, or an attack direction is easy to locate. Listen on both speakers and headphones during a sustained multiplayer round before final balancing.

## Rebuild and verify

Run in the Godot project directory. The generators use deterministic per-cue random seeds. Ogg container serial numbers may differ.

```sh
python3 -m venv .builds/venv
.builds/venv/bin/python -m pip install numpy scipy soundfile matplotlib pyloudnorm
export OPENBLAS_NUM_THREADS=1
.builds/venv/bin/python tools/audio/build.py
.builds/venv/bin/python tools/audio/check.py
.builds/venv/bin/python tools/audio/mixdown.py
tools/check.sh
godot --headless --path . -- --scenario=audio_smoke --port=8371
godot --headless --path . -- --scenario=audio_game --port=8372
```

`build.py --catalog` keeps existing audio files and renders only missing ones. Run a full bake after changing an instrument or recipe. The checks write `.builds/audio/clips.csv`, `combat.png`, `world.png`, `fight.png` and stereo 24-bit `fight.wav`. The two scenarios cover imported streams and cue IDs, priorities, variation, silent startup, synchronized stems, handle safety, boss changes, real map acoustics and animation triggers.

`spells2.py` renders the sounds of the twelve spells (Fire Wall stream and crackle, Ice Wall rise, crack, break, melt and fall, Ward, ball lightning's sparks (`rush_cast`, `rush_bump`), Toon Trouble, ball lightning, the slide) and adds missing rows to `data/sounds.json`; rows that are there stay as they are.

`thunder.py` renders Thunder (one clap, boom, echo; Sam does not want crackle in it) and the splash of the reaction Splash Zone.

## Credits

All Godot sound effects, ambience, instruments and compositions were synthesized for Dead Silly in `tools/audio/`. No external recordings, model-generated audio, third-party music, or borrowed jingles are included. The browser game's procedural cue list and event names informed compatibility. Its optional OpenGameArt recordings are absent from this bank. NumPy and SciPy provide DSP, libsndfile through SoundFile writes audio, pyloudnorm measures loudness, and Matplotlib plots the diagnostic sheets.
