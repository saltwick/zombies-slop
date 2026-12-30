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
	for two: String in ["spa tower2", "ball lobby", "board ball", "kitchen roof", "lobby roofstairs", "spa shaft", "spa pump"]:
		var k: PackedStringArray = two.split(" ")
		ok(s.sees(g.room_ids.find(k[0]), g.room_ids.find(k[1])), two)
	ok(not s.sees(g.room_ids.find("laundry"), g.room_ids.find("roof")), "and not simply everything")
