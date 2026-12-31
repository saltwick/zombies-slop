extends Node
## Autoload `App`. Owns the whole session: hosting, joining, lobby state, starting and leaving. The UI reads `App.state` and `App.lobby` and calls the functions below.
## States: menu, connecting, lobby, game, over, reconnecting. Every change comes with state_changed(state).

signal state_changed(state: String)
signal feedback_packet(m: Dictionary)
signal lobby_changed
signal join_failed(reason: String)    # ready-to-show text; App.last_why has the code word (version, code, full, busy, kicked, host_left ...)
signal lobby_event(e: Dictionary)      # chat, toasts and the like while no game is on screen (lobby, game over)
signal pause_changed(on: bool)          # time stands still, or runs again
signal game_ready(ctx: RefCounted)           # a new Game node exists and its modules are set up

const UI_ROOT := preload("res://ui/ui_root.gd")
const UI_ROOTS: Array[String] = ["res://ui/ui_root.tscn", "res://ui/ui_root.gd", "res://ui/ui.tscn", "res://ui/ui.gd"]

const EARLY_MS := 500

var state: String = "menu"
## {code, me, host, is_host, phase, map, difficulty, seed, rules, players: [{id, name, color, ready, host, bot, ping}],
##  invite: relay code, address: LAN only, locked: bool, invite_status: text key}
var lobby: Dictionary = {}
var last_why: String = ""
var host_protocol: int = 0            # after last_why == "version": what the host speaks, compare with Protocol.VERSION. 0 = the host did not say
var game: Game = null
var ctx: Ctx = null                   # of the running game, null outside
var net: NetClient = null
var server: GameServer = null         # when I host
const Relay := preload("res://net/relay_link.gd")
var _loading_bytes := 0
var _invite_error := ""
var _remember_after_join := false
var ui: Node = null

const GameLoad := preload("res://client/game_load.gd")
var _loading: GameLoad
var _retired: GameLoad
var _old_game: int = 0 # instance id of the game that queue_free() still has to take away
var _quitting := false
var _quit_code: int = 0
var _g: Dictionary = {}
var _early: Array[Dictionary] = []    # events that came before the game scene existed
var _auto_start: bool = false
var _test_round: int = 0
var paused: bool = false              # the host stopped the time, see hold()
var _holds: Dictionary[String, bool] = {}
var _lan: String = ""
var _after_start: Array[Dictionary] = []

func _ready() -> void:
	get_tree().auto_accept_quit = false
	process_priority = -100 # network first, then everything that uses it
	Controls.install()
	# A guest and the dev validator can compile maps without ever opening a SimHost.
	Layout.rule_table()
	MapRows.bodies()
	SlideBuild.table()
	WorldLook.rows()
	WorldLook.values()
	GameLoad.prepare_tags()
	Data.reloaded.connect(GameLoad.prepare_tags)

## Called once by main.gd. Tests do not call it, so they get a silent App.
func boot() -> void:
	if Args.has("server"):
		_boot_server()
		return
	if Args.has("scenario") and ResourceLoader.exists("res://tests/scenario_runner.gd"): # not part of release builds
		var runner: Node = (load("res://tests/scenario_runner.gd") as GDScript).new()
		add_child(runner)
		runner.call("start", Args.text("scenario"))
		return
	_load_ui()
	if Args.has("join"):
		join(Args.text("join"))
	elif Args.has("quick"):
		quick_play()
	elif Args.has("host"):
		host()
	else:
		_set_state("menu", true)

func _load_ui() -> void:
	for path: String in UI_ROOTS:
		if ResourceLoader.exists(path):
			var res: Resource = UI_ROOT if path == "res://ui/ui_root.gd" else load(path)
			ui = res.instantiate() if res is PackedScene else (res.new() if res is GDScript and res.can_instantiate() else null)
			if ui:
				add_child(ui)
				return
	ui = StandInMenu.new()
	add_child(ui)

func _boot_server() -> void:
	Engine.max_fps = 250
	server = GameServer.new()
	add_child(server)
	server.serve_public(_options({}))
	var want: int = Args.num("port", Protocol.PORT)
	if not server.listen(want, true):
		printerr("port %d is taken" % want)
		get_tree().quit(1)
		return
	print("[server] listening on port %d, protocol %d" % [server.port, Protocol.VERSION])

# ---- what the UI calls ----
## opts: map, difficulty, seed, closed (bool: nobody can join), port, bots, name, color
func host(opts: Dictionary = {}) -> void:
	Trail.mark("host a game")
	leave()
	server = GameServer.new()
	server.name = "Server"
	add_child(server)
	net = _new_client()
	net.start_local(server.host_private(_options(opts)), _who(opts))
	_set_state("connecting")
	server.invite_changed.connect(_refresh_lobby)
	if not opts.get("closed", false) and (opts.has("port") or Args.has("port")):
		var strict: bool = Args.has("port") and not opts.has("port")
		if not server.listen(int(opts.get("port", Args.num("port", Protocol.PORT))), strict):
			last_why = "port"
			push_warning("no free port, friends cannot join")

## The UI chooses LAN explicitly. Command-line tools can still pass an address.
func join(address: String, opts: Dictionary = {}) -> void:
	Trail.mark("join a game")
	leave()
	var line := Relay.invitation(address)
	if not opts.get("lan", false) and (opts.get("online", false) or Relay.clean(address) != ""):
		if line.is_empty():
			_fail("code")
			return
		if line.url == "" or (line.url != Relay.endpoint() and opts.get("approved", "") != line.url):
			_fail("offline")
			return
		_remember_after_join = line.url != Relay.endpoint()
		net = _new_client()
		net.start_online(line.url, line.code, _who(opts))
		_set_state("connecting")
		return
	var to: Dictionary = Protocol.parse_address(address)
	if to.is_empty():
		_fail("address")
		return
	net = _new_client()
	net.start_remote(to["url"], _who(opts).merged({"code": to["code"], "create": opts.get("create", false)}))
	_set_state("connecting")

## Alone, straight into a game.
func quick_play(opts: Dictionary = {}) -> void:
	host(opts.merged({"closed": not Args.has("port")}))
	_auto_start = true
	_test_round = int(opts.get("test_round", 0))

func leave() -> void:
	_remember_after_join = false
	Trail.mark("leave: stop net and server")
	_auto_start = false
	_after_start.clear()
	_early.clear()
	_g = {}
	_holds.clear()
	_set_paused(false)
	if net:
		net.quit()
		net = null
	if server:
		server.shutdown()
		server.free()
		server = null
	_close_game()
	_invite_error = ""
	lobby = {}
	_lan = ""
	if state != "menu":
		_set_state("menu")

## Starts the game, or the next one after a game over. Leader only.
func start() -> void:
	send({"t": "restart" if _g.get("phase") == "over" else "start"})

## A menu wants the time to stand still, or no longer. Works only alone; with friends the game runs on. `who`: one name per menu.
func hold(who: String, on: bool) -> void:
	if on == _holds.has(who):
		return
	if on:
		_holds[who] = true
	else:
		_holds.erase(who)
	if server != null: # the room decides, it knows who is really there
		send({"t": "pause", "on": not _holds.is_empty()})

## My own game with nobody else in it. Bots do not count.
func can_pause() -> bool:
	return server != null and _g.get("phase") == "play" and (_g.get("players", []) as Array).filter(func(r: Dictionary) -> bool: return not r.get("bot", false) and r.get("online", true)).size() == 1

func _set_paused(on: bool) -> void:
	if paused == on:
		return
	paused = on
	Trail.mark("pause" if on else "go on")
	if game and _loading == null:
		if on:
			game.propagate_notification(NOTIFICATION_APPLICATION_FOCUS_OUT) # let go of every key: their release will not be heard
			if not ctx.player.auto and DisplayServer.get_name() != "headless":
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		game.process_mode = Node.PROCESS_MODE_DISABLED if on else Node.PROCESS_MODE_INHERIT # movement, particles, tweens and sounds stop with it
	if net and not on:
		net.snaps.resync()
	pause_changed.emit(on)

func to_lobby() -> void:
	send({"t": "lobby"})

## set_lobby("map", "big") or set_lobby({"map": "big", "seed": 7}). Keys: map, difficulty, seed, rules. Leader only.
func set_lobby(key: Variant, value: Variant = null) -> void:
	var m: Dictionary = (key as Dictionary).duplicate() if key is Dictionary else {str(key): value}
	m["t"] = "set"
	send(m)

func kick(id: int) -> void:
	send({"t": "kick", "id": id})

func make_host(id: int) -> void:
	send({"t": "host", "id": id})

func make_leader(id: int) -> void:
	make_host(id)

func ready_up(on: bool) -> void:
	ready(on)

func chat(text: String) -> void:
	send({"t": "chat", "m": text})

func add_bot() -> void:
	send({"t": "bot", "on": true})

func ready(on: bool) -> void:
	send({"t": "ready", "on": on})

func set_me(player_name: String, color: int) -> void:
	Settings.put("name", player_name)
	Settings.put("color", color)
	if net:
		net.set_who(player_name, color)

func send(m: Dictionary) -> void:
	if net:
		net.send(m)

func invite_friends() -> void:
	if not server or server.port:
		return
	var url := Relay.endpoint()
	if url != "":
		server.invite(url)
		net.relay = server.relay
	_refresh_lobby()

func open_lan() -> void:
	if server and (not server.relay or server.relay.state == Link.CLOSED):
		server.relay = null
		net.relay = null
		if not server.listen(Protocol.PORT):
			_invite_error = "net_port"
		_refresh_lobby()

func invite_line() -> String:
	var code := str(lobby.get("invite", ""))
	return Relay.Address.copy_line(server.relay.origin(), code) if server and server.relay else code

func lock_invites() -> void:
	if server and server.relay:
		server.relay.control({"op":"lock", "on": not server.relay.locked})

var is_leader: bool:
	get: return lobby.get("is_host", false)
var my_id: int:
	get: return net.my_id if net else -1

func is_host() -> bool:
	return is_leader

# ---- numbers for the debug overlay ----
func debug_stats() -> Dictionary:
	var out: Dictionary = {"fps": Engine.get_frames_per_second(), "ping": net.ping if net else 0, "delay_ms": roundi(net.snaps.delay * 1000.0) if net else 0}
	if server:
		out["tick"] = server.stats()
	return out

func debug_line() -> String:
	var d: Dictionary = debug_stats()
	var t: Dictionary = d.get("tick", {})
	return "fps %d  ping %d  buffer %d ms%s" % [d["fps"], d["ping"], d["delay_ms"], "" if t.is_empty() else "  tick avg %.2f p99 %.2f max %.2f ms" % [t["avg"], t["p99"], t["max"]]]

# ---- inside ----
func _options(opts: Dictionary) -> Dictionary:
	return {
		"map": str(opts.get("map", Args.text("map", "classic"))),
		"difficulty": str(opts.get("difficulty", Args.text("difficulty", "normal"))),
		"seed": int(opts.get("seed", Args.num("seed", 0))),
		"bots": int(opts.get("bots", Args.num("bots", 0))),
		"dev": OS.has_feature("editor") and (Args.dev() or bool(opts.get("dev", false))),
	}

func _who(opts: Dictionary) -> Dictionary:
	return {"name": str(opts.get("name", Args.text("name", str(Settings.value("name"))))), "color": int(opts.get("color", Args.num("color", int(Settings.value("color")))))}

func _new_client() -> NetClient:
	var c := NetClient.new()
	c.message.connect(_on_message)
	c.lost.connect(func() -> void: _set_state("reconnecting"))
	c.back.connect(func() -> void: _set_state(_state_for(str(_g.get("phase", "lobby")))))
	c.ended.connect(_on_ended)
	return c

func _process(dt: float) -> void:
	if net:
		net.poll(dt)
	# Mesh readbacks may wait for the next render frame. A cancelled build
	# retains sole access to the prototype caches until its worker stops.
	if _retired:
		if _retired.thread.is_alive():
			return
		_retired.discard()
		_retired = null
	if _quitting:
		get_tree().quit(_quit_code)
	elif _loading:
		_advance_load()

func _on_message(m: Dictionary) -> void:
	if m["t"] == "feedback":
		feedback_packet.emit(m)
		return
	if _loading:
		if m["t"] == "g" and (m["phase"] == "lobby" or (m["phase"] == "play" and Game.key_of(m) != Game.key_of(_loading.state))):
			_close_game()
		else:
			_loading_bytes += var_to_bytes(m).size()
			if _loading.inbox.size() >= 8192 or _loading_bytes > 32 << 20:
				_fail("rate")
				return
			_loading.inbox.append(m)
			return
	if m["t"] == "pause":
		_set_paused(m.get("on") == true)
		return
	if m["t"] == "g":
		_on_state(m)
		return
	if game:
		game.on_message(m)
	if m["t"] == "e" and (game == null or _g.get("phase") == "over"):
		lobby_event.emit(m)
		# Joining an existing game can send a teleport before the first state.
		var now: int = Time.get_ticks_msec()
		while game and not _early.is_empty() and now - int(_early[0]["at_ms"]) > EARLY_MS:
			_early.pop_front()
		if _early.size() < 200 and var_to_bytes(m).size() <= 32768:
			_early.append(m.merged({"at_ms": now}))

func _on_state(g: Dictionary) -> void:
	if _remember_after_join and net and net.in_game and net.relay and net.relay.seats.has(net.relay.seat):
		_remember_after_join = false
		Relay.Address.remember(net.relay.origin())
	var was: String = str(_g.get("phase", ""))
	_g = g
	var phase: String = str(g["phase"])
	if phase == "lobby":
		_close_game()
		_early.clear()
	elif phase == "play" and (game == null or game.layout_key != Game.key_of(g) or was == "over"):
		_close_game()
		_open_game(g, was == "over")
		return
	elif game:
		game.on_message(g)
	_refresh_lobby()
	if was != phase and net and net.in_game:
		_set_state(_state_for(phase))
	if phase == "lobby" and _auto_start and is_host():
		_auto_start = false
		_after_start = _start_extras()
		start()
	elif phase == "play" and not _after_start.is_empty():
		var list: Array[Dictionary] = _after_start
		_after_start = []
		for m: Dictionary in list:
			send(m)

func _state_for(phase: String) -> String:
	return {"play": "game", "over": "over"}.get(phase, "lobby")

func _start_extras() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if _test_round > 0:
		for cmd: String in ["god", "power", "doors"]:
			out.append({"t": "dev", "cmd": cmd, "on": true})
		out.append({"t": "dev", "cmd": "round", "n": _test_round, "panel": true})
		_test_round = 0
	elif Args.has("round"):
		out.append({"t": "dev", "cmd": "round", "n": Args.num("round", 1)})
	return out

func _open_game(g: Dictionary, again: bool = false) -> void:
	Trail.mark("open game: map %s, seed %s, layout %s%s" % [g.get("map"), g.get("seed"), JSON.stringify(g.get("layout", {})), ", again" if again else ""])
	_loading_bytes = 0
	_loading = GameLoad.new()
	for m: Dictionary in _early:
		if not again or Time.get_ticks_msec() - int(m["at_ms"]) <= EARLY_MS:
			_loading.inbox.append(m)
	_early.clear()
	_loading.configure(g, net.my_id)
	_set_state("connecting")

func _advance_load() -> void:
	if not _loading.started_build:
		if _old_game != 0 and is_instance_id_valid(_old_game):
			return # never build a world in the same moment the last one is taken apart
		_old_game = 0
		_loading.start()
	_loading.frames += 1
	if _loading.thread.is_alive():
		return
	if game == null:
		Trail.mark("world is built, make the game")
		_loading.join()
		game = Game.new()
		game.process_mode = Node.PROCESS_MODE_DISABLED
		add_child(game)
		game.setup(net, _loading)
	if _loading.remaining < 0:
		if not game.add_modules():
			return
		_loading.begin_warmup()
		return
	if _loading.remaining > 0:
		_loading.remaining -= 1
		return
	var loaded := _loading
	_loading = null
	Trail.mark("warm-up done, show the game")
	loaded.finish()
	game.process_mode = Node.PROCESS_MODE_INHERIT
	ctx = game.ctx
	var connection := net
	game_ready.emit(ctx)
	_refresh_lobby()
	if ctx != loaded.context: # a listener left while we were announcing this game
		return
	_set_state("game" if net.in_game else "reconnecting")
	for m: Dictionary in _after_start:
		send(m)
	_after_start.clear()
	for m: Dictionary in loaded.inbox:
		if net != connection:
			break
		_on_message(m)

func _close_game() -> void:
	if _loading:
		Trail.mark("drop a world that is still loading")
		if _loading.thread.is_alive():
			_loading.cancel()
			_retired = _loading
		else:
			_loading.discard()
		_loading = null
	if game:
		Trail.mark("close game: take it out")
		remove_child(game) # now, not at the end of the frame: the next one may start in the same message
		Trail.mark("close game: dispose ctx")
		game.ctx.dispose()
		# These caches are keyed by this world's id and this load's animation ids.
		CharRig.forget()
		PlayerBody._tops.clear()
		Trail.mark("close game: free nodes at the end of this frame")
		_old_game = game.get_instance_id()
		game.queue_free()
		game = null
		ctx = null

func _refresh_lobby() -> void:
	if _g.is_empty() or net == null:
		return
	var rows: Array = []
	for r: Dictionary in _g.get("players", []):
		rows.append({"id": r["id"], "name": r["name"], "color": r["color"], "ready": r.get("ready", false), "host": r["id"] == _g.get("host"), "bot": r.get("bot", false), "ping": r.get("ping", 0)})
	var rlink: Relay = server.relay if server else null
	var status := _invite_error
	if rlink:
		status = "net_" + rlink.close_why if rlink.state == Link.CLOSED else ("invite_starting" if rlink.state != Link.OPEN else "invite_open")
	lobby = {
		"code": _g.get("code", ""), "me": net.my_id, "host": _g.get("host", 0), "is_host": _g.get("host") == net.my_id, "phase": _g["phase"],
		"map": _g.get("map", ""), "difficulty": _g.get("difficulty", ""), "seed": _g.get("seed", 0), "rules": _g.get("rules", []), "players": rows,
		"local_host": server != null, "address": _lan_address(), "locked": rlink != null and rlink.locked,
		"invite": Relay.display(rlink.invite) if rlink and rlink.state == Link.OPEN else "",
		"invite_status": status, "enabled": Relay.endpoint() != "",
	}
	if _g.has("result"):
		lobby["result"] = _g["result"]
	lobby_changed.emit()

func _lan_address() -> String:
	if server == null or server.port == 0:
		return ""
	if not _lan.is_empty():
		return _lan
	_lan = "localhost:%d" % server.port
	for a: String in IP.get_local_addresses():
		if a.count(".") == 3 and (a.begins_with("192.168.") or a.begins_with("10.")):
			_lan = "%s:%d" % [a, server.port]
			break
	return _lan

func _on_ended(why: String) -> void:
	if why == "quit":
		leave()
	else:
		host_protocol = net.their_version if net else 0
		_fail(why)

func _fail(why: String) -> void:
	leave()
	last_why = why
	if state != "menu":
		_set_state("menu")
	join_failed.emit(Data.text("net_" + why))

func _set_state(s: String, force: bool = false) -> void:
	if s == state and not force:
		return
	state = s
	Trail.mark("screen " + s)
	state_changed.emit(s)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		request_quit()

## The only clean way out: a world that is still being built needs running frames to stop. Everything that ends the game calls this.
func request_quit(code: int = 0) -> void:
	Trail.mark("quit, code %d" % code)
	_quitting = true
	_quit_code = code
	leave() # friends hear why it ends, connections and the thread stop

func _exit_tree() -> void:
	# Prototypes never enter the tree. Free their rendering instances while the
	# rendering server and the meshes they reference are both still alive.
	if server:
		server.shutdown()
	if _retired:
		_retired.discard()
	if _loading:
		_loading.discard()
	if ctx:
		ctx.dispose()
	GameLoad.release()
	Trail.mark("game resources released")
