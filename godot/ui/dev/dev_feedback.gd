extends Control
## Feedback out of the game: a picture of what is on screen, drawn on, with a line of text. F6, or the button in the dev panel's header.
## Every note is a folder in .feedback/ (user://feedback in an exported game): shot.png, shot_marked.png, note.json.
## With the thread's address (Feedback page, asked for once) it is also sent there. Without it the text to paste is on the clipboard.

const UiD := preload("res://ui/dev/dev_ui.gd")
const Canvas := preload("res://ui/dev/dev_canvas.gd")
const CONFIG := "user://dev_feedback.json"
## The explorer's server (tools/explorer/serve.py) also takes the pictures, from any computer that reaches it. A bare webhook only gets the folder's name.
const NOTE_DOOR := "/api/note"
const COLORS: Array[String] = ["#ff3b30", "#ffd60a", "#32e0ff"]

signal closed

var host: CanvasLayer
var shot: Image
var canvas: Canvas
var words: TextEdit
var facts: Dictionary = {}          # what the game knew at the moment of the picture
var _eye: Transform3D
var _fov: float = 75.0
var _hint: Label
var _busy: bool = false

# ---- where things are kept ----
static func folder() -> String:
	if Args.has("feedback_dir"): # tests
		return Args.text("feedback_dir")
	if OS.has_feature("editor"):
		return ProjectSettings.globalize_path("res://.feedback")
	return ProjectSettings.globalize_path("user://feedback")

static func address() -> String:
	if Args.has("feedback_to"):
		return Args.text("feedback_to")
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(CONFIG)) if FileAccess.file_exists(CONFIG) else null
	return str((d as Dictionary).get("url", "")) if d is Dictionary else ""

static func good_address(url: String) -> bool:
	return url.begins_with("https://") or url.begins_with("http://")

static func set_address(url: String) -> void:
	var f := FileAccess.open(CONFIG, FileAccess.WRITE)
	url = url.strip_edges().trim_suffix("/")
	if good_address(url) and url.get_slice("://", 1).count("/") == 0: # only the explorer page's address was typed
		url += NOTE_DOOR
	f.store_string(JSON.stringify({"url": url}))

## Newest first: [{dir, words, map, room, time, sent}].
static func notes() -> Array:
	var out: Array = []
	var names: PackedStringArray = DirAccess.get_directories_at(folder()) if DirAccess.dir_exists_absolute(folder()) else PackedStringArray()
	for n: String in names:
		var d: Variant = read_note(folder().path_join(n))
		if d is Dictionary:
			out.append((d as Dictionary).merged({"dir": folder().path_join(n)}, true))
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return str(a["dir"]) > str(b["dir"]))
	return out

static func read_note(dir: String) -> Variant:
	var path: String = dir.path_join("note.json")
	return JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null

static func paste_text(note: Dictionary, dir: String) -> String:
	return "Feedback from the game: \"%s\"\nPicture and details: %s" % [note.get("words", ""), dir]

## Hands the note to the thread. Returns "" or what went wrong.
static func deliver(owner: Node, dir: String, note: Dictionary, test: bool = false) -> String:
	var url: String = address()
	if not good_address(url):
		return "no address"
	var req := HTTPRequest.new()
	req.timeout = 30.0
	req.max_redirects = 0
	owner.add_child(req)
	var body: Dictionary = {"test": test, "folder": dir, "words": note.get("words", ""), "map": note.get("map", ""), "room": note.get("room_name", "")}
	if url.ends_with(NOTE_DOOR) and not test:
		body["note"] = note
		for f: String in ["shot", "shot_marked"]:
			var img: Image = Image.load_from_file(dir.path_join(f + ".png")) if FileAccess.file_exists(dir.path_join(f + ".png")) else null
			if img != null:
				img.convert(Image.FORMAT_RGB8)
				body[f] = Marshalls.raw_to_base64(img.save_jpg_to_buffer(0.9))
	var why: String = "cannot reach it"
	if req.request(url, ["Content-Type: application/json", "X-Dead-Silly: feedback"], HTTPClient.METHOD_POST, JSON.stringify(body)) == OK:
		var done: Array = await req.request_completed
		why = "" if done[0] == HTTPRequest.RESULT_SUCCESS and int(done[1]) / 100 == 2 else "answer %d" % done[1] if done[0] == HTTPRequest.RESULT_SUCCESS else "cannot reach it"
	req.queue_free()
	return why

# ---- the screen ----
## Call right after the frame that should be on the picture has been drawn.
func begin(h: CanvasLayer, picture: Image) -> void:
	host = h
	shot = picture
	_look_around()
	App.hold("feedback", true) # alone: nobody eats me while I type
	_build()

func _build() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	var shade := ColorRect.new()
	shade.color = Color(Pal.NIGHT_DEEP, 0.96)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(Ui.full(shade))
	canvas = Canvas.new()
	canvas.picture = ImageTexture.create_from_image(shot)
	canvas.color = Color(COLORS[0])
	canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var colors: HBoxContainer = UiD.row([], 4)
	for c: String in COLORS:
		var b: Button = UiD.button("   ", func() -> void: canvas.color = Color(c), "Colour of the next mark")
		b.add_theme_stylebox_override("normal", _chip(c, 0))
		b.add_theme_stylebox_override("hover", _chip(c, 2))
		b.add_theme_stylebox_override("pressed", _chip(c, 3))
		colors.add_child(b)
	var tools: Control = UiD.choice(Canvas.TOOLS, canvas.tool, func(t: String) -> void: canvas.tool = t, ["Draw", "Arrow", "Box", "Circle"])
	tools.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	tools.custom_minimum_size.x = 290
	var top: HBoxContainer = UiD.row([UiD.label("Feedback", "Heading", 24, Pal.PAPER), Ui.gap(14, 0), tools, colors, Ui.gap(8, 0),
		UiD.button("Undo (Ctrl+Z)", canvas.undo), UiD.button("Clear", canvas.clear), Ui.spring(), UiD.button("Cancel (Esc)", close)], 8)
	words = TextEdit.new()
	words.placeholder_text = "What do you want to say about this? For example: this railing looks weird."
	words.custom_minimum_size = Vector2(0, 74)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	words.gui_input.connect(_typing)
	var send: Button = UiD.button("Send (Enter)", submit)
	send.size_flags_vertical = Control.SIZE_EXPAND_FILL
	send.custom_minimum_size.x = 150
	_hint = UiD.label("Draw on the picture with the mouse. Enter sends, Shift+Enter starts a new line." if good_address(address()) else
		"Draw on the picture with the mouse. The note is saved on this computer and its text copied, ready to paste. To send notes by themselves: F2, Feedback.", "OnNight")
	var all: VBoxContainer = UiD.col([top, canvas, UiD.row([words, send], 8), _hint], 8)
	add_child(Ui.full(Ui.pad(all, 14, 10, 14, 10)))
	words.grab_focus.call_deferred()

static func _chip(c: String, ink: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(c)
	s.set_corner_radius_all(6)
	s.set_content_margin_all(5)
	s.set_border_width_all(ink)
	s.border_color = Pal.PAPER
	return s

func _typing(e: InputEvent) -> void:
	var k := e as InputEventKey
	if k != null and k.pressed and not k.echo and k.keycode in [KEY_ENTER, KEY_KP_ENTER] and not k.shift_pressed:
		words.accept_event()
		submit()

func _input(e: InputEvent) -> void:
	var k := e as InputEventKey
	if k == null or not k.pressed:
		return
	if k.keycode == KEY_ESCAPE:
		close()
	elif k.keycode == KEY_Z and k.ctrl_pressed and words.text == "":
		canvas.undo()
	else:
		return
	get_viewport().set_input_as_handled()

func close() -> void:
	if _busy:
		return
	_busy = true
	App.hold("feedback", false)
	closed.emit()

# ---- the note ----
func _look_around() -> void:
	var c: Ctx = host.ctx
	facts = {"time": Time.get_datetime_string_from_system(false, true), "screen": [shot.get_width(), shot.get_height()], "fps": Engine.get_frames_per_second(),
		"quality": str(Settings.value("quality")), "look": WorldLook.amount(), "where": App.state}
	if c == null or c.camera == null or c.grid == null:
		return
	_eye = c.camera.global_transform
	_fov = c.camera.fov
	var at: Vector3 = _eye.origin
	var room: String = c.grid.room_at(at - Vector3(0, 1.0, 0))
	facts.merge({"map": str(c.G.get("map", c.grid.map.get("id", ""))), "round": int(c.G.get("round", 0)), "room": room, "room_name": _room_name(room), "power": bool(c.G.get("power", false)),
		"eye": _v(at), "dir": _v(-_eye.basis.z), "fov": _fov, "zombies": c.zombies.size(), "aim": _under(Vector2(0.5, 0.5))}, true)

func _room_name(id: String) -> String:
	return str((host.ctx.grid.rooms.get(id, {}) as Dictionary).get("name", id)) if host.ctx != null else ""

static func _v(v: Vector3) -> Array:
	return [snappedf(v.x, 0.01), snappedf(v.y, 0.01), snappedf(v.z, 0.01)]

## Direction through a point of the picture, both 0..1 from the top left. Keeps the height, as the game's camera does.
static func ray_dir(eye: Transform3D, fov: float, aspect: float, at: Vector2) -> Vector3:
	var t: float = tan(deg_to_rad(fov) * 0.5)
	return (eye.basis.orthonormalized() * Vector3((at.x * 2.0 - 1.0) * t * aspect, (1.0 - at.y * 2.0) * t, -1.0)).normalized()

## What the level has behind a point of the picture: where, what kind, which room, and the map's own rows close to it.
func _under(at: Vector2) -> Dictionary:
	var c: Ctx = host.ctx
	if c == null or c.grid == null or _eye == Transform3D.IDENTITY:
		return {}
	var dir: Vector3 = ray_dir(_eye, _fov, float(shot.get_width()) / shot.get_height(), at)
	var h: Dictionary = c.grid.ray_hit(_eye.origin, dir, 150.0)
	if h.is_empty():
		return {"kind": "nothing solid", "dir": _v(dir)}
	var p: Vector3 = h["pos"]
	return {"pos": _v(p), "dist": snappedf(h["dist"], 0.1), "kind": h["kind"], "id": str(h["id"]), "room": c.grid.room_at(p + h["normal"] * 0.2), "near": near(c.grid.map, p)}

## Rows of the map within `reach` of p, closest first: ["props: lounger at 30.1, 0, 22.4 (0.8 m)"].
static func near(map: Dictionary, p: Vector3, reach: float = 3.0) -> Array:
	var found: Array = []
	for list: String in ["items", "props", "decor", "colliders", "plats", "stairs", "rails"]:
		var rows: Variant = map.get(list)
		for r: Variant in (rows if rows is Array else []):
			var at: Variant = _row_at(r)
			if at == null:
				continue
			var d: float = Vector2((at as Vector3).x - p.x, (at as Vector3).z - p.z).length()
			if d <= reach:
				found.append([d, "%s: %s at %.1f, %.1f (%.1f m)" % [list, r.get("id", r.get("kind", r.get("look", "?"))), (at as Vector3).x, (at as Vector3).z, d]])
	found.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	return found.slice(0, 5).map(func(f: Array) -> String: return f[1])

static func _row_at(r: Variant) -> Variant:
	if not r is Dictionary:
		return null
	if r.get("at") is Array and (r["at"] as Array).size() == 3:
		return Vector3(float(r["at"][0]), float(r["at"][1]), float(r["at"][2]))
	if r.has("cx") and r.has("cz"):
		return Vector3(float(r["cx"]) * 2.0 + 1.0, 0, float(r["cz"]) * 2.0 + 1.0)
	if r.has("x0") and r.has("x1") and r.has("z0") and r.has("z1"):
		return Vector3(float(r["x0"]) + float(r["x1"]) + 1.0, 0, float(r["z0"]) + float(r["z1"]) + 1.0)
	if (r.get("x") is float or r.get("x") is int) and r.has("z"):
		return Vector3(float(r["x"]) * 2.0 + 1.0, 0, float(r["z"]) * 2.0 + 1.0)
	return null

func note() -> Dictionary:
	var marks: Array = canvas.marks.map(func(m: Dictionary) -> Dictionary:
		var p: Vector2 = Canvas.point_of(m)
		return {"tool": m["tool"], "color": (m["color"] as Color).to_html(false), "at": [snappedf(p.x, 0.001), snappedf(p.y, 0.001)], "behind": _under(p)})
	return facts.merged({"words": words.text.strip_edges(), "marks": marks, "sent": false}, true)

func submit() -> void:
	if _busy:
		return
	if words.text.strip_edges() == "" and canvas.marks.is_empty():
		_hint.text = "Write something or draw something first."
		return
	_busy = true
	var n: Dictionary = note()
	var dir: String = _save_in(folder())
	var marked: Image = await canvas.render(self, shot.get_size())
	var wrong: bool = shot.save_png(dir.path_join("shot.png")) != OK
	if marked != null:
		wrong = marked.save_png(dir.path_join("shot_marked.png")) != OK or wrong
	wrong = not write_note(dir, n) or wrong
	if wrong:
		_busy = false
		_hint.text = "Could not save in %s" % dir
		return
	App.hold("feedback", false)
	host.feedback_done(dir, n)
	closed.emit()

static func _save_in(base: String) -> String:
	var stamp: String = Time.get_datetime_string_from_system().replace("-", "").replace(":", "").replace("T", "-")
	var dir: String = base.path_join(stamp)
	var i: int = 2
	while DirAccess.dir_exists_absolute(dir):
		dir = base.path_join("%s-%d" % [stamp, i])
		i += 1
	DirAccess.make_dir_recursive_absolute(dir)
	return dir

static func write_note(dir: String, n: Dictionary) -> bool:
	var f := FileAccess.open(dir.path_join("note.json"), FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(n, "  "))
	return true
