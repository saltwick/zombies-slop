# Banned Deck (weapon id `cards`)

Decided with Sam on 2026-12-30. Wins over older docs. Everything not marked "Sam" is a starting value or my choice and may be changed after playing.

**What it should feel like:** you found the cards that were banned at school, and for forty cards you are in a duel. Random draws, your own decisions. A nod to card-duel cartoons, never a copy: own frames, creatures, names and gadget. No Egyptian look, no blade-shaped arm disk, no body parts to collect, no swirl on the back.

## Rules
- **Independent rolls (Sam, 2026-12-30).** Every eligible claw roll and slot machine gun prize has a 1 in 200 chance. Several players can carry decks at once. Prizes, dropped decks and used decks leave the odds unchanged. You can carry one deck. While you carry it you cannot roll another. A second deck stays on the floor for someone else, with a prompt explaining why.
- **40 cards, then gone (Sam).** No ammo power-up, bench, perk, mod or glow-up refills it, except Heart of the Cards. The last card played and settled: the gadget falls apart and the slot is free. No tier or magazine bonus adds cards.
- **Three cards in the hand, four after a wash (Sam, 2026-12-30).** Fire plays the front card, aim switches to the next one. A played card is replaced from the deck after .8 s. The draw is random, playing is a choice. No menu, no pause, hand stays when I change weapons.
- **Three kinds (Sam):** creatures fight for me, tricks happen at once, traps lie face down until a zombie steps on them.
- **Big creatures cost two small ones (Sam).** Two of MY small creatures that are out are swallowed, where the big one appears. Hall Monitors, bunny packs and the risen of Second Opinion count as small. Not enough out: the card goes under the deck, the next one is drawn, nothing else is lost. The front card shows whether it can be played now. So a hand never locks.
- **Five pages of The Lease (Sam).** A drawn page goes beside the hand by itself, takes no hand place, and the next card is drawn at once. The fifth: The Landlord comes for everything on the map (boss: at most his `boss` share). After a refill (Heart) the pages are back in at the earliest 3 rounds after he came.
- **It stays my own thing (Sam: no "everyone notices").** No big card for my friends, no announcer, no shouted line to the others. They see the gadget on my arm, the creatures and the effects.
- No creature, trap or trick hurts or blocks a player.

## The 40 cards
| Card | Kind | How many | What |
|---|---|---|---|
| Dust Bunnies | small creature | 7 | a pack counts as one. Hops along with me up to 20 s, then runs at zombies and goes bang; so there is time to give it for a big one |
| Hall Monitor (new) | small creature | 7 | stands in the way for 15 s, zombies near him go for him first, holds a few hits |
| Mothilda, Kettle Wyrm, Gary | big creature | 2 each | as now, clearly stronger: they cost three cards |
| Welcome Mat | trap | 4 | as now, face down |
| Parking Enforcement | trap | 3 | now a trap: clamps everybody round it |
| Overdraft | trick | 3 | draw two more, up to five or six after a wash. The hand shrinks back to three or four as I play |
| Second Opinion | trick | 2 | as now |
| Unpaid Power Bill | trick | 2 | as now |
| Two For One (new) | trick | 1 | melts two of my creatures into one that does both, twice as long. First pair with its own look: Mothilda + Kettle Wyrm = flying kettle moth. Every other pair: the bigger one wearing the other |
| Page of The Lease | page | 5 | see above |

## Gun Wash
**Still Banned (Sam, 2026-12-30).** The Gun Wash deals one more card right away from the same 40. The hand holds four and Overdraft can bring it to six. A pending draw keeps its deadline. A page still files itself before the next card is dealt. Creatures stay longer and hit harder, and traps are bigger (the `2` values in data/cards.json).

## Glow-ups (only offered while I carry the deck, x4 weight like spells)
- **Stacked Deck (Sam: good cards more likely), spicy.** A deck that is used up shows every card once, so luck in the order alone would change nothing. Therefore: 6 of the weakest cards left (mats and bunnies first, never below what the big ones need) become good ones (big creature, Power Bill, Overdraft, Second Opinion, Two For One), and good ones are twice as likely to be the next draw. Also after every refill.
- **Heart of the Cards (Sam), unhinged and very rare:** about 1 in 12 unhinged offers while I carry the deck. At the start of every round the deck is whole again, hand kept. An empty deck then waits on the arm instead of falling apart. That is how it can stay for the whole game.
- Buy One Get One repeats every fourth successful play of that deck. Show Off credits the player who played the card.

## The gadget (Sam: our own arm gadget as a nod)
**The Lunch Tray.** A dented school lunch tray strapped to the left forearm with rubber bands and a belt. A lunch box at the wrist holds the deck. When taken out the tray flips open with a clack and spring clips hold the hand, five small bulldog clips on the edge fill with pages of The Lease. The right hand plucks a card, slaps it down, throws it or lays it face down. Stickers, scratches, a confiscation tag. Cards left = readable on the lunch box, also in the HUD's ammo place. Others see it on my arm. Still Banned: polished tray, gold rubber bands.

## Names
Weapon **Banned Deck** (Sam), washed **Still Banned**. Texts plain and short; Gemini Neon goes over them at the end.

## Implementation notes, 2026-12-30

**Multiple decks and the larger washed hand are Sam’s decisions of 2026-12-30.** The host keeps one `sim/deck.gd` object per physical deck. `sim/cards.gd` indexes held decks by player and dropped decks by drop ID. The hand sizes and Overdraft limits live in `data/card_rules.json` as `hand`, `hand2`, `max_hand` and `max_hand2`. The number on the lunch box includes the hand and excludes filed pages. The holder receives the hand, selected draw number, page count, remaining count and playability. Draw numbers are unique across all trays, including two copies of the same card. Other players and floor models see only anonymous backs in the current hand size. Aim changes the front locally. Fire includes the draw number and card id. A forged or repeated play cannot consume the next card. A reconnect restores the hand. Switching guns keeps the order and any draw in progress. Replacing the deck or bleeding out leaves it on the floor for 120 seconds, including its hand, pages and upgrades. A permanent disconnect also drops the tray. Expiry and arena entry discard the affected floor decks. Arena entry clears active effects and keeps carried decks.

A blocked big creature or fusion cycles immediately, for free. There is one end condition the original rules did not cover. If every remaining card needs creatures, no pending effect can supply them and the holder has no Heart, the attempted card fizzles. The other cards stay. This avoids cycling an impossible last hand forever. The tray breaks after the final play settles. A trap or creature already out can finish after the slot opens.

Heart keeps the hand, including an oversized hand, and starts the other cards afresh. If The Landlord came in round N, the next two refills substitute three Power Bills and two Second Opinions for his pages. Round N + 3 can include all five. Stacked Deck changes the cards still in the pile, with at most six conversions if there are few weak cards left. It reserves two small creatures per big creature before rolling any new big one. Buy One Get One counts plays on the physical tray. Its repeat runs after 0.4 seconds without paying again if the same player still holds that deck. Pages and failed plays do not count. Repeated fusion still needs a pair. Show Off uses special weapon kill credit.

A fusion prefers Mothilda and the Kettle Wyrm, then the larger creatures. Both attacks run for twice the longer remaining lifetime. They count as one creature. The smaller creature becomes a hat outside the kettle moth pairing. A pair of packs wears smaller bunnies. Each boss keeps the normal per-hit limits. Each physical deck can deal up to 45% of that boss’s health in direct card damage across refills and changes of owner. A delayed attack keeps its original player and source deck. Sacrifices and fusion use only the player’s own creatures. Two players can call The Landlord at once. Both visits share the map’s per-tick target budget. The map-wide limits on summons and traps still apply. Other weapons, independent spell damage and secondary effects are outside that total.

### Odds

The claw and the slot machine's gun prize both use a separate 1 in 200 roll. Only a deck in the rolling player’s inventory removes it from that player’s pool. A seeded test produced 149 in 30,000 rolls. Heart has base weight 1, multiplied by 4 like a carried spell. Its offer target is 4/48. At each of three draws the host adjusts its weight against the remaining eligible pool so the chance per draw is 1 − (11/12)^(1/3), about 2.86%. The chance of missing all three is 11/12. This applies to fresh unhinged offers while eligible. Rerolls can exclude a previous choice. In 2,400 offers per loadout the tests saw 203 without spells and 174 with Fireball and Ice Wall.

### Range comparison

Run `godot --headless --path . res://tests/deck_bench.tscn` from the Godot folder. Mean kills in 50 seconds across 16 seeds per cell, with stationary walkers at 4 to 10 metres topped up once a second. The unwashed deck bot attempts one card every 0.8 seconds. All 96 decks used all 40 cards. The epic washed M60 fires at 560 rpm, reloads in 4.6 seconds, hits 90% of shots and has a 50% chance each of a headshot and of a second body hit on a connecting shot. Neither side has perks or glow-ups.

| Round | Deck, 4 walkers | M60, 4 walkers | Deck, 16 walkers | M60, 16 walkers |
|---|---:|---:|---:|---:|
| 10 | 144.50 | 161.12 | 522.81 | 206.25 |
| 20 | 144.50 | 57.88 | 522.81 | 57.25 |
| 30 | 114.38 | 16.25 | 377.06 | 16.06 |

This measures how quickly each can clear a replenished group. Tight crowds favour the area attacks. Stationary walkers understate the value of traps and protection. Actual rounds have travel time, spawn limits and a mix of enemies.

### Reproduction

Use `tools/test.sh deck`, `tools/test.sh toys_cards` and `tools/test.sh toyclient` for the main checks. Run `tools/run.sh --dev --scenario=deck --duo --port=34792 --res=1280x720` with a second `tools/run.sh --dev --scenario=deck --to=localhost:34792 --port=34793 --res=1280x720`. Add `--look=dark` to both for the second look. The scenario stages a legal 40-card order, plays it by input, checks the slot release and uses a fresh developer copy to show Heart on the next round. The duo also checks the washed four-card hand and six-card Overdraft on the arm and floor. Add `--hands` to both commands for just these checks and use `--res=960x540` for small screens. The optional `--film` flag records frames under `.shots/deck/`.
