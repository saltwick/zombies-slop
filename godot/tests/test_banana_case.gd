extends TestCase
## Sam, 2026-12-30, at the Emergency Banana: "i took it but it didnt go away".

func test_empty_case_after_taking() -> void:
	var ctx := Ctx.new()
	ctx.G = {"bananas_taken": {}}
	ctx.time = 1.0
	var v := PropsView.new()
	v.ctx = ctx
	v.mats = WorldMats.new()
	v.g = MapGrid.compile(Layout.roll(MapLoader.read("resort"), 5, {"banana": "duck"}).patched())
	var row: Dictionary = v._row(v.g.items["banana"], v.model("banana", "banana"))
	v._animate(row, 1.0, 0.1, true)
	ok(v._part(row, "banana").visible, "there at the start")
	ctx.G["bananas_taken"]["banana"] = true
	v._animate(row, 1.1, 0.1, true)
	ok(not v._part(row, "banana").visible, "gone when somebody took it")
	ctx.G["bananas_taken"] = {}
	v._animate(row, 1.2, 0.1, true)
	ok(v._part(row, "banana").visible, "back in the next game")
	row["node"].free()
	v.free()
