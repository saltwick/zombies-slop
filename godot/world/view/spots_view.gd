class_name SpotsView
extends Node3D
## The things for sale in front of altars, the tutor and benches (core/spots.gd), as chunky signs at eye height: colour of the school, picture, price, pips for
## what I have of it. Bright and forward = I can pay it, grey and set back with a cross on the price = not. Only the stations close by exist.

const TILE := preload("res://world/view/spot_tile.gd")

var ctx: Ctx
var _shown: Dictionary = {}           # item id -> Array[SpotTile]
var _items: Array[Dictionary] = []
var _slow: float = 0.0
var _sig: int = 0
var pressed_at: float = -9.0          # for the tests: from the key to the answer
var answer: float = -1.0

func setup(c: Ctx) -> void:
	ctx = c
	name = "SpotsView"
	for it: Dictionary in ctx.grid.items.values():
		if Spots.sells(it):
			_items.append(it)
	ctx.on("g", func(_e: Dictionary) -> void: _slow = 0.0)
	ctx.on("spot_press", _on_press)
	ctx.on("spot", _on_sold)

func _process(dt: float) -> void:
	if ctx == null or not ctx.playing() or ctx.me.is_empty() or ctx.camera == null:
		visible = false
		return
	visible = true
	var eye: Vector3 = ctx.camera.global_position
	_slow -= dt
	if _slow <= 0.0:
		_slow = 0.1
		_refresh(eye)
	var t: Dictionary = ctx.interact.target if ctx.interact else {}
	var aim: String = str(t["id"]) if t.get("type") == "spot" else ""
	for id: String in _shown:
		var list: Array = _shown[id]
		for i: int in list.size():
			if list[i]:
				(list[i] as SpotTile).tick(dt, ctx.time, eye, aim != "" and aim == "%s#%d" % [id, i])

## Which stations are near enough, and what stands there now.
func _refresh(eye: Vector3) -> void:
	var far: float = float(Spots.cfg()["far"])
	var me: Dictionary = {}
	for it: Dictionary in _items:
		var id: String = it["id"]
		if eye.distance_to(it["pos"]) > far + (1.0 if _shown.has(id) else 0.0):
			if _shown.has(id):
				for t: Variant in _shown[id]:
					if t:
						(t as Node).queue_free()
				_shown.erase(id)
			continue
		if me.is_empty():
			me = SpotAim.me_of(ctx)
		_put(it, SpotAim.spots(ctx, it, me))

func _put(it: Dictionary, list: Array[Dictionary]) -> void:
	var tiles: Array = _shown.get_or_add(it["id"], [])
	var where: PackedVector3Array = Spots.places(it, list.size())
	if tiles.size() != list.size(): # another number of schools at the tutor: everything moves over
		for t: Variant in tiles:
			if t:
				(t as Node).queue_free()
		tiles.clear()
		tiles.resize(list.size())
	for i: int in list.size():
		if list[i].is_empty():
			if tiles[i]:
				(tiles[i] as Node).queue_free()
				tiles[i] = null
			continue
		if tiles[i] == null:
			var t: SpotTile = TILE.new()
			add_child(t)
			var side: float = i - (list.size() - 1) * 0.5
			t.place(where[i], float(it["yaw"]) - side * 0.12, float(Spots.cfg(it["kind"])["size"]))
			tiles[i] = t
		(tiles[i] as SpotTile).put(list[i])

func _tile(e: Dictionary) -> SpotTile:
	var list: Array = _shown.get(str(e.get("id", "")), [])
	var i: int = int(e.get("i", -1))
	return list[i] if i >= 0 and i < list.size() else null

## My own finger: it gives way at once, whatever the host says in a moment.
func _on_press(e: Dictionary) -> void:
	pressed_at = ctx.time
	ctx.sound("ui_click", {"vol": 0.8})
	var t: SpotTile = _tile(e)
	if t:
		t.punch()

func _on_sold(e: Dictionary) -> void:
	var mine: bool = int(e.get("pid", 0)) == ctx.my_id
	if mine:
		answer = ctx.time - pressed_at
	var t: SpotTile = _tile(e)
	if t == null:
		return
	if mine:
		t.sold()
	if ctx.fx:
		ctx.fx.burst(t.global_position, t.color, 18, 3.6, 0.1)
		ctx.fx.sparks(t.global_position, Pal.GOLD, 10)
