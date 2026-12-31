extends "res://tests/scenarios/spells_play.gd"
## The glow-ups that spells_play does not have, with real keys: way out, piano, frenzy, halo that saves, hamster ball, falling wall. --only=bubble,.. --far=5
func _play() -> void:
	ctx.on("surf", func(e: Dictionary) -> void: if str(e.get("a")) == "add": print("[surf] %s at %s, I am at %s" % [e.get("kind"), e.get("pos"), ctx.player.pos]))
	for q: Array in [["pocket_hole", [], 3.0], ["toon_trouble", ["piano"], 3.0], ["thunder", ["round", "stun"], 3.0], ["halo", ["save", "choir"], 3.0], ["bubble", ["hamster"], 5.0], ["ice_wall", ["topple"], 4.0]]:
		if Args.text("only", "") != "" and not Args.text("only").split(",").has(q[0]):
			continue
		await _crowd(9)
		dev("forget")
		await wait(0.1)
		dev("spell", {"id": q[0], "slot": 0, "with": q[1], "luck": "anvil"})
		check(await until(func() -> bool: return ctx.abilities.carries(q[0]), 3.0), "carries " + q[0])
		await _fresh(q[0])
		dev("freeze", {"on": q[0] == "halo"})
		_aim(float(Args.text("far", "5")), 0.0, 0.0)
		var cues: Array = [[0.25, func() -> void: _press(q[0], 0.08 if q[0] == "bubble" else 0.4)]]
		if q[0] == "ice_wall":
			cues.append([1.9, func() -> void: _press(q[0], 0.08)])
		if q[0] == "bubble":
			cues.append([1.2, func() -> void: hold("move_forward", true)])
		await film("w_" + q[0], q[2], cues)
		hold("move_forward", false)
		await wait(0.5)
