class_name Ctx
extends RefCounted
## What every client module gets in setup(ctx). One per running game. Event bus, the latest world state and handles to the other modules.
## Modules put themselves here in setup(): ctx.fx = self, ctx.hud = self, ... Anything may be null: check before use.

# state from the server
var G: Dictionary = {"phase": "lobby", "round": 0, "players": []}
var me: Dictionary = {}               # my row in G.players, {} before the first one
var my_id: int = -1
var stats: Stats = Stats.new()        # mine, rebuilt when my row's fx change
var zombies: Dictionary[int, ZView] = {}
var players: Dictionary[int, PView] = {}   # the others, and me while dancing or dead is watched from outside
var time: float = 0.0                 # seconds since the game scene started, stops with a paused window
var dt: float = 0.0
var dev: bool = false

# handles
var game: Node                        # client/game.gd
var net: NetClient
var scene: Node3D                     # parent for anything in the world
var camera: Camera3D
var player: Player
var grid: MapGrid
var layout: Layout                    # what the variant roll changed this run: picks, rules, notes. null on maps without variants
var ground: GroundPatches             # ice, water, fire on the floor as movement sees them
var world: Node                       # visual world
var fx: Node
var audio: Node
var hud: Node
var weapons: Node
var abilities: Node
var spell_keys: Node
var interact: Node
var crowd: Node

var _carousel_angle: float = 0.0
var _handlers: Dictionary = {}        # kind -> Array[Callable]

## Server events by kind ("zdie", "boom", ...), plus "g" (state changed), "phase" (new, old), "welcome", "snapshot", "zspawn", "zgone".
## The callable gets one Dictionary. Freed objects drop out by themselves.
func on(kind: String, fn: Callable) -> void:
	(_handlers.get_or_add(kind, []) as Array).append(fn)

func off(kind: String, fn: Callable) -> void:
	if _handlers.has(kind):
		(_handlers[kind] as Array).erase(fn)

func emit(kind: String, data: Dictionary = {}) -> void:
	var list: Array = _handlers.get(kind, [])
	var i: int = 0
	while i < list.size():
		var fn: Callable = list[i]
		if fn.is_valid():
			fn.call(data)
			i += 1
		else:
			list.remove_at(i)

func send(m: Dictionary) -> void:
	if net:
		net.send(m)

## My settings value, shortcut.
func setting(key: String) -> Variant:
	return Settings.value(key)

## A player's row in G by id, {} when gone.
func row(id: int) -> Dictionary:
	for r: Dictionary in G.get("players", []):
		if int(r.get("id", -1)) == id:
			return r
	return {}

## True when a menu, chat or picker wants the keyboard and mouse.
func menu_open() -> bool:
	return hud != null and hud.has_method("is_menu_open") and hud.is_menu_open()

func carousel_angle() -> float:
	var now := net.snaps.server_now(net.now()) if net else time
	if now > 0.0 or not G.get("power", false): # keep the last pose while the clock resyncs after a pause
		_carousel_angle = grid.carousel.angle(G, now)
	return _carousel_angle

func playing() -> bool:
	return G.get("phase") == "play"

func sound(name: String, opts: Dictionary = {}) -> void:
	if audio and audio.has_method("play"):
		audio.play(name, opts)

func toast(text: String, color: Color = Color.WHITE) -> void:
	if hud and hud.has_method("toast"):
		hud.toast(text, color)
	else:
		print("[toast] ", text)

## The game is over for this ctx: lets go of everything it holds.
func dispose() -> void:
	net = null
	_handlers.clear()
	zombies.clear()
	players.clear()
