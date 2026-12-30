extends "res://tests/scenarios/spells_show.gd"
## What spells cost: eight players' worth of casts at once, on and off, same place, same view. Run with --uncapped --quality=high, alone on the card.
## Prints ms per frame of the script and of the whole frame on the graphics card with and without the spells.

func run(_c: Ctx) -> void:
	dev("god")
	await wait(1.0)
	_find_room()
	await tp(at, yaw)
	_aim(8.0, 0.0, 0.8)
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	await _crowd(16)
	dev("freeze", {"on": true})
	var off: Array = await _measure("nothing", Callable(), 5.0)
	var fake: Array[int] = []
	for i: int in 7:
		fake.append(900 + i)
	var on: Array = await _measure("eight casting", func(t: float, n: int) -> void: _all(t, n), 10.0)
	await shot("load")
	var again: Array = await _measure("nothing again", Callable(), 5.0, 9.0)
	print("[scenario] spells: script %.3f ms, gpu +%.2f ms (against %.2f and %.2f without)" % [on[0], on[1] - minf(off[1], again[1]), off[1], again[1]])

var _id: int = 50000
var _patch: int = 900000

## Two casts a second and player, the dearest ones, with everything the sim would say about them.
func _all(_t: float, n: int) -> void:
	var p: int = n % 8
	var spell: String = ["fireball", "frost_shot", "ice_wall", "smite", "halo", "toon_trouble", "firewall", "chain_lightning"][(n + n / 8) % 8]
	var to: Vector3 = _fwd(6.0 + (n % 3) * 2.5, (p - 3.5) * 1.1)
	_id += 1
	var pid: int = 900 + p
	ctx.emit("cast", {"k": "cast", "id": _id, "pid": pid, "school": Data.row("spells", spell)["school"], "spell": spell, "free": true, "a": "start", "o": at + Vector3(p * 0.4 - 1.5, 1.6, 0), "d": (to - at).normalized(), "at": to})
	var kind: String = {"fireball": "fire", "frost_shot": "ice", "ice_wall": "live_water", "smite": "water", "halo": "holy", "toon_trouble": "hole", "firewall": "fire", "chain_lightning": "steam"}[spell]
	_patch += 1
	ctx.emit("surf", {"k": "surf", "a": "add", "id": _patch, "kind": kind, "pos": to, "r": 2.4, "by": pid, "ttl": 5.0, "power": 1.0})
	match spell:
		"fireball", "frost_shot": ctx.emit("spell", {"k": "spell", "a": "land", "id": _id, "pid": pid, "spell": spell, "pos": to + Vector3.UP * 0.5, "r": 4.0, "n": 3})
		"smite": ctx.emit("spell", {"k": "spell", "a": "land", "id": _id, "pid": pid, "spell": spell, "pos": to, "r": 2.2, "top": to.y + 4.0})
		"halo": ctx.emit("spell", {"k": "spell", "a": "land", "id": _id, "pid": pid, "spell": spell, "pos": to, "r": 3.0})
		"ice_wall":
			var rows: Array = []
			for i: int in 5:
				rows.append({"i": i, "pos": to + Vector3((i - 2) * 1.2, 0, 0), "w": 1.2, "h": 2.6, "y": 0.0, "hp": 1.0})
			ctx.emit("wall", {"k": "wall", "a": "add", "id": _id, "pid": pid, "yaw": 0.0, "rise": 0.5, "ttl": 2.0, "thick": 0.8, "spikes": false, "blocks": rows})
			for i: int in 5:
				get_tree().create_timer(1.6 + 0.05 * i).timeout.connect(ctx.emit.bind("wall", {"k": "wall", "a": "break", "id": _id, "i": i, "how": "smash"}))
		"toon_trouble":
			ctx.emit("spell", {"k": "spell", "a": "roll", "id": _id, "pid": pid, "spell": spell, "pos": to, "r": 2.4, "secs": 0.7, "what": "anvil", "height": 6.0})
			get_tree().create_timer(0.7).timeout.connect(ctx.emit.bind("spell", {"k": "spell", "a": "land", "what": "anvil", "id": _id, "pid": pid, "spell": spell, "pos": to, "r": 2.4, "n": 2}))
		"chain_lightning":
			var pts: Array = [at + Vector3.UP * 1.4]
			for i: int in 6:
				pts.append(_fwd(5.0 + i, (i % 3 - 1) * 1.5) + Vector3.UP)
			ctx.emit("chain", {"k": "chain", "pts": pts})
	if n % 6 == 0:
		ctx.emit("react", {"k": "react", "kind": ["steam_bath", "big_freeze", "overcharge", "fanned_flames"][(n / 6) % 4], "pos": to, "r": 2.6, "by": pid, "with": []})

func _measure(what: String, each: Callable, secs: float, skip: float = 1.0) -> Array:
	await wait(skip)
	var vp: RID = get_viewport().get_viewport_rid()
	var t0: int = Time.get_ticks_msec()
	var cpu: float = 0.0
	var most: float = 0.0
	var gpu: PackedFloat32Array = []
	var n: int = 0
	var done: int = 0
	while Time.get_ticks_msec() - t0 < int(secs * 1000.0):
		var t: float = (Time.get_ticks_msec() - t0) * 0.001
		while each.is_valid() and done < int(t * 16.0):
			each.call(t, done)
			done += 1
		await get_tree().process_frame
		cpu += ctx.abilities.last
		most = maxf(most, ctx.abilities.last)
		gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(vp))
		n += 1
	gpu.sort()
	var mid: float = gpu[gpu.size() / 2]
	print("[scenario] %-14s script %.3f ms (most %.2f), gpu median %.2f ms, %d frames" % [what, cpu / n, most, mid, n])
	return [cpu / n, mid]
