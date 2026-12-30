class_name StandInMenu
extends CanvasLayer
## Plain buttons while there is no real menu in ui/. App uses it only then.

var _box := VBoxContainer.new()
var _text := Label.new()
var _address := LineEdit.new()

func _ready() -> void:
	_box.position = Vector2(40, 40)
	_box.custom_minimum_size.x = 420
	add_child(_box)
	_box.add_child(_text)
	_address.placeholder_text = "address or invite words"
	_box.add_child(_address)
	for row: Array in [["Play alone", App.quick_play], ["Host", App.host.bind({"tunnel": true})], ["Join", func() -> void: App.join(_address.text)], ["Start", App.start], ["Leave", App.leave]]:
		var b := Button.new()
		b.text = row[0]
		b.pressed.connect(row[1])
		_box.add_child(b)
	App.state_changed.connect(_refresh)
	App.lobby_changed.connect(func() -> void: _refresh(App.state))
	App.join_failed.connect(func(why: String) -> void: _text.text = why)
	_refresh(App.state)

func _refresh(s: String) -> void:
	_box.visible = s != "game"
	var names: PackedStringArray = []
	for p: Dictionary in App.lobby.get("players", []):
		names.append(p["name"])
	_text.text = "%s\n%s\ninvite: %s %s\nLAN: %s" % [s, ", ".join(names), App.lobby.get("tunnel", ""), App.lobby.get("invite", ""), App.lobby.get("address", "")]
