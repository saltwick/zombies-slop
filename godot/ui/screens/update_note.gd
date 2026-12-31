class_name UpdateNote
extends VBoxContainer
## Top right corner of the main menu: the running version and, only when there is something to say, a small sheet about the update. Shows Updater.state, decides nothing.
## It lives in the menu alone, so a lobby or a match never sees it.

const STILL := ["off", "idle", "checking", "current", "unreachable"] # said only when the player asked

var _up: Node
var _version: Label
var _sheet: SketchPanel
var _shown: String = ""
var _meter: Meter

static func make(updater: Node) -> UpdateNote:
	var n := UpdateNote.new()
	n._up = updater
	return n

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 92 if Args.panel() else 30) # the dev button sits between
	set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	grow_horizontal = Control.GROW_DIRECTION_BEGIN
	offset_right = -18
	offset_top = 18
	_version = Ui.label("", "OnNight", 16, Color(Pal.PAPER, 0.75))
	_version.size_flags_horizontal = Control.SIZE_SHRINK_END
	add_child(_version)
	if BlackBox.show_report:
		add_child(_report())
	_up.connect("changed", _show)
	_show()

func _report() -> SketchPanel:
	var p := SketchPanel.make(Data.text("crash_title"), {"color": Pal.RED_DARK, "tilt": 0.6, "pad": Vector2(22, 18), "gap": 10})
	p.size_flags_horizontal = Control.SIZE_SHRINK_END
	p.body.add_child(Ui.para(Data.text("crash_saved"), 320, "", 19))
	var folder := StickerButton.make(Data.text("crash_folder"), func() -> void:
		OS.shell_open(ProjectSettings.globalize_path(Trail.DIR)), "Go", "", -0.8)
	var close := StickerButton.make(Data.text("crash_close"), func() -> void:
		BlackBox.show_report = false
		p.queue_free()
		Ui.focus((get_parent() as UiScreen).first), "", "", 0.7)
	p.body.add_child(Ui.row([folder, close], 12))
	return p

func _process(_dt: float) -> void:
	if _meter:
		_meter.put(_up.get("progress"), "%d%%" % roundi(float(_up.get("progress")) * 100.0))

func _show() -> void:
	var state: String = _up.get("state")
	var vars: Dictionary = {"version": (_up.get("latest") as Dictionary).get("version", ""), "now": _up.boot.version}
	_version.text = Data.text("version_next" if state == "ready" else "version_now", vars)
	var key: String = state
	if _up.get("later") or (state in STILL and not _up.get("asked")) or state in ["off", "idle"]:
		key = ""
	elif state == "failed":
		key = "failed_" + str(_up.get("why"))
	if key == _shown:
		return
	_shown = key
	_meter = null
	var held: Control = get_viewport().gui_get_focus_owner()
	var had_focus: bool = _sheet != null and held != null and _sheet.is_ancestor_of(held)
	if _sheet:
		remove_child(_sheet)
		_sheet.queue_free()
		_sheet = null
	if key != "":
		_sheet = _build(state, key, vars)
		add_child(_sheet)
		if Ui.motion():
			_sheet.modulate.a = 0.0
			create_tween().tween_property(_sheet, "modulate:a", 1.0, 0.2)
	if had_focus: # the button under the player's finger is gone, keep the keyboard somewhere
		var menu := get_parent() as UiScreen
		var to: Control = _sheet.find_next_valid_focus() if _sheet else null
		Ui.focus(to if to else menu.first)

func _build(state: String, key: String, vars: Dictionary) -> SketchPanel:
	var bad: bool = state in ["failed", "refused"]
	var p: SketchPanel = SketchPanel.make(Data.text("update_title_" + ("bad" if bad else ("full" if state == "full" else "news"))), {"color": Pal.RED_DARK if bad else Pal.TEAL, "tilt": 0.6, "pad": Vector2(22, 18), "gap": 10})
	p.size_flags_horizontal = Control.SIZE_SHRINK_END
	p.body.add_child(Ui.para(Data.text("update_" + key, vars), 320, "", 19))
	if state == "loading":
		_meter = Meter.make(Pal.TEAL, Vector2(320, 24), "", true)
		_meter.value = _up.get("progress")
		_meter._trail = _meter.value # nothing was lost here
		p.body.add_child(_meter)
	var buttons := Ui.row([], 12)
	match state:
		"ready": buttons.add_child(StickerButton.make(Data.text("update_restart"), Callable(_up, "restart"), "Go", "", -0.8))
		"full": buttons.add_child(StickerButton.make(Data.text("update_page"), Callable(_up, "open_page"), "Go", "", -0.8))
		"failed", "refused": buttons.add_child(StickerButton.make(Data.text("update_again"), Callable(_up, "install"), "", "", -0.8))
		"unreachable": buttons.add_child(StickerButton.make(Data.text("update_again"), _up.check.bind(true), "", "", -0.8))
	if not state in ["loading", "checking"]:
		buttons.add_child(StickerButton.make(Data.text("update_later" if state in ["ready", "full"] else "update_close"), Callable(_up, "put_away"), "", "", 0.7))
	if buttons.get_child_count() > 0:
		p.body.add_child(buttons)
	else:
		buttons.free()
	return p
