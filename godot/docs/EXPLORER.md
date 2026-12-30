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

## Notes from inside the game (F6)
`POST /api/note` with the header `X-Dead-Silly: feedback`: becomes a sent comment with `ref: "game:MAP"` and `folder` = `.feedback/explorer/game/ID/` (`shot.jpg`, `shot_marked.jpg`, `note.json` with place, view and what is behind each mark). In the game: F2, Feedback, type the address of this page once.

## Comments: `.feedback/explorer/` (private, never committed)
`comments.json` = all comments: `{id, ref, title, words, at, page, clip_time?, state: "draft"|"sent"|"answered"|"done", reply?, batch?}`. `batch_<stamp>.json` = what one press of Send sent. `.feedback/explorer_hook` (mode 600) = address that wakes the lead; only the server reads it, it never appears in the page, in an answer or in a log. `tools/explorer/reply.py ID --state done "words"` = the lead's answer, shown on the page.
