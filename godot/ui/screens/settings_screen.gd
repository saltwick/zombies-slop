class_name SettingsScreen
extends UiScreen
## Tabs over the schema in core/settings.gd. Changes act at once, in a game you see them behind the panel.

const OnlineDialog := preload("res://ui/screens/online_address_dialog.gd")
const TABS := {
	"game": ["fov", "sens", "ui_scale", "ui_motion", "shake", "flashes", "confetti"],
	"keys": [],
	"pad": ["pad_x", "pad_y", "pad_aim", "pad_invert", "pad_swap", "pad_left", "pad_right", "pad_curve", "pad_help", "pad_rumble", "pad_sprint", "pad_slide", "pad_ads", "pad_style"],
	"picture": ["window_mode", "resolution", "size", "screen", "quality", "smooth", "vsync", "fps_cap", "resolution_scale"],
	"detail": ["upscaler", "aa", "shadows", "shadow_distance", "shadow_lights", "crowd_shadows", "ssao", "glow", "volumetric_fog", "fx_quality", "crowd_lod_bias", "decor_density", "foliage", "texture_filter"],
	"sound": ["vol_master", "vol_sfx", "vol_music", "vol_ui", "vol_ambience", "vol_voice"],
}
var _tab: String = "game"
var _bar: HBoxContainer
var _list: VBoxContainer
var _scroll: ScrollContainer
var _info_title: Label
var _info: Label
var _cost: Label
var _preview: SettingPreview
var _hints: Label
var _keys: Array[KeyRow] = []

func open_tab(t: String) -> SettingsScreen:
	_tab = t
	return self

func build() -> void:
	dim(0.38 if ui and ui.get("in_game") else 0.55)
	var p: SketchPanel = SketchPanel.make(Data.text("settings_title"), {"tape": Pal.PINK, "color": Pal.TEAL, "seed": 71, "pad": Vector2(26, 22), "gap": 12})
	p.anchor_bottom = 1.0
	p.offset_left = 54
	p.offset_right = 54 + 960
	p.offset_top = 46
	p.offset_bottom = -34
	add_child(p)
	_bar = Ui.row([], 8)
	for t: String in TABS:
		var b: StickerButton = StickerButton.make(Data.text("settings_tab_" + t), _go.bind(t), "Choice", {"game": "play", "keys": "keyboard", "pad": "gamepad", "picture": "screen", "detail": "eye", "sound": "speaker"}[t])
		b.toggle_mode = true
		b.name = t
		_bar.add_child(b)
	p.body.add_child(_bar)
	_list = Ui.column([], 8)
	_scroll = Ui.scroll(Ui.pad(_list, 8, 8, 14, 8))
	_scroll.name = "PadScroll"
	p.body.add_child(_scroll)
	p.body.add_child(Ui.row([StickerButton.make(Data.text("back"), back.emit, "Go", "back", -1.0), Ui.spring(), StickerButton.make(Data.text("online_address"), func() -> void: OnlineDialog.show_for(self, Callable())), StickerButton.make(Data.text("settings_reset"), _reset, "", "reroll", 0.8)], 12))
	# what the chosen line does
	_info_title = Ui.label("", "Heading", 30)
	_info = Ui.para("", 330, "", 20)
	_cost = Ui.label("", "Strong", 18, Pal.MUTED)
	_preview = SettingPreview.new()
	var slip: SketchPanel = SketchPanel.make("", {"pin": true, "seed": 77, "fill": Pal.PAPER_LIGHT, "tilt": 0.8, "pad": Vector2(26, 26)})
	for n: Control in [_info_title, _info, _cost, _preview]:
		slip.body.add_child(n)
	slip.position = Vector2(1060, 120)
	slip.custom_minimum_size.x = 390
	_hints = Ui.para("", 330, "Strong", 18, Pal.RED_DARK)
	slip.body.add_child(_hints)
	add_child(slip)
	_refresh_pad()
	Settings.prompts_changed.connect(_refresh_pad)
	_go(_tab)

func _go(t: String) -> void:
	_tab = t
	for b: Node in _bar.get_children():
		(b as Button).set_pressed_no_signal(b.name == t)
	Ui.clear(_list)
	_keys.clear()
	_scroll.scroll_vertical = 0
	first = null
	if t == "keys":
		_key_page()
	for k: String in TABS[t]:
		var meta: Dictionary = Settings.SCHEMA.get(k, {})
		if meta.is_empty() and not Settings.DEFAULTS.has(k):
			continue
		var r: SettingRow = SettingRow.make(k, meta)
		r.looked.connect(_look)
		_list.add_child(r)
		if first == null:
			first = r.control if not r.control is Button or not r.control.disabled else r._prev
			_look(k)
	if t == "pad":
		_key_page(true)
	if is_inside_tree() and first:
		Ui.focus(first)

func _refresh_pad() -> void:
	_hints.visible = Controls.using_pad
	_hints.text = Data.text("pad_nav", {"prev": Controls.pad_name("lb"), "next": Controls.pad_name("rb"), "back": Controls.pad_name("b"), "go": Controls.pad_name("a"), "clear": Controls.pad_name("x")})
	if _tab == "pad":
		for row: KeyRow in _keys:
			row.refresh()

func _key_page(pad: bool = false) -> void:
	for g: String in Controls.GROUPS:
		if g == "dev" or (g == "cards" and not pad) or (g == "look" and pad):
			continue
		_list.add_child(Ui.label(Data.text("keys_" + g), "Heading", 26, Pal.RED_DARK))
		for a: String in (["magic"] if pad and g == "magic" else []) + Controls.GROUPS[g]:
			if pad and not Controls.PAD.has(a):
				continue
			var r: KeyRow = KeyRow.make(a, pad)
			r.looked.connect(_look)
			r.changed.connect(func() -> void:
				for q: KeyRow in _keys:
					q.refresh())
			_keys.append(r)
			_list.add_child(r)
	if not pad:
		first = _keys[0]._slots[0]
		_look("keys")

func _look(k: String) -> void:
	_info_title.text = SettingRow.title(k)
	var meta: Dictionary = Settings.SCHEMA.get(k, {})
	_info.text = Ui.tr_or("set_%s_desc" % k, str(meta.get("desc", "")))
	var cost: String = str(meta.get("cost", "none"))
	_cost.visible = cost != "none" and k != "keys"
	_cost.text = Data.text("settings_cost", {"cost": Ui.tr_or("cost_" + cost.replace(" ", "_"), cost)})
	_preview.put(k)

func _reset() -> void:
	if _tab in ["keys", "pad"]:
		Controls.reset("", _tab == "pad")
		for r: KeyRow in _keys:
			r.refresh()
	for k: String in TABS[_tab]:
		Settings.put(k, Settings.DEFAULTS[k])
	_look("keys" if _tab == "keys" else str(TABS[_tab][0]))

func step_tab(d: int) -> void:
	var all: Array = TABS.keys()
	_go(all[wrapi(all.find(_tab) + d, 0, all.size())])

func _unhandled_input(event: InputEvent) -> void:
	if KeyRow.busy:
		return
	var d: int = int(event.is_action_pressed("ui_page_down")) - int(event.is_action_pressed("ui_page_up"))
	if d != 0:
		step_tab(d)
		get_viewport().set_input_as_handled()
		return
	super(event)
