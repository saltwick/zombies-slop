# Crashes: how to find out what happened

`tools/crashes.sh [how many=3] [lines=25]` lists the runs that ended without a goodbye, newest first: what the kernel said, crash and freeze lines, the last lines. Start there.

Every start of the game writes one file, `user://runs/<start>_<pid>.log` (on Linux `~/.local/share/godot/app_userdata/Dead Silly/runs/`, on Windows `%APPDATA%\Godot\app_userdata\Dead Silly\runs\`). `.open.log` = running, `.log` = ended properly, `.crash.log` = nobody said goodbye. The last 30 of each are kept. **Killed from outside looks the same as a crash** (`T=60 tools/run.sh`, `kill`): then there is no `CRASH` line and the kernel says nothing. Nothing is sent anywhere; no addresses, links or player names are written by us (an engine message could still hold one).

A line: seconds since start, thread (`main`, `load`, `sim<room>`, `watch`), kind, text.

| Kind | Means |
|---|---|
| `run` | version, machine, graphics driver, options |
| `*` | a step that is about to happen. The last one of each thread is where to look |
| `=` | once a second: frame rate, worst frame, memory, nodes, loose nodes, resources, zombies, sim times, where I am, which events came how often |
| `say`, `ERR` | print() and the engine's own words, with its C++ trace after a crash |
| `ERROR`, `SCRIPT ERROR`, `warn` | with the script lines that led there. The same one three times, then at 10, 100 ... |
| `HANG` | a thread stood still: main 4 s (20 s while loading), sim 3 s |
| `CRASH` | written before the engine's own report: last step of every thread and the script lines of the one that died |

- Release builds have no crash handler, so there the file ends with the last step, without a `CRASH` line. Godot itself may also die while it writes its report (seen on 2026-12-30: `segfault ... in libgcc_s.so.1`).
- New risky code: `Trail.mark("what comes now")` before it, `Trail.count("thing")` when it happens many times a second. In a new thread first `Trail.thread("name")`. All three may be called anywhere, also in tests, and do nothing when no file is open.
- `core/trail.gd` is the recorder, `core/black_box.gd` (autoload `BlackBox`, right after `Bootstrap`) the pulse, the watchdog and the last words.

## Repeating a restart

Run `tools/restart_soak.sh 90` from this folder. It uses one visible host and a loopback WebSocket guest, a random high port and an isolated data directory under `.builds/`. Each line counts completed guest welcomes, memory, nodes and resources. Compare the same map after warming the caches. A pass requires a layout change, game over and restart, lobby map changes through classic and big, a cancelled build, another game and a quit during loading. The script stops the process after 115 seconds. `MALLOC_PERTURB_=165 tools/restart_soak.sh 90` also fills heap blocks. On a busy machine even the first restart can miss its deadline. A timeout is inconclusive.

`tools/test.sh test_trail.gd` tests the recorder in disposable directories. Tests and script checks skip recording unless given `--record`, which uses `user://test-runs/`. The menu looks at the newest newly discovered report only. A debug build needs a CRASH or HANG line. A release build reports any missing goodbye. The buttons open the local folder or dismiss the note. There is no upload.

World construction now marks mesh chunks, visibility, light volume and props separately. The shutdown fallback records HANG before killing a stuck loader. A crash after BlackBox closes still needs the exit status and system log. Two headless measurements on this shared machine gave 5.5 to 7.1 microseconds per flushed mark and 13 to 18 per menu pulse (3,000 marks and 500 pulses each). Gameplay can cost more.

## Findings on 2026-12-30

Joining during a surge put elapsed seconds in the packet type field. The room could no longer flush that event. Leaving mid-slide also left a rider pointing at a removed player. Both produced reproducible script errors and have regression tests. Visibility workers used to write the same grid hit fields. They now request distance only. These are real faults without a proven link to the native crashes below.

| When | What | Known |
|---|---|---|
| Night | Host reported `free(): chunks in smallbin corrupted` after a guest joined | Cause unknown. No repeat in the original 78 joins or the restart soak. A failed surge packet is a separate failure. |
| 12:21 | Main thread segfault on a frozen resort layout change in `resort_rides` | The scenario kept using its old context. The kernel saw a fault in libgcc during reporting, so the first fault is unknown. Repeating the seed 16 layout change did not reproduce it. |
| 02:09 | Workers 9 and 10 faulted at address 0x10, instruction 0x4955dc8 | Both kernel records are at 02:09:46. A local signal 11 report at 02:09:48 names `timeout 600 godot --headless --path . --import`. Likely an editor import. No matching process ID or proof of the underlying cause. |
| During this investigation | Godot 4.7 aborted during shutdown after the recorder closed | Reproduced with just a headless menu and `MALLOC_PERTURB_=165`. In a scratch copy, alternating static and instance storage for the lobby seed gave exits 134, 0, 134, 0 with the same native stack on both failures. The persistent UI root now owns the seed. Two further menu runs exited 0. The exact engine failure is unknown. |

Also fixed in the same hunt: every restart kept the whole old game in memory (`world/view/props_view.gd`), and the diving overlay left two loose nodes per load.

## Endurance results, 2026-12-30 13:48, busy machine (load 40)

| Run | Restarts | Guest joins | Result |
|---|---|---|---|
| headless, 80 s | 5 | 203 | clean, exit 0 |
| headless, `MALLOC_PERTURB_=165` | 5 | 215 | clean, exit 0 |
| with a window | 1 | 92 | no crash, but too slow to reach its minimum count: inconclusive |

After the last fix below, 13:56 to 13:58:

| Run | Restarts | Guest joins | Result |
|---|---|---|---|
| headless, 80 s | 12 | 259 | clean |
| with a window, 90 s | 5 | 174 | clean |
| headless, `MALLOC_PERTURB_=165`, at the same time | 6 | 202 | no crash, but `Initializing already initialized RID` and missing materials: the engine fault below |

Loose nodes do not grow: 74, and 84 once the third map has been loaded (311 all the time with a window).

**A restart no longer builds the new world while the old one is taken apart.** Both could happen in the same frame, on two threads (`client/app.gd`, `_old_game`). It fits the crash of 12:21, but nothing proves it.

**Godot 4.7 without a window is not safe with a loading thread.** Its stand-in renderer keeps materials, meshes and textures in lists without a lock (`RID_Owner<DummyMaterial>` in `servers/rendering/dummy/storage/`, tag 4.7-stable; the development version has the lock, the real renderer always had it). So a headless game that loads a world can lose materials or crash at random. Players always have a window, and `--server` loads no world. If a headless test fails with `already initialized RID` or `Parameter "material" is null`, it is this: run it again. It does not explain the crash at night: that host had a window (Vulkan).

Check for data shared between threads, done: tables are read before the threads start, graphics settings are handed over as values, the dev panel shows no gun models while a world loads.
