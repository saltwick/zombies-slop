extends TestCase
## Somebody alone can stop the time. With a friend in the game nobody can. And who may use the dev commands.

func _room(opts: Dictionary = {}) -> Room:
	var r := Room.new()
	r.setup({"map": "classic", "seed": 4}.merged(opts))
	r.handle(1, {"t": "join", "name": "Ann"})
	r.handle(1, {"t": "start"})
	return r

func _last_pause(r: Room) -> Variant:
	var said: Variant = null
	for p: Array in r.packets:
		if p[0] is PackedInt32Array:
			var m: Dictionary = Protocol.decode_server(p[1])
			if m.get("t") == "pause":
				said = m["on"]
	r.packets = []
	return said

func test_alone() -> void:
	var r := _room()
	eq(r.sim.G["phase"], "play", "started")
	r.handle(1, {"t": "pause", "on": true})
	ok(r.paused, "stands still")
	eq(_last_pause(r), true, "and says so")
	r.handle(1, {"t": "pause", "on": false})
	ok(not r.paused and _last_pause(r) == false, "runs again")
	r.handle(1, {"t": "pause", "on": true})
	r.handle(1, {"t": "quit"})
	ok(not r.paused, "leaving never leaves a frozen room behind")
	r.dispose()

## Swapping the keys of two spells is told at once, though no tick follows.
func test_spell_keys_while_paused() -> void:
	var r := _room()
	var p: SimPlayer = r.sim.players.values()[0]
	p.spells.assign(["fireball", "thunder"])
	r.handle(1, {"t": "pause", "on": true})
	r.packets = []
	for i: int in 9:
		r.handle(1, {"t": "order", "spells": true, "a": 0, "b": 1})
	eq(Array(p.spells), ["thunder", "fireball"], "nine swaps")
	ok(not r.packets.is_empty(), "and the screen hears of it")
	r.dispose()

func test_a_friend_comes_in() -> void:
	var r := _room()
	r.handle(1, {"t": "pause", "on": true})
	r.packets = []
	r.handle(2, {"t": "join", "name": "Ben"})
	ok(not r.paused and _last_pause(r) == false, "the friend starts the time")
	for peer: int in [1, 2]:
		r.handle(peer, {"t": "pause", "on": true})
		ok(not r.paused and _last_pause(r) == false, "nobody stops it for the other")
	r.handle(2, {"t": "quit"})
	r.handle(1, {"t": "pause", "on": true})
	ok(r.paused, "alone again")
	r.dispose()

func test_not_in_the_lobby() -> void:
	var r := Room.new()
	r.setup({"map": "classic", "seed": 4})
	r.handle(1, {"t": "pause", "on": true})
	r.handle(1, {"t": "join", "name": "Ann"})
	r.handle(1, {"t": "pause", "on": true})
	ok(not r.paused, "there is nothing to stop")
	r.dispose()

func test_the_thread_stands_still() -> void:
	var h := SimHost.new()
	h.start({"map": "classic", "seed": 4})
	h.push(1, {"t": "join", "name": "Ann"})
	h.push(1, {"t": "start"})
	await _wait(func() -> bool: return h.stats()["phase"] == "play", 8.0)
	h.push(1, {"t": "pause", "on": true})
	await _wait(func() -> bool: return false, 0.2)
	h.take()
	await _wait(func() -> bool: return false, 0.5)
	eq(h.take().size(), 0, "nothing happens while paused")
	h.push(1, {"t": "pause", "on": false})
	var seen: Array = []
	await _wait(func() -> bool:
		seen.append_array(h.take())
		return seen.size() > 5, 2.0)
	ok(seen.size() > 5, "and then it goes on")
	h.stop()

func test_who_may_use_dev_commands() -> void:
	for row: Array in [[{"dev": true}, true, false], [{"host_dev": true}, false, false], [{}, false, false]]:
		var r := _room(row[0])
		r.handle(2, {"t": "join", "name": "Ben"})
		for i: int in 2:
			var p: SimPlayer = r.sim.players[r.pid_of[i + 1]]
			eq(r.sim.may_dev(p), row[1 + i], "%s, %s" % [row[0], ["host", "guest"][i]])
		r.dispose()

func _wait(done: Callable, secs: float) -> void:
	var t0: int = Time.get_ticks_msec()
	while not done.call() and Time.get_ticks_msec() - t0 < secs * 1000.0:
		await tree.process_frame
