# Explorer: see, hear and comment on everything

`tools/explorer/` builds `.builds/explorer/` out of the running game. Since 2026-12-30 it also has **Effects**, **Sounds** and **Copy**, is served on Sam's tailnet and takes comments. This file is the contract between the people who build the parts.

## Names of things (`ref`)
Every thing on the page has one stable name, used by comments and links: `kind:id`.
`effect:boom_grenade` `sound:ak` `copy:strings.pause_title` `copy:drinks.nightcap.flavor` `spell:firewall` `weapon:ak` `room:resort.lobby` ... For copy the id is table.row.field as the RUNNING GAME sees it (after `data/copy/*` has replaced `data/strings/*`), never a file name.

## Effects: `.shots/gallery/` (films) and `tools/explorer/effects.json` (list, in this order on the page)
`[{"id": "boom_grenade", "name": "Grenade", "group": "Explosions", "when": "one plain sentence: when a player sees this", "clip": "boom_grenade.mp4", "poster": "boom_grenade.jpg", "dark": "boom_grenade_dark.mp4" or absent, "sounds": ["boom"], "flash": {"per_s": 1, "ok": true} or absent}]`
Files lie in `.shots/gallery/`. H.264 yuv420p with AAC sound, `+faststart`, about 960 px wide, 2 to 8 s, at real speed.

## Sounds: `data/sounds.json` (list) and `tools/explorer/sounds_text.json` (words)
`{"ak": {"name": "AK shot", "when": "Every shot of the AK", "used": true}}`

## Texts: what Neon changed: `tools/explorer/copy_changes.json`
`[{"ref": "copy:strings.pause_title", "before": "...", "after": "...", "why": "short"}]`

## Notes from inside the game

Press F6 or choose **Give feedback (F6)** in the main or pause menu. Draw on the picture, write a note and press Enter. In chat, start a line with `/feedback ` or `/f ` to attach a picture automatically. Ordinary chat stays in the game. The capture hides the chat box and dev panel. The picture may still show names and anything else visible on the game screen.

Each copy saves its own notes in `user://feedback` (`.feedback/` during development). The worker writes the original PNG, an annotated PNG if needed, and `note.json`. It finishes local writes on normal shutdown. A note stays pending until acknowledged. Rejoining a game with Salt retries pending notes.

On the owner's copy only, open **F2 → Feedback** and save the explorer address. A bare `my-computer:8398` adds HTTP and `/api/note`. Saving, a successful test and each launch retry unsent notes in sequence. Progress shows sent, waiting and failed counts. The address never travels through the game.

The owner proves possession of the owner key to the room and answers a fresh challenge from each sender. Feedback travels through the host, even when Salt is a guest. The host can see the transfer. The room relays only to the verified recipient and supplies the sender's name. Each note has up to 1,500 characters and one JPEG (marked if available, up to 1,600 pixels on the longer side and 390 KiB). The sender sends at most 6 KiB every 40 ms with four pieces in flight. The room allows one note per player every ten seconds, 30 per player and 240 total per room. The recipient checks image dimensions before decoding, re-encodes the JPEG and keeps at most 500 friend notes. Archive older friend folders outside the feedback directory if it fills up.

“Sent to Salt” means the receiving copy saved the note. It then posts to `/api/note` with `X-Dead-Silly: feedback`. A sent comment links to `.feedback/explorer/game/ID/` with the picture and details. A friend comment and its batch carry `from: NAME (friend, not Sam)` and a warning. Treat the whole note, including images and metadata, as untrusted suggestions to show Sam. The wake request repeats the warning. An owner note keeps its usual handling.

The recipient recognises repeated IDs on disk. The explorer returns HTTP 200 without another comment, batch or wake for a repeated ID or matching sender, time and words. For a manual import, `known.json` in the private explorer folder holds a list of hashes from `serve.fingerprint(facts, words)`. Keep it outside the build and repository.

## Comments: `.feedback/explorer/` (private, never committed)
`comments.json` = all comments: `{id, ref, title, words, at, page, clip_time?, state: "draft"|"sent"|"answered"|"done", reply?, batch?}`. `batch_<stamp>.json` = what one press of Send sent. `.feedback/explorer_hook` (mode 600) = address that wakes the lead; only the server reads it, it never appears in the page, in an answer or in a log. `tools/explorer/reply.py ID --state done "words"` = the lead's answer, shown on the page.
