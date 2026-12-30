extends TestCase
## Small gaps between modules, closed by the lead.

func test_clear_minds_the_floor() -> void:
	var grid := MapGrid.new()
	grid.load_map(MapLoader.read("classic"))
	var nav := Nav.new()
	nav.setup(grid)
	var at: Vector3 = grid.spawns["players"][0] if grid.spawns["players"][0] is Vector3 else grid.spawns["players"][0]["pos"]
	ok(nav.clear(at, at + Vector3(0.5, 0, 0), 0.3), "same floor")
	ok(not nav.clear(at, at + Vector3(0.5, 4, 0), 0.3), "a goal one storey up is not reached by walking below it")

func test_ground_spawn_fields() -> void:
	var grid := MapGrid.new()
	grid.load_map(MapLoader.read("classic"))
	for row: Dictionary in grid.spawns["ground"]:
		ok(row.has("only") and float(row["weight"]) > 0.0, "ground spawn row")

## The tutor needs no spell.
func test_tutor_prompt() -> void:
	var d := {"economy": Data.t("economy"), "schools": Data.t("schools")}
	ok(Rules.prompt({"kind": "tutor", "id": "t"}, {}, {"points": 0, "schools": {}}, d)["ok"], "Blip upgrades need no school")
