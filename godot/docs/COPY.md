# DEAD SILLY: Copy & Voice Guide

## Voice in one sentence
Tired British hotel staff trying to stay polite while a condemned water-park resort fills up with the undead.

Dry, warm, short, and specific. Jokes aim at ourselves, hotels, paperwork, plumbing, and silly guns—never at real people, groups, appearances, or tragedies.

## Core rules

1. **Clarity first, joke second (or not at all).** Prompts, HUD labels, and rules say what the button does immediately. A player being chased by a Big Lad will not parse a riddle to find the revive key.
   - **Good:** `Wash your {name}` · `Sit down (earn points while friends work)` · `Order {name}: {desc}`
   - **Bad:** `Give {name} a lovely bubble bath of destiny` · `Embrace corporate apathy on this upholstered throne`

2. **British spelling and everyday British vocabulary.** Use `flavour`, `colour`, `metre`, `centre`, `behaviour`, `neighbour`, `apologise`, `sweets`, `lift`, `bin`, `rubbish`, `queue`, `trolley`, `storey`, `draught`, `grey`, `loo`/`toilet`.
   - **Good:** `Hard boiled, slightly linty, and technically wrapped.` · `Three storeys of damp fibreglass stairs.`
   - **Bad:** `Drops candy on the sidewalk near the elevator.`

3. **No exclamation marks unless a character is shouting.** Pool tannoys, signs, tooltips, awards, and flavour lines stay flat and deadpan. A full stop hits harder than three exclamation marks.
   - **Good:** `Management apologises for the steady increase in biting.` · `Gross Misconduct`
   - **Bad:** `WATCH OUT! The dogs are coming!!` · `Tax fraud!`

4. **Never use "It's not X, it's Y" (or close cousins).** Also vary sentence shape: mix terse fragments, polite notices, bureaucratic phrasing, and short dry observations so lines do not blur together.
   - **Good:** `Two sugars, splash of milk, forty minutes over schedule.`
   - **Bad:** `It's not just a rifle, it's a lifestyle.` · `Less a gun, more a complaint.`

5. **No expiring memes, no pop-culture quotes, no other games.** Avoid internet slang that will age in a year ("left the chat", "skill issue", "geode maxxing", "weird flex"), film/TV quotes, and every item flagged in `docs/IP_AUDIT.md` (no Dishonored/Void/whale oil/runes, no CoD box/Perk-a-Cola/Pack-a-Punch/Max Ammo/Fire Sale, no CS skins/knives, no Fortnite llama, no One Piece rubber fruit, no Fallout mini-nuke, no Skyrim).

6. **Keep swearing at or below "bum".** Mild silliness fits cartoon horror comedy; real profanity breaks the polite-hotel contrast. Exception: names Sam chose himself (`Burn Shit`).

7. **Flavour vs description (`CONTENT.md` section 1).**
   - `desc` is plain, exact, and pulls numbers through `{placeholders}` (`{0.add}`, `{0.mul~}`, `{k%}`)—never hand-typed numbers that can drift out of sync with data.
   - `flavor` is at most 90 characters, never repeats `desc`, and never invents an effect the item does not have.
   - **Good (`pistol` flavour):** `Found behind the boiler. Still has half a coat of paint and a lot of nerve.`
   - **Bad (`pistol` flavour):** `Weak starter pistol that shoots 35 damage bullets and gives zombies rust poisoning.`

8. **No em dashes or en dashes.** Use a comma, a colon, or a second sentence instead.

9. **One word for one thing everywhere.** Call them `spells` (not `abilities` or `bad ideas`), `perks` (not `snacks`, even though they come from `snack stalls`), `glow-ups` (not `perks`), `Claw Machine` (not `box`), `Unattended Luggage` (not `case`), `Emergency Banana` (not `Golden Spanner`), and exact weapon names rather than nicknames.

10. **No dev jargon in player text, and no hard-coded `the` before `{name}`.** Never write `"the original game"`, `"verbs"`, or `"Power ="`. Use `"Take {name}"` rather than `"Take the {name}"` because items like `The Reheater` already carry `The`.

---

## Existing names & descriptions worth changing

Do not apply these without lead sign-off; IDs stay unchanged everywhere.

| File & entry | Current text | Why change it | Suggested direction |
|---|---|---|---|
| `data/renames.json` (`misc.item.golden_banana`) & `data/strings/shop.json` (`prompt_banana`) | `"Golden Spanner"` vs `"Golden Banana"` | Contradicts `DESIGN.md` (2026-12-30), `ui.json`, and `glowups.json`, which all use **Emergency Banana**. | Standardise on `"Emergency Banana"` across all files. |
| `data/weapons.json` (`violet`) & `data/renames.json` | `"Violet Behavior"` | American spelling (`Behavior`). | `"Violet Behaviour"` |
| `data/weapons.json` (`rifle` `pap_name`) & `data/renames.json` | `"Skill Issue"` | Dated internet slang; likely to age poorly. | `"Written Warning"` or `"Final Notice"` (fits `Jobsworth Carbine`). |
| `data/weapons.json` (`inlaws` `pap_name`) & `data/renames.json` | `"Thanksgiving Dinner"` | US holiday clashes with the British resort voice. | `"Sunday Roast"` or `"Christmas Dinner"` |
| `data/zombies.json` (`llama` `desc`) | `"A giant evil party llama."` | Still says `llama`; `IP_AUDIT.md` & `DESIGN.md` changed Sugar Crash to a piñata donkey-bull. | `"A giant angry piñata donkey full of sweets."` |
| `data/powerups.json` (`firesale` `desc`) | `"Boxes everywhere, 10 points each."` | Still calls the Claw Machine a box. | `"Claw Machines everywhere, 10 points each."` |
| `data/powerups.json` (`gum` `name` & `desc`) | `"ELASTIC PICKLE"` / `"stretchy arms"` | Pickup name still says pickle while weapon is `Noodle Arms` (pool noodles). | `"NOODLE ARMS"` or `"POOL NOODLES"` so pickup matches weapon cleanly. |
| `data/mods.json` (`pinata` `desc`) | `"...drop candy: 30 points..."` | American `"candy"` instead of British `"sweets"`. | `"...drop sweets: 30 points..."` |
| `data/gloves.json` (`plain` `desc`) | `"Smells like work."` | Flavour line sitting in the mechanical `desc` slot. | `"No bonus. Standard issue."` |
| `data/cards.json` (all 10 `desc` fields) | Duplicates of `joke` (e.g. `"Under your bed since 2009. Now armed."`) | `desc` should state what the card mechanically does; jokes belong in `flavor`. | Write plain mechanical `desc` lines (count, radius, effect) for each card. |
| `data/glowups.json` (`everything_gun`) | `"Everything, Everywhere, On This Gun"` | Close to the film title *Everything Everywhere All at Once*. | `"Over-Engineered"` or `"Kitchen Sink Build"` |
| `data/glowups.json` (`weird_flex`) | `"Weird Flex"` | Dated meme phrase. | `"Unusual Kit"` or `"Off-Menu Equipment"` |
| `data/glowups.json` (`high_ground`) | `"High Ground, Low Morals"` | Echoes the Star Wars "high ground" meme. | `"Balcony Rates"` or `"Mezzanine Advantage"` |
| `data/glowups.json` (`thunder_thighs`) | `"Thunder Thighs"` | Body-shape idiom; breaks the rule against jokes aimed at looks. | `"Heavy Footfall"` or `"Downstairs Neighbour"` |
| `data/glowups.json` (`big_game`) | `"Big Game Haunter"` | Ghost pun feels slightly off-theme for a damp resort. | `"VIP Removal"` or `"Big Tippers"` |
| `data/schools.json` (`toon.ups.rubber`) | `"Rubber Bones"` | Uses `"rubber"`, which `IP_AUDIT.md` removes from player-facing text. | `"Bouncy Knees"` or `"Foam Padding"` |
| `data/spells.json` (`boxing_glove`) | `"Long Arm of the Lol"` | `"Lol"` feels dated and off-voice compared to hotel deadpan. | `"Spring Cleaning"` or `"Check-Out Punch"` |
| `data/house_rules.json` (`double_boxes`) | `"Buy One, Get One Box"` / `"Twice as many boxes..."` | Still says `box` instead of `Claw Machine`. | `"Buy One, Get One Claw"` / `"Twice as many Claw Machines..."` |
| `data/difficulty.json` (`_meta`) | Mentions `"llama"`, `"mystery box"`, `"hound"` | Leftover pre-audit wording in dev/UI labels. | Update labels to Sugar Crash, Claw Machine, and Bad Dogs. |
| `data/renames.json` (`misc.gum.eat.3`) | `"Your elbows have left the chat."` | Dated meme phrasing; avoid merging this line. | Use the pool-noodle replacements in `data/copy/strings.json`. |
