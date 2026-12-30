class_name HudPlace
extends HudPart
## Where I am: the room's name for a moment when I walk in, and how long a trip down the Plughole still lasts.

const SECS := 2.8
var _room: String = ""
var _name: String = ""
var _t: float = 9.0
var _trip: String = ""

func setup() -> void:
	anchor(Control.PRESET_CENTER_TOP, Vector2(0, 18), Vector2(700, 110))

func tick(dt: float) -> void:
	if _t < SECS:
		_t += dt
		queue_redraw()

func slow() -> void:
	if ctx.player == null or ctx.grid == null:
		return
	var id: String = ctx.grid.room_at(ctx.player.pos)
	var row: Dictionary = ctx.grid.rooms.get(id, {})
	if id != "" and id != _room:
		_room = id
		if str(row.get("name", "")) != _name: # two halves of one hall
			_name = str(row.get("name", ""))
			_t = 0.0
	var trip: String = trip_text(row)
	if trip != _trip:
		_trip = trip
		queue_redraw()

func trip_text(room: Dictionary) -> String:
	var secs: int = ceili(hud.left((ctx.G.get("portal", {}) as Dictionary).get("inside", 0.0)))
	var fight: bool = int((ctx.G.get("quest", {}) as Dictionary).get("step", 0)) == 5
	return Data.text("hud_trip", {"time": "%d:%02d" % [secs / 60, secs % 60]}) if secs > 0 and not fight and bool(room.get("apart", false)) else ""

func _draw() -> void:
	var mid: float = size.x * 0.5
	if _trip != "":
		icon("clock", Vector2(mid - Sketch.width(UiTheme.display, _trip, 30) * 0.5 - 26, 22), 40)
		ink_text(Vector2(mid, 32), _trip, 30, Pal.GOLD, 1)
	if _t < SECS and ctx.G.get("boss") == null: # his bar hangs here
		var a: float = clampf(minf(_t * 5.0, (SECS - _t) * 2.0), 0.0, 1.0)
		ink_text(Vector2(mid, 76), _name, 34, Color(Pal.PAPER_LIGHT, a), 1)
