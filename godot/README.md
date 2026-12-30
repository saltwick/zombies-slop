# Dead Silly (working title)

## Play

- Finished build: [Releases](https://github.com/saltwick/zombies-slop/releases). Own builds: `tools/build.sh`, they land in `.builds/linux/` and `.builds/windows/`.
- From source: `godot --path .` (Godot 4.7).
- F2 in any copy: the developer menu (cheats, guns, spells, maps, look). In a game only for the one who hosts. `-- --dev` adds its button, the frame rate display and lets guests use it too.
- F6 in any copy: take a picture, draw on it, write a line. Saved on the computer; sent with its pictures once the address of the explorer page is typed in under F2, Feedback (docs/EXPLORER.md).
- Alone, Esc pauses. With friends the game runs on.
- With friends: Host in the main menu. Same network: they type the address the lobby shows. Over the internet: switch the tunnel on in the lobby and send the four words. Cloudflare can take 4 to 16 minutes until they work.
- Updates: the game fetches them by itself from GitHub Releases. How to release: docs/UPDATES.md, in short `tools/release.sh VERSION`, then `tools/publish.sh VERSION`.
- Look things up on a phone or PC: `.builds/explorer/index.html` (rebuild: `python3 tools/explorer/build.py`; new pictures from the game first: see `tests/scenarios/explorer.gd`).

## Tune

- Difficulty: dev panel, Difficulty page, or `data/difficulty.json` (docs/DIFFICULTY.md). Everything else that has a number is in `data/`.
- Check with bots: `tools/balance.sh` (docs/BALANCE.md). Check the frame rate: `tools/fight.sh all high 200` (docs/PERF.md).
- Tests: `tools/check.sh`, `tools/test.sh`.

## Read

`docs/DESIGN.md` the game · `docs/TASKS.md` who did what and what is open · `docs/MAPS.md` how to add a map variation · `docs/PARITY.md` compared with the browser game.
