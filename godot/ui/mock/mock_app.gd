class_name MockApp
extends Node
## Stands in for the App API until it exists and in the gallery: same names, same signals, invented people.

signal state_changed(state: String)
signal lobby_changed
signal join_failed(reason: String)

var state: String = "lobby"
var last_why: String = ""
var host_protocol: int = 0
var lobby: Dictionary = {
	"me": 1, "is_host": true, "code": "KIPP", "invite": "", "address": "", "host": 1, "map": "classic", "difficulty": "normal", "seed": 48213, "rules": ["fog", "double_boxes"], "enabled": true, "local_host": true,
	"players": [
		{"id": 1, "name": "Rat Dad", "color": 0, "ready": true, "ping": 0}, {"id": 2, "name": "Plank Enjoyer", "color": 1, "ready": true, "ping": 24},
		{"id": 3, "name": "Gary the Damp", "color": 2, "ready": false, "ping": 61}, {"id": 4, "name": "Granny Two-Guns", "color": 4, "ready": true, "ping": 143},
		{"id": 5, "name": "Bozo", "color": 3, "ready": false, "ping": 38},
	],
}

func host(_opts: Dictionary = {}) -> void: _go("lobby")
func quick_play(_opts: Dictionary = {}) -> void: _go("game")
func join(_code: String, _opts: Dictionary = {}) -> void: join_failed.emit("code")
func leave() -> void: _go("menu")
func start() -> void: _go("game")
func kick(id: int) -> void:
	lobby["players"] = (lobby["players"] as Array).filter(func(p: Dictionary) -> bool: return p["id"] != id)
	lobby_changed.emit()
func make_host(id: int) -> void:
	lobby["host"] = id
	lobby_changed.emit()
func ready(on: bool) -> void:
	lobby["players"][0]["ready"] = on
	lobby_changed.emit()
func set_me(_who: String, _color: int) -> void: pass
func invite_friends() -> void:
	lobby["invite"] = "K7MP-3R8X"
	lobby["invite_status"] = "invite_open"
	lobby_changed.emit()
func open_lan() -> void:
	lobby["address"] = "localhost:8190"
	lobby_changed.emit()
func lock_invites() -> void:
	lobby["locked"] = not lobby.get("locked", false)
	lobby_changed.emit()
func set_lobby(key: String, value: Variant) -> void:
	lobby[key] = value
	lobby_changed.emit()
func to_lobby() -> void: _go("lobby")
func send(_m: Dictionary) -> void: pass

func _go(s: String) -> void:
	state = s
	state_changed.emit(s)
