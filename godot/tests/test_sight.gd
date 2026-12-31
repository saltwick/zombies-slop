extends TestCase
## Which rooms are drawn: world/view/room_sight.gd and the table tools/maps/sight.sh makes.

func test_table_is_up_to_date() -> void:
	for id: String in ["classic", "big", "resort"]:
		var row: Dictionary = Data.t("sight").get(id, {})
		eq(row.get("map", ""), FileAccess.get_md5("res://data/maps/%s.json" % id), "%s changed: run tools/maps/sight.sh" % id)

func test_nothing_missing_through_an_opening() -> void:
	var g: MapGrid = MapGrid.compile(Layout.roll(MapLoader.read("resort"), 9).patched())
	var s := RoomSight.new()
	s.build(g)
	for two: String in ["spa tower2", "ball lobby", "ball skybridge", "balcony lobby", "arcade balcony", "arcade mezz", "lobby spa", "board ball", "kitchen roof", "lobby roof", "mezz roof", "mezz staff", "kitchen mezz", "hall spa", "spa shaft", "spa pump"]:
		var k: PackedStringArray = two.split(" ")
		ok(s.sees(g.room_ids.find(k[0]), g.room_ids.find(k[1])), two)
	ok(not s.sees(g.room_ids.find("laundry"), g.room_ids.find("roof")), "and not simply everything")

## A passage inherits its first room. Only the actual shoreline can open onto the sea.
func test_quay_stops_at_door() -> void:
	var g := MapGrid.compile({"size": [12, 12], "rooms": {
		"wharf": {"h": 0, "ceil": 7, "sky": true, "theme": "docks", "rects": [[2, 6, 8, 9]]},
		"store": {"h": 0, "ceil": 5, "rects": [[2, 1, 8, 3]]}},
		"doors": [{"id": "passage", "a": "wharf", "b": "store", "x0": 4, "z0": 4, "x1": 5, "z1": 5}]})
	var shell := WorldShell.new()
	shell.build(g, MeshBin.new(), Data.read_json(WorldView.THEMES))
	var quay := 0
	var walls := 0
	for w: Dictionary in shell.walls:
		if w["sea"]:
			quay += 1
		if shell.is_door(w["span"]) and not w["sea"]:
			walls += 1
	eq(quay, 4, "water along the chosen side")
	eq(walls, 4, "both walls of the passage")
