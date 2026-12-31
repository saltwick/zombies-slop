# Controller

## Action inventory

* Move forward, back, left and right. Look left, right, up and down. Sprint, jump, mantle, slide, steer rides and stand up.
* Fire, aim or block, reload, knife, cook and throw a grenade, draw guns 1–3 or the knife, next and previous gun, inspect. Fire and aim also work the gloves and cycle spectators.
* Blip, three independent spell slots, charge, channel, place and turn a wall. The wheel selects a gun or puts a spell, grenade or knife in hand. A tap returns to the last gun.
* Use, buy, keep, hold to work, revive, open a page, ride and play machines. Spell slots also replace spells and mods, share a crate or take a refund.
* Honk, dance, call for help, score and planner, chat, pause. Choose cards 1–3, hide or show, reroll.
* Navigate, select, cancel, change tabs, scroll, adjust values, enter text and change bindings. The same menu controls cover solo, map and difficulty, hosting, joining, lobby, name and colour, shops, spell order and results.

## Default layout

Button names here use Xbox positions. Hold the magic button **first** for a pair. The second button starts the action immediately and releasing it ends the action, even if you let go of magic first.

| Control | Action | Why |
| --- | --- | --- |
| Left stick, click | Move, sprint | Small tilts walk slowly. Swap sticks in settings. |
| Right stick, click | Look, quick knife | Melee without letting go of aim. |
| RT / LT | Fire / aim | Also the two hands, guard, turn a wall and change spectator. |
| A / B / Y | Jump / slide / next gun | Immediate presses, even in a fight. |
| X | Tap to reload or reroll, hold to use | A short reload press cannot spend points. Keep holding for repairs, revives, valves and shop pages. |
| RB | Grenade | Hold to cook, release to throw. |
| LB + RT / RB / left click | Spells 1 / 2 / 3 | Keep both thumbs on the sticks while aiming or charging. LT stays free to turn a wall. The first two also share or return a prize. |
| LB + right click | Blip | Aim with the same thumb, release to go. |
| Left / up / right / down | Wheel / help / honk / show cards | The look stick points around the wheel. Tap left for the last gun. |
| Left / up / right with cards open | Pick left / middle / right | Only while the offer is up. Down hides it. |
| LB + left / up / right / down | Gun 1 / 2 / 3 / knife in hand | Direct access in one group. |
| LB + Y / B / A / View | Previous gun / inspect / dance / chat | Less frequent actions leave the face buttons free. |
| View, Menu | Hold for score, pause | Use on the score page between rounds to plan. |
| D-pad or left stick, A / B | Move, accept / back | Fixed menu controls keep settings reachable after a remap. Select a text field to type or paste. |
| LB / RB, LT / RT in menus | Tabs, previous / next control | Triggers also reach buttons in uneven grids. |

The controller page keeps its two binding slots and reset separate from Keys. Assign the same button to reload and use for tap and hold. With separate buttons each acts at once. The game has a slide with its own speed and time limits, no separate standing crouch.

## Remap and test

Open Settings → Controller. Pick a box and press a button, a trigger, a stick click or a pair. Wait six seconds to cancel. X removes an extra binding. Moving the magic button exchanges it with the one it takes so both stay usable. Changing button names only changes the symbols. Use that choice when a driver reports a different model.

The sticks have separate radial dead zones. Look speed is in degrees per second at full tilt. Aim speed scales both axes. Aim help slows stick turns by 22% within about five degrees of a visible zombie, up to 35 metres. It never moves the view by itself.

From the Godot folder, run `tools/test.sh test_controller` for raw input tests. Use a fresh data directory for the scenarios because they exercise saved bindings, player names and colours. Run each on its own with the window in focus.

```sh
export XDG_DATA_HOME="$(mktemp -d)"
tools/run.sh --scenario=controller --seed=14 --res=1280x720 --quality=low
tools/run.sh --scenario=controller_join --seed=14 --res=1280x720 --quality=low
```

The solo host grants points and spells, places the player at stations and ends the match. Player input comes through Godot's joypad events. The join run starts its own second player on loopback port 8382. Check real hardware for driver button names, stick wear, vibration, comfort and live unplugging.
