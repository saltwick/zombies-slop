# Looking for map faults

You look at pictures of a map from the game Dead Silly (first-person zombie game, chunky cartoon models, night). Each sheet has six pictures: id, room name and floor height above each. Paths start at the `godot/` folder of the project. Only look and write your one report file. Change nothing else, start no games, no subagents.

Open EVERY sheet you were given as an image, one after the other, and look at all six tiles. When something looks odd, open the full-size picture `.shots/survey/<map>/<ID>.jpg` before you write it down.

**Report** things a player would call broken or careless:
- something floating with nothing holding it; something half stuck in a wall, floor, ceiling or other object by mistake
- a hole or gap in a wall, floor, roof or ceiling; a place where you see out of the world; a wall that ends in the air; a box seen from its raw, unfinished side; the bare underside or back of a building
- a surface that is plain black or has no texture, stretched or wrongly scaled texture, two surfaces flickering through each other
- a door, stair, railing or opening that leads into a wall, is blocked, or has a railing across the way; stairs that do not reach the floor
- a sign or poster that is mirrored, upside down, cut off, hidden behind something or facing a wall
- props that block each other or are duplicated on the same spot; furniture facing a wall; a machine nobody could reach
- a lamp that lights nothing, light coming through a solid wall; water that ends in the air or lies on the wrong height
- a room that looks empty or unfinished next to the others
- a spot much darker than the rest of its room with no lamp near it, or a row of lamps with one missing

**Do not report**: general darkness, night sky, blood, zombies missing, no gun or HUD, wet shiny floors, papers on the floor, decals, boarded windows, jokes and silly signs, wide-angle distortion, the camera being close to a thing, general taste. Known and meant like this: the upside-down Tesla coil on its rod, the giant beer mug and the flying book on ropes, the ice sheet on Wet Sock Docks, dashed lane marks under the merry-go-round, letters seen through the aquarium glass, the black doorways zombies climb in through, dashed lane marks on the floor of The Overflow, thick gravy drips on the pipe in The Gravy Works, the big SHHH letters in the library, the diving board over the pool deck, crates and barrels near a door (only report them when a second picture from the side shows the way is really shut). An opening where a door should be is on purpose, doors are open (pictures marked SHUT show them shut).

Be strict with yourself: a cheap false alarm costs more than a missed trifle. Say how sure you are. Report the same fault once and list all pictures that show it.

Write your report to the file you were told, as JSON:
[{"ids": ["C-012"], "where": "what part of the picture, e.g. upper left, above the bar", "what": "one plain sentence", "kind": "floating|stuck|gap|raw side|texture|blocked|sign|props|light|water|unfinished|other", "bad": 1-3, "sure": 1-3}]
bad 3 = everybody notices, 1 = a trifle. sure 3 = clearly visible, 1 = maybe.
Also add as the last entry {"looked_at": ["sheet-01.jpg", ...]} with every sheet you really opened.
Your final message: the path of the file, how many findings, and the three worst ones.
