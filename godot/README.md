# Dead Silly (working title)

## Play

- Finished build: [Releases](https://github.com/saltwick/zombies-slop/releases). Own builds: `tools/build.sh`, they land in `.builds/linux/` and `.builds/windows/`.
- From source: `godot --path .` (Godot 4.7).
- F2 opens the developer panel for the owner, including as an online guest. A direct LAN guest has no owner rights. Source builds support local testing with `-- --dev`.
- F6 or /feedback opens a game picture you can mark and send with a note. Reports use the remembered relay, with a verified owner in the game as a fallback. See [feedback and privacy](docs/ONLINE.md).
- Alone, Esc pauses. With friends the game runs on.
- With friends, choose **Host a game → Invite friends → Copy**. Send the code privately. Friends use **Join game → Paste → Let me in**. The first host enters the [relay](relay/README.md) address. Guests confirm a new server before joining. Settings can change or forget it. For a trusted LAN, both sides can choose **Local network** and use the address instead.
- Updates: the game fetches them by itself from GitHub Releases. How to release: docs/UPDATES.md, in short `tools/release.sh VERSION`, then `tools/publish.sh VERSION`.
- Look things up on a phone or PC: `.builds/explorer/index.html` (rebuild: `python3 tools/explorer/build.py`; new pictures from the game first: see `tests/scenarios/explorer.gd`).

## Tune

- Difficulty: dev panel, Difficulty page, or `data/difficulty.json` (docs/DIFFICULTY.md). Everything else that has a number is in `data/`.
- Check with bots: `tools/balance.sh` (docs/BALANCE.md). Check the frame rate: `tools/fight.sh all high 200` (docs/PERF.md).
- Tests: `tools/check.sh`, `tools/test.sh`.

## Read

`docs/DESIGN.md` the game · `docs/TASKS.md` who did what and what is open · `docs/MAPS.md` how to add a map variation · `docs/PARITY.md` compared with the browser game.
