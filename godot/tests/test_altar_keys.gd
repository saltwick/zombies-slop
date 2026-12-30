extends TestCase
## The spell keys beside an altar: they buy only when I mean it (client/interact.gd, data/stations.json key_after and key_room).

func test_keys_buy_only_on_purpose() -> void:
	var c := Ctx.new()
	var me := Player.new()
	c.player = me
	me.mover = Mover.new()
	c.time = 10.0
	var use: Node = (load("res://client/interact.gd") as GDScript).new()
	use.ctx = c
	use.target = {"type": "spot", "id": "altar_a:0"}
	use._keep_aim()
	ok(not use._means_it(), "just swept past it: the key casts")
	c.time = 10.5
	use._keep_aim()
	ok(use._means_it(), "looked at it for a moment: the key buys")
	var z := ZView.new()
	z.state = E.ZS.CHASE
	z.pos = Vector3(0, 0, 2)
	c.zombies[1] = z
	ok(use._means_it(), "one behind me: I am here to shop")
	z.pos = Vector3(0, 0, -2)
	ok(not use._means_it(), "one in my face: the key casts")
	z.state = E.ZS.DEAD
	ok(use._means_it(), "a dead one does not count")
	use.target = {"type": "spot", "id": "altar_a:1"}
	ok(not use._means_it(), "another spell: starts again")
	use.free()
	me.free()
