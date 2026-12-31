# Crowd rendering and frame budget

The 160 FPS frame budget is 6.25 ms. The first test below exercises the full client and host. The older render fixture and headless simulation tests below it isolate individual costs.

## Full game fight

Run from the Godot project directory. One process plays each map in turn. Each map takes about 35–45 seconds after import.

```sh
tools/fight.sh all high 200
```

The first three arguments are map (`classic`, `big`, `resort`, `all`), preset (`low`, `medium`, `high`, `ultra`) and population (100 or 200). For example, `tools/fight.sh big medium 100` runs just that fight. Set `NOIMPORT=1` after an import. The launcher uses the primary display unless DISPLAY is already set, requests a 1920×1080 window, disables V-sync and the frame cap and prints the engine's GPU pass timings. Command-line quality overrides disable adaptive downscaling for the benchmark. Use `--picture=example` for a PNG in `.shots/bench_fight` during warm-up, `--no-magic` to omit casts, and `--warm=10 --bench-secs=15` to set the timing windows.

The real client hosts a private game on port 8783 with a 20 Hz simulation thread, local serialized snapshots, sound, HUD, effects and an animated weapon. At round 12 the invulnerable player holds a packed AK, tracks targets and casts fireballs. A seeded driver replaces deaths with runners and walkers at reachable-height floor positions in clear sight 4–18 m away. The requested count is a target. The live count dips briefly between deaths and replacements, and individual frustum culling means fewer actors are submitted. Seed 5 fixes the layout and random sequence. Tick and input timing still change which targets die.

**How to read the log**

- Mean FPS comes from total wall time. Each low is the reciprocal of the mean of the slowest 1% or 0.1% of frame intervals, rounding the sample count up. Counts above 6.25, 16 and 30 ms refer only to the sample window.
- Main time spans the benchmark driver through the pre-draw signal. Per-module values bracket each process callback and its children in tree order. Net poll includes dispatch, while decode includes snapshot interpolation. Draw notifications outside a module's process interval count towards main. Viewport CPU submission and GPU timestamps overlap other work. Do not add the columns.
- GPU pass means use the engine's periodic `--gpu-profile` reports during sampling. A report can straddle the boundary. The independent viewport GPU timer covers each measured frame. Shader counters show canvas, mesh, surface, draw and specialization deltas separately for loading, combat warm-up and measured play. A counter increment alone gives no duration.
- Avoid launching another graphical client during an acceptance run. The stopwatch includes CPU scheduling delays and GPU waits. `[fight] slowest` gives the main-thread and module timings for the worst interval.

### Redesign stress views, 0.1.1

The map pass used a local snapshot of the pre-redesign game and the working game on the same RTX 3070. The camera stays in the main arena with the doors open. High, 1920 × 1080, seed 5, dark look 0.6, 200 actors, 7 s warm-up and 8 s sampling. Use `tools/fight.sh classic high 200 --look=0.6 --fight-at=44,0,47 --warm=7 --bench-secs=8`. Substitute the map and three coordinates below. Entries give old → redesigned.

| View | Feet in metres | FPS | 1% low | Main ms | GPU ms | Draws |
|---|---|---:|---:|---:|---:|---:|
| Gallows yard | 44,0,47 | 114.1 → 99.1 | 53.5 → 42.6 | 5.39 → 6.04 | 4.08 → 3.83 | 578 → 679 |
| Wheel | 48,0,83 → 44,0,33 | 98.1 → 107.0 | 35.0 → 55.5 | 6.28 → 5.74 | 4.20 → 3.60 | 558 → 585 |
| Pool | 42,0,33 | 92.9 → 97.3 | 30.3 → 45.7 | 6.62 → 6.54 | 3.87 → 3.64 | 510 → 540 |

The first yard run lost 13.1% while the validator and bot batches shared the CPU. The more detailed yard and visible library added 101 draws. WorldView CPU time went from 0.41 to 0.35 ms while the host tick rose from 10.0 to 13.0 ms. Repeating the same new view after validation gave **109.9 FPS**, 41.9 low, 5.41 ms main and 3.74 ms GPU with 697 draws, 3.7% below the old mean. The low remained worse. These are stress measurements of the whole game. Concurrent gameplay changes affected kill rate and casts, and visible crowd submissions differed. None of these arena runs met 160 FPS.

### Alternating measurements

Godot 4.7 stable, Forward+, RTX 3070, Ryzen 7 3700X, Linux, output at 1080p. Each cell reads **before → after**. The baseline is a local copy from before this work with the same fight driver. High used consecutive runs in old/new order per map, matching map and AI updates, 10 s warm-up and 8 s sampling. No second graphical test of ours ran during those High 200 samples. Other work continued on the machine.

The other presets used short exploratory pairs with 3 s warm-up and 4 s sampling. The 100-target checks used 10 s and 6 s. Some of these overlapped other graphical tests and content changes, especially the Medium and Ultra rows. Their tail FPS and even mean FPS can regress with contention. Use these to check relative GPU load and rerun on an idle machine for acceptance. One short pair per map cannot establish a guaranteed floor.

| Map | Preset | Mean FPS | 1% low FPS | Main ms | GPU ms |
| --- | --- | ---: | ---: | ---: | ---: |
| Classic | Low | 203.6 → 220.6 | 98.4 → 116.7 | 3.49 → 3.09 | 1.58 → 1.19 |
| Classic | Medium | 159.9 → 173.4 | 73.6 → 22.5 | 4.50 → 3.90 | 2.29 → 2.09 |
| Classic | High | 176.2 → 240.6 | 41.8 → 106.9 | 3.44 → 2.42 | 4.57 → 3.56 |
| Classic | Ultra | 79.9 → 91.8 | 14.1 → 33.8 | 6.02 → 4.41 | 10.73 → 10.02 |
| Big | Low | 190.7 → 273.4 | 16.8 → 21.1 | 3.87 → 2.50 | 1.65 → 1.38 |
| Big | Medium | 203.7 → 166.1 | 96.1 → 17.2 | 3.47 → 4.36 | 2.33 → 1.91 |
| Big | High | 185.9 → 185.1 | 110.3 → 65.6 | 2.90 → 3.34 | 4.78 → 3.34 |
| Big | Ultra | 126.2 → 97.7 | 82.8 → 12.3 | 4.02 → 5.45 | 7.60 → 8.08 |
| Resort | Low | 224.8 → 332.4 | 90.1 → 143.3 | 3.10 → 2.02 | 1.54 → 1.14 |
| Resort | Medium | 164.6 → 208.3 | 23.5 → 103.6 | 4.23 → 3.17 | 2.16 → 1.88 |
| Resort | High | 161.2 → 174.3 | 50.0 → 103.4 | 3.99 → 3.43 | 4.86 → 3.52 |
| Resort | Ultra | 52.2 → 67.6 | 28.3 → 13.1 | 7.94 → 6.61 | 16.96 → 12.34 |

### High frame times after warm-up

| Map | Target | Live / submitted | Deaths / casts | FPS | 1% / 0.1% low | Worst ms | Over 6.25 / 16 / 30 ms | Frames |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Classic | 100 | 97.5 / 39.5 | 126 / 2 | 152.8 | 32.5 / 28.6 | 35.00 | 318 / 38 / 6 | 917 |
| Big | 100 | 99.5 / 65.9 | 47 / 2 | 200.2 | 68.5 / 54.3 | 18.87 | 136 / 5 / 0 | 1202 |
| Resort | 100 | 99.4 / 40.3 | 37 / 2 | 233.5 | 145.0 / 120.7 | 8.98 | 15 / 0 / 0 | 1402 |
| Classic | 200 | 198.7 / 103.9 | 116 / 4 | 240.6 | 106.9 / 57.8 | 17.54 | 35 / 3 / 0 | 1926 |
| Big | 200 | 199.4 / 127.0 | 80 / 3 | 185.1 | 65.6 / 52.1 | 20.40 | 411 / 6 / 0 | 1481 |
| Resort | 200 | 199.4 / 117.1 | 56 / 3 | 174.3 | 103.4 / 84.8 | 11.95 | 404 / 0 / 0 | 1395 |

### High CPU and GPU detail, 200 target

Callback measurements in ms per frame. The simulation column is ms per 20 Hz tick on its own thread.

| Map | Net poll | Decode | Crowd | FX | HUD | Guns | Toys | Abilities | Audio | World | Render CPU | Sim tick |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Classic | 0.052 | 0.180 | 0.212 | 0.012 | 0.120 | 0.204 | 0.029 | 0.120 | 0.064 | 0.193 | 0.626 | 9.115 |
| Big | 0.062 | 0.239 | 0.377 | 0.015 | 0.178 | 0.180 | 0.037 | 0.153 | 0.095 | 0.225 | 0.760 | 8.762 |
| Resort | 0.073 | 0.296 | 0.470 | 0.018 | 0.200 | 0.093 | 0.097 | 0.181 | 0.118 | 0.305 | 1.029 | 11.650 |

GPU ms before → after. The profiler reports additional passes in the terminal. Pipeline counts show draw / specialization compilations during sampling.

| Map | Shadows | Depth | Opaque | Transparent | Canvas | Pipeline counts |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Classic | 1.19 → 0.31 | 0.87 → 0.91 | 1.69 → 1.56 | 0.06 → 0.07 | 0.06 → 0.08 | 4 / 6 → 0 / 0 |
| Big | 1.23 → 0.23 | 0.82 → 0.64 | 1.82 → 1.51 | 0.05 → 0.04 | 0.07 → 0.06 | 0 / 0 → 1 / 1 |
| Resort | 1.32 → 0.26 | 0.78 → 0.71 | 1.90 → 1.62 | 0.06 → 0.04 | 0.11 → 0.06 | 0 / 0 → 0 / 0 |

### What changed

- The former synchronous grid, lighting bake, mesh construction and model loading blocked network polling for seconds. A worker now owns a copied state and detached world. The main thread keeps polling and animating the loading page, joins the finished build, attaches the world and adds modules in stages. Cancellation keeps servicing the renderer until the worker stops. The High runs polled 476, 493 and 621 frames during loads of 4.31, 5.74 and 6.80 seconds respectively. Individual module setup calls can still exceed the 5 ms staging budget.
- The game retains sound clips, common icons, pickups, character rigs, baked crowds, toys and weapon assets. The loader bakes the gun prototypes and shows representative meshes, MultiMesh formats and spells to the camera behind the loading page for six frames. This moves much of the first-use work earlier. New effects can still introduce pipelines. The older run's hitches cannot all be attributed to compilation, as some occurred with unchanged counters.
- The largest repeatable GPU saving came from shadow rendering. High keeps full detail at the closest range and casts with the mid-distance mesh using the same pose data. It allows two shadowed local lights. Ultra retains the full near shadow mesh and six lights. Low and Medium use 67% and 85% render scale, lighter crowd geometry, 36 Hz pose updates with continuous shader interpolation, and no crowd shadows. Native-resolution HUD drawing is unchanged. In side-by-side Classic screenshots, close actors retained faces, hats, clothing and outlines, with intact weapon, lighting and HUD. Pose and framing differ between fights, so these are a visual check only.
- Snapshot interpolation reuses a shared endpoint only for consecutive sample pairs. Crowd hits no longer restart the entire update in large groups. Boss highlights, nearby props and HUD signs use tracked lists. Static HUD elements redraw on display changes, while animated portions continue updating. The scoreboard no longer constructs an unparented empty chip container or serializes whole player tables.
- Before cleanup, a Classic quit reported 33 leaked render instances, 50 meshes, 20 materials and 126 resources. Unparented model prototypes, overwritten paper figures and cyclic references between simulation modules and movement helpers survived teardown. Server shutdown joins simulation threads. Stopping playback releases stream references, scene nodes own the MultiMeshes, and cached prototype nodes are freed before renderer shutdown. Menu, game and end-screen scope were checked with `tools/quit_smoke.sh` in five consecutive cycles, all 15 clean. `STATES=connecting tools/quit_smoke.sh 1` also exercises cancellation by window-close notification.
- Local transport deep-copies incoming messages and hands them to the guarded inbox. Remote packets have a single owner after decode. The simulation serializes outgoing payloads before transfer. Stats readers get copies. Scripts, map rules, collision tables and spell tags are prepared before simulation workers need them. Hook depth and warning history are per simulation. The developer data reload is disabled while a host or loader is active. `tools/test.sh net_guest_churn` connects and removes 20 real WebSocket guests, requiring a live snapshot and seat release on each cycle while the host simulates a horde. The intermittent heap corruption was not reproduced under instrumentation, so these results do not establish a single cause for the earlier aborts.

### Acceptance and follow-up

All three 200-target High pairs averaged over 160 FPS and stayed below 30 ms per frame after warm-up. Classic and Resort exceeded 100 FPS at the 1% low. **Big missed that threshold in the paired sample**. In a separate default-duration Big check (15 s), 195.4 enemies were alive on average, 518 deaths and six casts occurred, and the client ran at 176.7 FPS with 98.8 / 72.9 FPS lows. Main, viewport CPU and GPU averaged 3.77 / 0.67 / 3.58 ms. The worst frame was 14.45 ms, including 5.90 ms in polling and event callbacks. Of 2,651 frames, 1,007 exceeded 6.25 ms and none exceeded 16 ms. The run had one new draw pipeline and three specializations. The next profiling target is event dispatch during mass deaths.

The door-buying autopilot at seed 5 passed Classic. On Big the pistol refill prompt won over the ticket arcade door twice. On Resort the first Spa door interaction did nothing and the retry succeeded. Combat-only reruns on Big and Resort opened the scoreboard and exited without errors or leak messages. World art changed between the paired fights and these follow-ups. The latter two autopilots warned about newly introduced kit imports and missing room overrides. The kit files were imported before the longer Big check. The world builder now reads room overrides once per build when present, using the existing base themes otherwise. Once the new overrides and kit were present, a fresh 8-second Big run reached 281.7 FPS, 127.1 / 62.8 FPS lows and a 26.00 ms worst frame. It measured 1.84 ms main and 2.89 ms GPU with zero pipeline compilations during sampling. Polling and event callbacks accounted for 18.82 ms of the worst frame. This run had fewer visible enemies (86.1 submitted of 192.4 live). The 1% low on Big is variable. Recheck on a quiet machine after map changes.

**Verification.** The script check passed 493 scripts. The full suite passed 488 tests. Its exit logs included a variant allocator warning and leaked test UI resources. Isolated verbose runs identified unparented full-page developer-panel probes, mock weapon callbacks, an undisposed spell fixture and active spell runs pointing back to their module. After cleanup, the developer-panel, parity client, toy client, gun and spell client filters passed 60 tests with clean verbose exits. The magic filter passed 63 tests. The complete suite was run once, before those last fixes, so a clean combined headless shutdown remains unverified. The graphical 15-quit sequence and guest churn check are independent of these test fixtures.

## Isolated crowd fixture

From the Godot project directory, run the following in order after changes to characters.

```sh
tools/check.sh
godot --headless --path . --script tools/bench_bake.gd
tools/bench.sh high 200
NOIMPORT=1 tools/bench.sh high 150
NOIMPORT=1 tools/bench.sh high 200 --bench-live --map=classic
NOIMPORT=1 tools/run.sh --scenario=bench_states --quality=high --res=1920x1080 --uncapped
```

- The baker accepts an optional list such as `-- walker runner`. Keep the 18 compressed resources in `client/crowd/baked/` (six kinds, three casts) with the corresponding imported character atlases. Run again after every export; `-- brute_town hound_pier` bakes only those. The map field `cast` (`resort`, `town`, `pier`) picks the set, `client/crowd/model.gd` `body()` finds the file and falls back to the resort's. A game loads only the six bodies of its own map. Bench on 2026-12-30, 200 zombies, high, three runs each on a busy machine: 259 to 319 fps and 1.57 to 1.93 ms GPU with the old bodies, 265 to 389 fps and 1.50 to 1.91 ms with the new ones, so no measurable difference. Check the reported paths, triangle counts, palette bytes and stride lengths. Missing or unanimated replacements fall back to the original animated rigs.
- The default `bench_horde` fixture runs on display 0, uncapped, with a fixed 1080p camera, sun, four local lights, animated actors at 4–35 m and four simulated shooters. Half of the actors are walkers. The remaining five kinds divide the other half equally. A looping feed isolates rendering from AI, networking and map changes. The fixture asserts every actor was submitted and GPU timestamps were available. Other actors may occlude individual pixels.
- Live mode hosts the requested map, issues the dev spawn command, then frames the spawn area from above. Add `--bench-pov` for the ordinary player camera. Compare `actors` and `avg_submitted` before interpreting FPS. Check the log for skipped modules, which can reduce measured cost. The game runs one player and a local server. Shots are synthetic in both modes.
- Allow 2 s for warmup and another 0.4 s after capturing the PNG. Results cover the following 20 seconds. Files land under `.shots/bench/` as a timestamped JSON and either `horde.png` or `live.png`. The state scenario writes separate status, impact and corpse pictures under `.shots/bench_states/`.
- For comparisons use `--bench-lod=0` to force near meshes and shadow casting, `--bench-hz=10000` to update every pose every frame, or `--bench-no-fx` to disable simulated fire. Short tests accept `--bench-secs=7`. Repeat runs and keep the same assets, resolution, driver and background load.

Frame intervals use a monotonic clock at SceneTree process-frame boundaries. The 1% low is the reciprocal of the mean of the slowest 1% of intervals. Main time covers process-frame to pre-draw. Crowd time measures the renderer's process callback, excluding snapshot decoding, event callbacks and synthetic motion. Render CPU time and GPU timestamps come from Godot's viewport measurement API. These timings overlap. Engine draw and primitive totals include additional passes such as shadow maps. F3 or `--dev` shows the live frame graph, 6.25 ms line, CPU/GPU timing, host tick time, actor counts and network stats.

## Measurements

Godot 4.7 stable, Forward+ Vulkan, RTX 3070, Ryzen 3700X, 1920×1080 High, no VSync, 20 s per row. The first four rows used the new walker and original GLBs for the other five models. Subsequent rows use the new walker, runner, brute, dummy and spitter, each with three authored meshes, 20 clips, outfit masks and cloth tints. The hound still uses the original rig. The load columns give one-minute system load and GPU utilization sampled immediately before launch. Other asset builds and editor imports shared the 16 hardware threads during testing.

| Actors | Load | GPU busy | Avg FPS | 1% low | Main ms | Render ms | GPU ms | Crowd mean / p99 ms | Draws | Primitives |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 150 | 21.82 | 0% | 313.4 | 40.1 | 0.93 | 0.82 | 1.91 | 0.30 / 1.09 | 177 | 3.65 M |
| 200 | 18.62 | 0% | 256.5 | 23.8 | 1.33 | 0.85 | 2.13 | 0.45 / 2.01 | 178 | 4.88 M |
| 200 | 23.30 | 6% | 320.3 | 67.9 | 1.01 | 0.77 | 2.09 | 0.37 / 1.09 | 178 | 4.83 M |
| 200 | 18.21 | 8% | 319.4 | 67.4 | 1.06 | 0.77 | 2.08 | 0.37 / 1.03 | 178 | 4.84 M |
| 200 | 24.31 | 13% | 318.8 | 77.9 | 0.94 | 0.76 | 2.43 | 0.38 / 1.18 | 178 | 6.88 M |
| 200 | 21.90 | 4% | 315.9 | 66.1 | 1.00 | 0.75 | 2.42 | 0.38 / 1.20 | 178 | 6.88 M |
| 150 | 21.26 | 8% | 355.8 | 68.9 | 0.77 | 0.72 | 2.06 | 0.27 / 0.82 | 177 | 4.42 M |

Both 200-actor runs on the new character set used the resort skins. Their median frame times were 2.71 and 2.74 ms and p99 was 7.66 and 8.59 ms. The last row uses the pier skins via `--map=big`.

The fourth row skips skinning hidden accessory vertices. GPU time moved by less than 0.01 ms against the preceding run. There is no clear speedup from that branch. Median frame time was 2.58 ms and p99 was 13.04 ms in that run. The crowd stayed below 0.6 ms on average, with overruns at p99. GPU averages alone cannot account for the long frames. The test does not identify their cause.

One preliminary 20 s Classic run with the real sim and an overhead camera submitted 200 walkers, with 226.5 FPS average, 11.0 FPS 1% low, 0.57 ms GPU and 3.44 ms mean host tick. The map was a greybox with heavy occlusion. The HUD failed to load and the game reported resource leaks at exit. An 8 s follow-up with the HUD and town skins loaded reached 336.7 FPS average, 97.4 FPS 1% low, 0.59 ms GPU and 3.80 ms mean host tick. The sim reported one late tick and zero errors. Resource warnings persisted at shutdown in live mode. These runs verified the live harness only.

### Final characters (W2-CREATURES)

All ten batches rebaked from the final GLBs (the hound is the shaved poodle), crowd shader reads the painted light of the map, 200 zombies, 1080p High, 12 s per row.

| Run | Load | Avg FPS | 1% low | Median ms | p99 ms | GPU ms | Crowd mean / p99 ms | Draws | Primitives |
| :-- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| fixture, old bake | about 25 | 334.8 | 86.0 | 2.63 | 8.91 | 2.35 | 0.38 / - | 178 | - |
| fixture, final bake and light | 24.9 | 318.1 | 71.5 | 2.65 | 12.0 | 2.37 | 0.40 / 1.12 | 179 | 6.69 M |
| live game, Classic, light bound | 10.7 | 272.9 | 169.1 | 3.70 | 5.21 | 2.28 | 0.39 / 0.64 | 494 | 2.00 M |

- Accessories stay on the far LODs. The step from 4.83 M to 6.88 M primitives above cost about 0.35 ms GPU, which is not worth zombies that lose their hats at 24 m.
- Seven teammates cost 0.40 ms CPU per frame (`creatures_mates --only=cost --uncapped`), THE ROTFATHER with hearts, marks and debris 0.10 to 0.18 ms (`creatures_boss`), single frames up to 5 to 8 ms when a stage begins. Budget for both: 0.6 ms on average. They were measured one after the other, never in the same scene.
- `tests/test_creatures_rigs.gd` measures how fast the standing foot runs under the body: at most 8 % away from the stride the clips are played for, walks 2 % or less.

## Decisions and controls

- **Animation storage.** Each 30 Hz sample stores three RGBA half-float texels per bone. A shared walker palette occupied 473,040 bytes for all three LODs. The equivalent allocation for sampled positions and normals at two RGBA half-float texels per vertex would take 119,649,920 bytes for the near mesh alone. This is a byte count, without a timing claim for an alternate shader. Sampling the palette with linear filtering interpolates adjacent poses. The extra endpoint of every clip prevents interpolation into the next clip.
- **LOD and shadow passes.** On the original six rigs, forcing near geometry for 200 actors took 3.39 ms GPU and 11.22 M primitives in a 7 s control. Automatic LOD took 1.74 ms GPU and 1.63 M primitives over 20 s. Near casters leave at 11 m and return at 9.5 m. The next band uses 24 m and 22 m. The crowd bias scales both bands. Each model and LOD has one compact batch bounded around its current members. Camera culling retains extra near actors for shadows.
- **Pose scheduling.** Rebuilding all 200 original rigs every frame cost 1.57 ms per frame in a 7 s control. Updating at about 48 Hz in one pass cost 0.25 ms on average and 2.65 ms at p99 over 20 s. Spreading those writes across frames cost 0.30 ms on average and 0.84 ms at p99 over 20 s. With GPU utilization already at 78% on another run, those timings reached 0.76 and 3.49 ms. The shader advances roots and animation continuously from each sample timestamp, capped at 60 ms. Each completed pass submits one packed buffer per occupied batch. Hits and deaths force a fresh pass for fewer than 64 actors. Larger groups finish the current slice cycle.
- **Effects.** With the original rigs, disabling synthetic fire reduced GPU time from roughly 1.74 to 1.70 ms in a short control. Seven fixed MultiMesh pools share analytic motion in the vertex shader. Each pool overwrites its oldest slot under pressure. Sixteen reusable labels and one throttled light handle words and flashes. The death pool holds 24 bodies. The confetti option replaces goo and gib effects.
- **Settings.** The first normal graphical launch times a 1080p offscreen scene with 200 instanced spheres, shadows, glow and SSAO. The median of up to 20 valid GPU samples after 12 warmup frames selects a preset. An isolated profile chose High here. The four presets, custom FSR2, MSAA, TAA, clamping and saved binding round trip passed. FSR2 handles AA at reduced resolution. At native resolution the selected AA applies directly. The world reads shadow distance and the local light cap. Scenery density and foliage are available for world modules to consume. Command-line quality, resolution and uncapped overrides apply to the current launch.

## Authoritative simulation at 20 Hz

Run from the Godot project directory after `tools/check.sh`.

```sh
godot --headless --path . res://tests/bench_sim.tscn -- --cpu
godot --headless --path . res://tests/bench_sim.tscn -- --profile --case=late
```

The first command runs four seeded cases, each with 100 warm-up and 400 measured ticks. Use `--case=late`, `--case=roaming`, `--case=all` or `--case=magic` for one case and `--ticks=400` to set the sample count. The profiler prints inclusive wall times and calls for ticking modules, AI phases, range queries, rays, hits, blasts, chains and snapshot flushing. Nested times overlap. Use unprofiled runs for comparisons.

Each sample covers one headless `Sim.step(0.05)`, including outgoing snapshots. Magic also includes aim selection and cast inputs. Replacing dead zombies and hashing the outbox and RNG state happen outside the timer. Random welcome tokens are discarded before warm-up. The simulation runs on the benchmark thread without a renderer or network. The `total` row measures wall time. On Linux, `--cpu` also samples thread runtime from `/proc/thread-self/schedstat` with a short yield outside the wall timer. This includes a little accounting overhead.

- **Late** uses Classic, seed 11, round 50, four bots with a finished AK, five mods, five perks and ten glow-up picks each. Many of the 200 runners queue at windows.
- **Roaming** uses the same build with doors open and 200 runners, walkers, spitters and brutes placed on reachable nodes.
- **All** uses Classic, seed 11, round 25 and 200 runners with all effect-bearing perks and glow-ups on the four bots.
- **Magic** uses Big, seed 4, round 20, 150 enemies and four casters with two fully upgraded schools each and normal mana.

### Paired results

Godot 4.7 stable, Ryzen 7 3700X, three alternating before/after pairs with identical data, AI settings and benchmark code. Other jobs shared the host. One-minute load at launch ranged from 12.2 to 14.0 on 16 hardware threads. Values are thread CPU milliseconds per tick, before → after. Mean, p95 and p99 are medians of the three runs. Worst is the largest sample across all three runs per version. All six runs matched each case's replay digest.

| Case | Mean | p95 | p99 | Worst | Digest |
| --- | ---: | ---: | ---: | ---: | ---: |
| Late | 7.71 → 3.50 | 14.04 → 6.42 | 19.26 → 9.20 | 23.78 → 16.35 | 2046870237 |
| Roaming | 9.37 → 6.07 | 14.68 → 10.43 | 17.78 → 11.65 | 24.67 → 16.81 | 870680353 |
| All | 9.64 → 4.40 | 17.60 → 8.58 | 25.04 → 11.25 | 28.11 → 15.88 | 3149908576 |
| Magic | 6.30 → 4.49 | 10.96 → 7.90 | 14.58 → 11.88 | 30.25 → 34.94 | 162312417 |

Late wall time fell from 7.85 to 3.46 ms mean, 19.96 to 9.16 ms p99 and 23.71 to 16.27 ms worst. The median run statistics meet the 5 / 10 / 20 ms goal. Under higher contention one optimized run still needed 5.05 ms CPU mean and 13.70 ms p99. Live hosting with rendering remains unverified.

In the late profile, conservative obstruction reuse cut ray calls from 72,007 to 10,402. Sharing the range-query grid with nearest-target searches cut materialized `near()` calls from 3,363 to 1,056. Both versions executed 696 combat chains and 107 blasts. The simulation reuses zombie membership for snapshots and scans, caches round curves and module listeners, and visits status timers when due. It preserves tick order for damage, drops, status reactions and chained hits because they share random draws and a per-tick hit budget.

Roaming still spends most time on movement and crowd separation. Magic's worst tick was measured tick 315 in every run, when explosions and chains overlapped. Its median per-run maximum improved from 26.74 to 19.87 ms, but the largest spike increased. The stress cases still exceed the p99 goal.

## Spells after the new looks (2026-12-30, machine busy with other work, load 25 to 45)

`--scenario=spells_load --uncapped`, 1280x720, High, eight spells at once: script 0.57 ms before, 0.83 ms now; GPU +0.45 ms before, +1.1 ms now. One spell in play costs 0.2 to 0.6 ms of script. A friend's client that watches all twelve: at most 1.4 ms in a frame.
The first cast of a spell compiled pipelines in play (about 23 over the twelve). The loading page now shows one of every hidden spell mesh and gadget: 7 left, mostly seen while Rush carries you through the map. `--scenario=spells_play` prints them for each spell.

## Final measurement (2026-12-30, nothing else running)

`tools/fight.sh`, 1920x1080, 200 live zombies, shooting, deaths and spells, RTX 3070, Ryzen 3700X. No frame over 16 ms in any run.

| Map | Preset | average fps | slowest 1 % | slowest 0.1 % | worst frame | sim tick avg / p99 |
|---|---|---|---|---|---|---|
| resort | High | 262 | 170 | 134 | 8.5 ms | 11.3 / 17.6 ms |
| big | High | 320 | 200 | 149 | 9.6 ms | 7.8 / 12.4 ms |
| classic | High | 259 | 154 | 131 | 8.3 ms | 8.7 / 12.7 ms |
| resort | Low | 526 | 237 | 137 | 9.9 ms | |
| resort | Medium | 331 | 143 | 121 | 10.5 ms | |
| resort | Ultra | 134 | 120 | 119 | 8.5 ms | |

Ultra stays below 160 with this many zombies: the GPU is the limit (7.4 ms). The hitches of earlier runs came from other jobs on the machine.

## Docks passage (2026-12-30)

An RTX 3070 at 1920×1080 Ultra rendered the reported close-up in 3.73 ms GPU before and 4.22 ms after the wall repair (+0.49 ms per frame). The visible pass usually took 35 draws before and 33 after, including the change from separate chicken tracks to painted floor signs. The wall covers much of this particular view. Room culling is unchanged.

This was an environment-only comparison using the camera and GPU timer from `tests/scenarios/art_cost.gd`, alternating the two builds in one process on a busy machine. The figures are medians of 12 batches of 11 frames per build after six settling frames on each switch. Classic, Gravy Works door open, power off, look 0.6, eye (15.68, 1.65, 49.74), direction (-0.85, -0.03, -0.53), vertical FOV 77.55°. Live fight FPS was outside this measurement.
