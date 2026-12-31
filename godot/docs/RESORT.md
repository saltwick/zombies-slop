# Soggy Bottom Resort

The flagship map: a bankrupt water park hotel, three storeys and a cellar, folded round one big hall. Source `tools/maps/src/resort.map`, data `data/maps/resort.json` (generated), pictures `docs/maps/resort*.png`.

From the lobby you can see the Mezzanine through the glass. The hall beyond is 12 m high. From the pool you can see the Duck Bridge, the Skybridge and the slide. The first doors buy access to places you have already seen.

The lobby has two 500-point wall guns and four repair windows. The pool and arcade each cost 750. Upstairs the 1,000 gate buys the Mezzanine and the walk into the Spa. The shaft has no lobby stop. When the lift is open, step off the Spa into the shaft or push forward against the ladder to climb back up. The 2,250 door at the bottom connects to the Pump Room.

The main footprint is 42 × 28 cells of 2 m, with about 2,100 navigation nodes. There are 19 doors plus the optional lift door, 18 repair windows and 34 ground spawns. The 13 variant groups give 3,779,136 combinations before constraints and house rules. The validator covers 360 distinct floor plans, including combinations of broken bridges, blocked gates and the lift.

**Roof, 8 m**: D slide tower with the way into the Big Slide · y skybridge · Y rooftop bar · N neon sign · X skylight

```
#######DDD################################
#######DDD################################
#######DDD###################YYYYYYYYYYY##
#######DDD###################YYYYYYYYYYY##
#####DDDDDDDDyyyyyyyyyyyyyyyyYYYYYYYYYYY##
#####DDDDDDDDyyyyyyyyyyyyyyyyYYYYYYYYYYY##
#############################YYYY####YYY##
#############################YYYY####YYY##
#############################YYYYYYYYYYY##
##NNNNNNNNNNN################YYYYYYYYYYY##
##NNNNNNNNNNN################YYYYYYYYYYY##
#############################YYYYYYYYYYY##
#############################YYYYYYYYYYY##
#############################Y##YYYYYYYY##
#############################Y##YYYYYYYY##
#############################YYYYYYYYYYY##
#############################YYYYYYYYYYY##
#############################YYYYYYYYYYY##
```

**First floor, 4 m**: S spa · M mezzanine · g lifeguard deck · b duck bridge · G towel deck · C balcony · T staff only · f buffet landing · u staff stairs · t c h slide tower, towel run, kiddie slide

```
#############gg##############CCCCCCCCCCC##
#######h#####gg##############CCCCCCCCCCC##
#######h#####ggg##################CC##CC##
#######h#####ggg###########GG#####CC##CC##
#####tttttcccggbbbbbbbbbbbbGG#####CC##CC##
#####tttttcccggbbbbbbbbbbbbGG#####CC##CC##
#####tttttcc###############GG#####CC##CC##
#####tttttcc###############GG#####CC##CC##
#####tt###cc###############GGCCCCCCCCCCC##
#####tt###cc###############GGCCCCCCCCCCC##
#####tt###cc###############GGTTTTTTTTTTT##
#####tt###cc###############GGTTTTTTTTTTT##
##########cc###############GGTTTTTTTTTTT##
##########cc###############GGTTTTTTTTTTT##
##########cc###############GGTTTTuuuuTTT##
##########cc#################TTTTuuuuTTT##
##########cc##################fff#########
##SSSSSSSSSSSMMMMMMMMMMMMMMMM#fff#########
##SSSSSSSSSSSMMMMMMMMMMMMMMMM#############
##SSSSSSSSSSSMM###########################
##SSSSSSSSSSSMM###########################
##SSSSSSSSSSSMM###########################
##SSSSSSSSSSSMM###########################
##SSSSSSSSSSS#############################
##SSSSSSSSSSS#############################
##SSSSSSSSSSS#############################
```

**Ground, 0 m**: O lobby · A arcade · w laundry landing · H wave pool · R lazy river · B ballroom · K kitchen · F buffet

```
##RRRRRRRRRRRHHHHHHHHHHHHHHHHBBBBBBBBBBB##
##RRRRRRRRRRRHHHHHHHHHHHHHHHHBBBBBBBBBBB##
##RRRRRRRRRRRHHHHHHHHHHHHHHHHBBBBBBBBBBB##
##RRRRRRRRRRRHHHHHHHHHHHHHHHHBBBBBBBBBBB##
##RRRRRRRRRRRHHHHHHHHHHHHHHHHBBBBBBBBBBB##
##RRRRRRRRRRRHHHHHHHHHHHHHHHHBBBBBBBBBBB##
##RRRRRRRRRRRHHHHHHHHHHHHHHHHBBBBBBBBBBB##
##RRRRRRRRRRRHHHHHHHHHHHHHHHHBBBBBBBBBBB##
##RRRRRRRRRRRHHHHHHHHHHHHHHHHBBBBBBBBBBB##
##RRRRRRRRRRRHHHHHHHHHHHHHHHHBBBBBBBBBBB##
##RRRRRRRRRRRHHHHHHHHHHHHHHHHKKKKKKKKKKK##
##RRRRRRRRRRRHHHHHHHHHHHHHHHHKKKKKKKKKKK##
##RRRRRRRRRRRHHHHHHHHHHHHHHHHKKKKKKKKKKK##
##RRRRRRRRRRRHHHHHHHHHHHHHHHHKKKKKKKKKKK##
##RRRRRRRRRRRHHHHHHHHHHHHHHHHKKKKKKKKKKK##
##RRRRRRRRRRRHHHHHHHHHHHHHHHHKKKKKKKKKKK##
##RRRRRRRRRRRHHHHHHHHHHHHHHHHFFFFFFFFFFF##
##wwAAAAAAAAAOOOOOOOOOOOOOOOOFFFFFFFFFFF##
####AAAAAAAAAOOOOOOOOOOOOOOOOFFFFFFFFFFF##
####AAAAAAAAAOOOOOOOOOOOOOOOOFFFFFFFFFFF##
####AAAAAAAAAOOOOOOOOOOOOOOOOFFFFFFFFFFF##
####AAAAAAAAAOOOOOOOOOOOOOOOOFXXFFFFFFFF##
##AAAAAAAAAAAOOOOOOOOOOOOOOOOFXXFFFFFFFF##
##AAAAAAAAAAAOOOOOOOOOOOOOOOOFFFFFFFFFFF##
##AAAAAAAAAAA##OOOOOOOOOOOOOO####FFFFFFF##
##AAAAAAAAAAA##OOOOOOOOOOOOOO####FFFFFFF##
```

**Cellar, -4 m**: L laundry · P pump room · V lift · w e stairs

```
##LLLLLLLLLLLPPPPPPPPPPPPPPPP#############
##wwLLLLLLLLLPPPPPPPPPPPPPPPP#############
##wwLLLLLLLLLPPPPPPPPPPPPPPPP#############
##wwLLLLLLLLLPPPPPPPPPPPPPPPP#############
##wwLLLLLLLLLPPPPPPPPPPPPPPPP#############
##LLLLLLLLLLLPPPPPPPPPPPPPPPP#############
##LLLLLLLLLLLPPPPPPPPPPPPPPPP#############
##LLLLLLLLLLLVVPPPPPPPPPPPPPPeeee#########
##LLLLLLLLLLLVVPPPPPPPPPPPPPPeeee#########
```

## Areas

"Loop" is where you run in circles, "camp" where you can hold still, "but" is what breaks the camp.

| Area | Landmark, accent | Loop | Camp, but | Why come back late |
|---|---|---|---|---|
| Lobby | reception desk, gallery glass and key rack | around the counter | four repair windows cover both sides | starter ammunition and stairs to the Spa |
| Wave Pool | giant duck, Duck Bridge, mushroom shower; blue | pool edge (80 m), or deck, bridge, deck, stairs | Duck Bridge, but both ends are open and the rails have gaps they climb | portal, shrine, sprint perk |
| Lazy River | the ring of water, slide tower with its bulb arrow, flamingo behind the wall; green | the river itself (80 m) | slide tower, but stairs and Towel Run meet there, and they crawl up the slide | altar, goose, mana |
| Arcade | giant joystick, two rows of cabinets; purple | round both rows (40 m) | cabinet tops, but zombies climb up | speed perk, box, toilet, three slot machines, altar |
| Spa | Golden Duck, plunge pool, wooden tubs; salmon and wood | round the pool (36 m) | corner by the bench, but two windows face it | bounce perk, bench |
| Ballroom + Balcony | wedding fountain, chandelier, neon heart; burgundy and parquet | round the dance floor (52 m), or balcony and stairs | balcony corner, but there are gaps on both sides | dials, juggernaut, altar, crossbow |
| Kitchen + Buffet | two cooker islands, cream tiles, avocado green buffet and ALL YOU CAN EAT | round either island or through both arches | hood top, but they climb it | double tap, box, AK, altar |
| Staff Only | locker row, punch clock; nicotine yellow and mint | round the washers (24 m), longer via the balcony and buffet once bought | top of the staff stairs, exposed to the roof and the landing | bench, way to the roof |
| Rooftop Bar | pool under parasols, neon cocktail; night blue | round the pool and the skylight (52 m) | far south east corner, but no exit there: worst place to be late | altar, minigun, luck, the bar's next drink |
| Laundry + Pump Room | giant washer, lavender tiles; red and yellow boiler, two pump sets, rust orange | figure of eight round the two blocks (48 m), washers (36 m) | wall by the lever, but they come round the blocks from both sides | power, altar, bench |

**What the resort sells**: the counter on the roof (`roof_bar`) pours one of eight drinks and turns to another after each sale. Token Effort has two slot machines by the lobby corner and one next to the toilet; five points a pull for nothing, one in 500 breaks and throws loot across the carpet. Numbers and rules: CONTENT.md, section 13.

For power behind the wedding stage, go via the Wave Pool and Ballroom for 2,000. For the pumps, the Arcade, Laundry and west pump doors cost 750, 750 and 1,000. The west gate encloses the entire stair landing, including the old blind corner. The Wave Pool, Kitchen and east pump route costs 3,250. The gun wash needs power. Revive has moved to the Arcade, the tutor to the Spa and the first box site to the Laundry. Grenade pegs are in the Arcade, Wave Pool and Ballroom.

### Which routes cost points

- The Ballroom includes its stairs, balcony and drops to the dance floor. The Kitchen includes both Buffet arches, the service landing and the east cellar stairs. Those free routes keep two ways around the furniture when a crowd fills one aisle.
- Each entrance to Staff Only costs 1,000. The Towel Deck, Ballroom Balcony and Buffet landing each have a separate door. The grille above the west arch gives a sightline for a Blip once both sides are accessible. The 1,500-point Staff Stairs door buys the Rooftop Bar. The stairs open directly onto the roof, with a second route via the Skybridge.
- The lower Slide Tower and Towel Run belong to the Lazy River. A 1,000-point door at the top buys the Wave Pool side, including the Big Slide and Skybridge. Their drops stay useful even if the tube jams. The tall guards prevent a reverse drop to an unpaid River, Ballroom or Buffet.

## Blip lines

These shortcuts require access to both ends. The shortcuts and the closed lobby boundaries are checked by `tests/test_resort_blip.gd` with the client's own aiming. 14 m is what everybody has.

| Line | Shortest | Needs |
|---|---|---|
| Pool deck to the Towel Deck | 5 m | |
| Towel Deck to the Skybridge | 5 m | |
| Dance floor to the Balcony | 5 m | |
| River bank to the Towel Run | 2 m | |
| Deep end to the pool side under the Big Slide | 3 m | |
| Buffet to the extractor hood | 4 m | |
| Buffet to Staff Only | 7 m | |
| Up through the skylight to the roof | 8 m | |
| Slide Tower to the Neon Sign (nothing else goes there) | 9 m | |
| Pool side to the duck's back | 9 m | |
| Deep end to the Lifeguard Deck | 14 m | |
| Dance floor to the chandelier | 4 m | chandelier: bridge |
| Over the hole in the Duck Bridge | 11 m | bridge: broken |
| Over the hole in the Skybridge | 11 m | closed: skybridge |
| Duck Bridge to the Skybridge | 14.4 m | Longer Legs, 18 m |
| Rooftop over the wedding to the band loft | 18 m | Longer Legs, 18 m |
| Skybridge down the whole hall | 20 m | both upgrades, 24 m |
| Diving board across the hall to the Towel Deck | 23 m | both upgrades, 24 m |

## The Big Slide

A closed water slide from the Slide Tower (8 m) to the deep end of the Wave Pool: 66 m of tube, 2.6 m wide inside, 8 m of drop. A quarter turn over the river yard, through the hall wall above the gallery door, then 1.9 turns of corkscrew (2.2 turns in all) and out over the pool with a splash. One row `slides` in the map file is the source of everything: mesh, bodies, ride and zombie route (MAPS.md). Numbers: `data/slides.json`.

- **Players** walk or jump in at the top: about 5.8 s, 8.5 to 15 m/s. Left and right steer up the wall, you can look, shoot, cast and Blip (it goes along the tube) and you bowl over whoever is in the way. Nobody walks up: whoever creeps in below gets about 3 m far, then the water throws them out.
- **Zombies** slide down after you (about 6 s) and crawl up when that is their shorter way (walker 26 s, runner 20 s, hound 14 s). In the tube nobody is safe: the water always carries a player out and they wait at the exit. On top of it nobody can stand.
- Zombies can climb the tube. Players travel down it or climb the tower stairs via the upper gate. A broken Skybridge leaves a drop to the pool on each side of the gap.
- Shots go through the plastic, bodies do not.

## Things that work

Numbers: `data/attractions.json`, `data/surges.json`, `data/pumps.json`. All of it is map data any map can use (MAPS.md, "Things that move people").

**Diving board** (from the Lifeguard Deck out over the pool). Run off the tip and jump: 3.06 m high instead of 1.14 m, 10.3 m far walking and 13.8 m sprinting instead of 6.4 and 9.9. Jumping again in rhythm adds up to 5.06 m. No fall damage. Splash in water, slap on tiles, crack on ice. Zombies that follow you just walk off the end.

**Lazy River** flows clockwise, about 1.3 m/s for whoever stands in it. With it you walk 12.8 m in 2 s, against it 7.7 m, in still water 10.4 m. Crowds bunch up and drift; everybody still gets out (measured: 64 zombies, 6 places, nobody left after 60 s). Foam lines and swim rings show the way. Ice stops it.

**Pump Room.** Two machines to start once per game, 3 s at the wheel, free, only after the power is on: the **blue pump** feeds the wave, the red **boiler** feeds the steam. One without the other is fine. Gauge and lamps show the state: red cross, amber square, green disc.

**Giant wave.** Red button on the Lifeguard Deck, 1000 points, then 3 rounds of filling up. 2.5 s of alarm, then a wall of water runs from the north wall to the lobby end. Lesser zombies on the floor and in the pool die, brutes and bosses are pushed, decks and bridges stay dry. Players go under for a moment and are carried, never hurt. It puts fires out, washes patches away and breaks the ice, which freezes again after 20 s. A drained pool fills and empties.

**Steam room.** Glass room in the south west corner of the Spa with two openings, valve just outside. 500 points, 2 rounds of heating up. 1.2 s of hissing, then 5 s of steam: at most 14 lesser zombies die, a brute loses a third. Whoever stays in goes down, whoever leaves early pays part of it; alone it stops at 15 % health. The friend at the valve is three steps away.

**Why they are no farm:** 20 points a kill, at most 800 for a wave and 280 for steam, always less than the button costs. The kills carry no drops, card effects or gun bonuses.

**What can hold a door for the wave:** Ice Wall (7 m wide, 12 s), Bubble Shield (until it pops) and Ward (as long as you hold it). Fire Wall only makes them walk round, and they cross it when there is no other way. A bought door never shuts again, and boards are for windows only.

## Where a school shines

| School | Places |
|---|---|
| Lightning | the river, the plunge pool, the flooded wave pool and cellar: everything that stands in water conducts |
| Ice | the same water freezes; straight lanes for the patch on the Skybridge, doors for the Ice Wall, both river sides and the hall's diagonal; ice riding round the river |
| Fire | narrow ways: kitchen arches, staff corridor, Mezzanine stairs, spa door. The laundry burns already with `cellar: fire` |
| Toon | 12 m of ceiling in hall and ballroom for the anvil; the hole swallows a queue at the deck stairs |
| Holy | crowds in the open: ballroom, hall |
| Shield | wide floors with claws from all sides: lobby, roof. The Ward pushes them down stairs and back through doors |

All six schools have an altar in every layout; which one stands where changes (group `altars`). The Wave Pool and Arcade each have one altar. The other four sit in the Pump Room, on the roof, in the Ballroom and along the river.

## Variants

| Group | Options |
|---|---|
| pool | drained · flooded · frozen (the pool becomes a flat ice rink) |
| bridge | whole · broken (8 m hole) · fallen (a ramp out of the pool) |
| lift | shut · open (a shaft from Spa to cellar, with its own paid door below) |
| slide | runs · waxed (4.4 s, up to 21 m/s, soap in front of it) · jammed (a giant duck sits in the entry: closed for everybody, both ways) |
| power | pump room · roof · behind the wedding stage |
| chandelier | up · bridge · crashed (cover below, a hole in the balcony) |
| cellar | dry · flooded · fire |
| closed | none · kitchen to ballroom · river door · skybridge broken |
| snacks | 3 ways to place the perks |
| altars | 6 ways to place the six schools: river, roof, ballroom, pump room, wave pool, arcade |
| banana | on the duck · on the sign · on the hood |
| luggage | spa · laundry · roof · river: where the weapon case stands, always a corner, nothing points to it |
| house rules | 0 to 2 of the shared list |

## Measurements before the lobby redesign

For the new lobby and Laundry gate, see [the paired games](BALANCE.md) and [last-down records](MAP_RUNS.md).

Bots and tools only. Ten bot games (4 bots to round 12, three of them mortal; 8 bots from round 12 and from round 25 with all doors open; one without gifts), layouts of seeds 1 to 10.

- 3 zombies got stuck in all ten games. In the five games where it was measured, none hung in the air for more than 1.5 s (falling 8 m takes 0.9).
- 150 zombies alive with 8 bots: 5.1 ms for a whole tick. One flow field: 1.2 to 1.8 ms.
- A runner from any way in to any area: 9 to 17 s in the middle, 28 s from the far end of the laundry to the balcony. The spawner never picks a way longer than 17.5 s. The first zombie is there after 1 to 6 s.
- High spots with a crowd already below: 2 to 5 s in the middle. Slower than the 6 s we wanted in their far corners: Skybridge 8.4 s, balcony 6.4 s, roof corner 11.4 s. The roof corner is a dead end, so it stays.
- The 14 downs were spread over 12 places, never more than two in one cell.

## What testing changed

1. **Doors that stayed shut for zombies.** A door with a post or a machine beside it counted as a wall in the nav graph for good, also after it was bought. Up to 104 stuck zombies per game, now 0 or 1.
2. **Free ways past doors.** `tools/maps/leaks.gd` found several: low rails between areas, slits next to stairs and under the plunge pool. Now walls or high bars. The lobby windows stayed as a treat for the Blip.
3. **Nobody is safe behind a shut door.** Windows there wake up when a player got in anyway.
4. **Rails stood across stairs and arches on the floor below** and were invisible. They belong to the upper floor now.
5. **Lift.** Open, it led to the lever for free in round 1. It has a door for 2250 now.
6. **Skybridge and balcony** took 12 s to answer. Each got another gap to climb.
7. **Service stairs** join buffet and Staff Only, so the first floor has two ways out.
8. **Machines are solid.** All stand points and ways round them were checked again.
9. **Bare rooms.** Tubs in the spa, luggage carts in the lobby. Cabinets, tubs and the bar were hidden by a view bug and are visible again.
10. A diving board was added: the longest Blip on the map starts there. It throws you now, see "Things that work".

## Weak spots and open wishes

- The runs above predate the Staff Only and Slide Tower doors. Repeat the playtest to measure their effect on crowd pressure and route costs.
- Roof corner see above. The roof and the Lazy River have the least cover.
- The lobby has two palm rings and a luggage heap for cover. The pool deck has a mushroom shower, lounger stack, towel trolley, lifeguard chair and parasol. Other cover includes the two pump sets, the Golden Duck in the spa and the giant joystick in the arcade.

Commands: `tools/maps/build.py resort`, validator, `tools/maps/playtest.tscn`, `heat.py`, `probe.gd`, `leaks.tscn`, `tools/run.sh --scenario=resort_tour --picks=bridge:broken`. See `docs/MAPS.md`.
