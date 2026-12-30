# Updates over the internet

The game asks GitHub for a newer version when its menu stands, fetches a small patch in the background and uses it from the next start on ("Restart now" or "Later"). No answer from GitHub: nothing happens, the game runs as always.

## Once: say where the project is

`data/updates.json`, `"github": "saltwick/zombies-slop"`. The repository must be public. Empty = updates are off and silent.
**Do this before the first full version goes out.** A copy that was made without it never looks for updates, so `tools/release.sh` refuses to make one.

## Release an update

1. Raise `config/version` in `project.godot`, for example 0.1.1. Three numbers, always upwards.
2. Commit, then `tools/release.sh 0.1.1` (half a minute). It compares with the kept full version in `.builds/base/`, makes one patch for Linux and Windows, then rehearses: the full version finds the release on a pretend GitHub, fetches it, restarts and has to reach the menu.
3. Commit and push, then `tools/publish.sh 0.1.1`. It uploads everything as a draft, compares every file on GitHub with ours, and only then makes the release public. `--draft` stops before that: only you see it. Needs the GitHub program `gh`, signed in.

The tag must be `v` + version and the files keep their names, the game builds the addresses from them. Never replace the files of a published release: make the next version instead. A bad release: publish a good one with a higher number.

## Release a full version

`tools/release.sh --full 0.2.0`, then `tools/publish.sh 0.2.0`. It makes `DeadSilly-windows.zip`, `DeadSilly-linux.zip` and `version.json`.
Players with an older full version are told to download the whole game and get a button to that page.

**Keep `.builds/base/0.2.0/`.** Every later patch is made against exactly those files. If it gets lost: unpack `DeadSilly.pck` and `DeadSilly.x86_64` from that release's `DeadSilly-linux.zip` into it.

Needed when
- Godot itself changes,
- something changes that a patch cannot (below; the script stops and names it),
- patches have grown big (the script says so above 60 MB). Every patch holds all changes since the full version, so nobody needs more than one download.

## What a patch can change

Tested with an exported build: all scripts including `core/updater.gd`, `Args`, `Data`, `Settings` and `App`, new scripts with a `class_name`, scenes, pictures, sounds, `data/*.json`, new files, removed files, `Protocol.VERSION`.

Not:
- `project.godot` (settings, new or removed autoloads). Only the version shown is taken over.
- `core/boot.gd`, which loads the patch. Keep it small and leave it alone.
- the program itself: Godot version, icon, export options.

## When to raise `Protocol.VERSION` (`net/protocol.gd`)

Host and guests with the same number play together, whatever their version. Raise it when an old and a new copy would disagree: messages changed, maps or layouts, movement, weapon and zombie order, numbers that the guest works out by itself (prices, spread, reload, spells). Leave it for looks, sound, texts, menus and anything only the host decides (zombie AI, difficulty). In doubt raise it: a guest with the old one is told to update and gets the update offered. The script reminds you when shared files changed.

## How it works

| File | Job |
|---|---|
| `core/boot.gd` | first autoload: loads the patch before any other script is read, safety catch |
| `core/updater.gd`, `core/update_info.gd` | ask, download, check, put in place; what `version.json` means |
| `ui/screens/update_note.gd`, `data/strings/update.json` | the note in the menu, its texts |
| `tools/release.sh`, `tools/release/` | make a release; `web.py` is the pretend GitHub |

- `releases/latest/download/version.json` names the version, the full version it belongs to, size and SHA-256. The patch comes from `releases/download/vX/`. https only, every redirect is checked. The game sends `User-Agent: DeadSilly-Updater` and nothing about the player.
- A full version is known by a fingerprint of its pck, not by its number alone. A patch for another one is never loaded.
- Patches lie in the game's own data folder (`user://updates/`), never next to the program: no locked files on Windows, no admin rights. A new patch gets a new name, so the one in use is not touched. Only files with the updater's names are ever removed.
- **Safety catch:** a mark is written before a patch is opened and removed when the menu has stood for a second. Is it still there at the next start, the patch is marked bad and the original game starts. The menu then offers "Try again", because closing the window while it loads looks the same as a crash. A patch that breaks only later (in a match) is not caught.
- Size and SHA-256 protect against damage, not against somebody who gets into the GitHub account: they could publish anything. Protect that account with two-factor sign-in.

## Launch options (after `--`)

- `--no-update`: no question, no patch, the original files.
- `--update-auto`: updates also where they are off (`--server`, `--headless`, `--bots`), restarts by itself while in the menu. A dedicated server that should follow the players' protocol needs it.
- `--update-url=http://127.0.0.1:PORT/owner/repo`: another source, for tests. Plain http only for this machine.

Off by itself: from source, `--server`, `--headless`, `--scenario`, `--bots`.

## Test

`tools/test.sh test_updates` (seconds). `tools/update_check.sh` (three minutes): real builds, updates, skipped versions, dead and slow servers, wrong checksums, crashing patches, updated and old copies playing together. `--keep` uses its builds again.

Never started on Windows: the restart, the patch over the Windows program and the safety catch there are only written, not seen.
