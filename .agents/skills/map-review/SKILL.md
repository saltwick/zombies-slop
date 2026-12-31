---
name: map-review
description: Check the Dead Silly maps for visible faults with pictures. Takes a small set of screenshots that covers nearly the whole map, has cheap models (Gemini Helium) look through them, sorts real faults from false alarms, and repairs them. Use after changes to maps, rooms, props, signs, doors, lamps or world drawing code, before a release that touches maps, or when asked to look for map bugs, floating or clipping things, holes or dark spots.
---

# Map review

Pictures of the whole map, cheap eyes on all of them, your own eyes on what they flag, then repairs at the cause. Run everything from `godot/`. The maps are `classic` (Gallows Court), `big` (Pier Pressure) and `resort` (Soggy Bottom Resort).

Looking is free to do. Repair only if you were asked to, or if the faults come from your own change. Otherwise report them.

## 1. Take the pictures

```
tools/maps/survey.sh all            # or one map; --seed=N for another layout
```

Needs a display and `uv`. About half a minute to a minute for each map. Run at most two games at once. Results land in `.shots/survey/<map>/`: single pictures, sheets of six, `index.txt` with every camera place and the share of the surface covered. How it chooses the places: `docs/MAPS.md`, "Surface survey".

**Before you repair anything, keep the old pictures.** A new survey replaces them, and without them nobody can prove what changed:

```
cp -r .shots/survey .shots/survey_before
```

If `survey_before` exists already, look what it belongs to before you replace it.

## 2. Let cheap models look

```
tools/maps/survey_reports.py split 13    # ready tasks, about 13 sheets for each reviewer
```

Start one reviewer for each task it prints, all at once, with the text exactly as printed. Do not tell them what you expect to find. Their rules are in [reviewer.md](reviewer.md).

Use **Gemini Helium**. It has to be cheap, there are about 100 sheets.
- In T3 Code (from Claude, Codex or Antigravity): `delegate_task` with provider `antigravity`, model `gemini-helium`, role `review`. Do not wait or poll, each one wakes you.
- Antigravity on its own: its subagents, or `agy --model <Helium> -p "<task>"`. `agy models` lists the exact names.
- No Helium: say so and ask before you use another model. Do not quietly take an expensive one.

Then:

```
tools/maps/survey_reports.py merge       # .shots/survey/findings.txt and flagged-NN.jpg
```

It says who gave no report or skipped sheets. Send those again before you go on.

## 3. Decide what is real

Look at every `flagged-NN.jpg` yourself. A reviewer's "sure 3" is an opinion, not proof. For a doubtful one take a picture from another side, with the numbers from `index.txt`:

```
tools/maps/survey.sh shot resort 73,9.65,25,-135,0 name      # x,y,z,yaw,pitch; --closed for shut doors
```

Usual false alarms:
- A wide camera makes two things far behind each other look joined. A crate "blocking" a door was two metres in front of it. A side view settles it.
- A stair "into a wall" that turns at the top, a railing "across" a diving board that stands next to it.
- Something the survey itself leaves out. A "hole" in a wall was the mouth of the big slide, which the survey did not draw. Fix the survey then, not the map.
- Meant like this. Those are listed in reviewer.md. Add to that list when one turns up again.

## 4. Repair the cause

Sort the findings by cause before you touch anything. In the first round 128 findings came down to about eight rules in `world/view/`: door leaves, stair rails, hanging strings, waterfront edges, signs, skyline houses, sea, boss room. Fixing one rule repaired a dozen places on three maps and on layouts nobody took pictures of.

Do:
- Fix the rule that places the thing. Fix a single place in `rooms.json` or the map only when that place alone is wrong.
- Move a thing that has no room. Look further along the same wall or ceiling.
- Give hanging things something to hang on: a post, a rope, a bracket.
- Edit the source of generated files (`tools/maps/src/`, `tools/blender/`) and build them again.

Do not:
- **Do not make a finding go away by leaving the thing out.** "No free spot, skip it" took lamps off walls in several rooms. No finding was left, but the rooms were dark. Count what gets placed before and after.
- Do not change where people and zombies can walk, or doors, prices, spawns, sight lines or the quest, for the sake of looks. No invisible walls.
- Do not move a lamp without looking at what it lit.
- Do not give every room the same part. One tall grille for all maps ended the stacked railings, but the arcade lost its pink rails and the docks their iron ones. A shared part takes its colours from the style of the room (`tools/blender/kit_styles*.py`).
- Do not add an exception for one picture id, or a layer of code for one use.
- Do not repair things that are only a matter of taste. Tell the user instead.

## 5. Prove it

```
tools/maps/survey.sh recheck resort .shots/survey_before/resort           # all old cameras, or add R-163,R-206
```

Gives `recheck/pairs-NN.jpg`, before and after from the same camera, darkest change first, and names every picture that lost more than 20% of its light. Look at those first. A door or a slide in front of the camera is harmless, a missing lamp is not.

Then, several at the same time where they do not depend on each other:
- `tools/maps/validate.sh classic|big|resort`, `tools/maps/sight.sh` after map changes, `tools/check.sh`
- the world and map tests (`tools/test.sh world`, `resort_map`, `slide`, `sight`, `shop_maps`), one name for each call
- one more survey with another `--seed`, because the layout changes every night
- frame time in a busy room before and after, under the same load

Give the new pictures to fresh reviewers once. Repairs bring faults of their own. Stop when what is left are trifles, not when the list is empty.

"All fixed" from whoever did the repairs is a claim. Check it against the pairs.

## 6. Report

Say how many pictures and how much of the surface they cover, how many findings, how many of them you looked at yourself, what was repaired, what was no fault, what is left, and what nobody checked. Show before and after for the most visible ones.

The survey does not see: small props between the samples, things under water, glass, particles, anything that moves, and corners no camera place reaches. It does not replace walking through the map.
