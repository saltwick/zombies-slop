extends TestCase
## Every page of the panel opens, lists its rows and draws a detail for them. A script error in any page fails this.

const Host := preload("res://ui/dev/dev_host.gd")
const Lint := preload("res://ui/dev/dev_lint.gd")

func _host() -> CanvasLayer:
	await tree.process_frame # the root is still setting up when the first test starts
	var host: CanvasLayer = Host.new()
	tree.root.add_child(host)
	Args.all["dev"] = true
	host.open()
	Args.all.erase("dev")
	return host

func test_every_page_builds() -> void:
	var host: CanvasLayer = await _host()
	await tree.process_frame
	var window: Control = host.window
	eq(window.pages.size(), window.PAGES.size(), "all pages load")
	for i: int in window.pages.size():
		window.show_index(i)
		await tree.process_frame
		var page: RefCounted = window.pages[i]
		var rows: Array = page.rows()
		ok(not rows.is_empty() or page.title() == "Data health", "%s has rows" % page.title())
		var full: Control = page.full()
		if full != null: # the probe builds a second, unparented page
			full.free()
			continue
		var step: int = maxi(1, rows.size() / 12)
		for n: int in range(0, rows.size(), step):
			var d: Control = page.detail(str(rows[n]["id"]))
			ok(d != null, "%s detail of %s" % [page.title(), rows[n]["id"]])
			if d != null:
				d.free()
	host.close()
	host.queue_free()
	await tree.process_frame

func test_every_item_has_a_row_action() -> void:
	var host: CanvasLayer = await _host()
	var win: Control = host.window
	var tables := {
		"weapons": {"weapons": ""}, "perks": {"perks": ""}, "glowups": {"glowups": ""}, "zombies": {"zombies": ""},
		"gear": {"knives": "knife:", "gloves": "glove:", "crates": "crate:"},
		"magic": {"schools": "school:", "spells": "spell:"}, "ground": {"statuses": "status:", "surfaces": "surface:"},
		"mods": {"mods": "mod:", "signatures": "sig:"}, "loot": {"powerups": "power:", "cards": "card:", "drinks": "drink:"},
	}
	for name: String in tables:
		win.show_page(name)
		var ids: Array = win._table._buttons.keys().map(func(it: TreeItem) -> String: return it.get_metadata(0))
		for table: String in tables[name]:
			for id: String in Data.t(table):
				ok(ids.has(tables[name][table] + id), "%s has an action for %s" % [name, id])
		for box: HBoxContainer in win._table._buttons.values():
			for button: Button in box.get_children():
				ok(button.disabled and button.tooltip_text == "Start a test game first", "disabled " + button.text)
	win.show_page("maps")
	eq(win._table._buttons.size(), MapLoader.ids().size(), "all maps")
	for box: HBoxContainer in win._table._buttons.values():
		ok(not box.get_child(0).disabled, "can start from the menu")
	host.close()
	host.queue_free()
	await tree.process_frame

func test_search_looks_through_every_page() -> void:
	var host: CanvasLayer = await _host()
	await tree.process_frame
	var window: Control = host.window
	window._search.text_changed.emit("ray")
	await tree.process_frame
	var pages: Dictionary = {}
	for hit: Array in window._hits.values():
		pages[hit[0]] = true
	ok(pages.size() > 1, "'ray' is found on several pages, got %d" % pages.size())
	host.close()
	host.queue_free()
	await tree.process_frame

func test_lint_runs() -> void:
	var found: Array = Lint.run()
	for r: Dictionary in found:
		ok(r.has("severity") and r.has("where") and r.has("what"), "a finding is complete")
	print("        data health: %d errors, %d warnings" % [found.filter(func(r: Dictionary) -> bool: return r["severity"] == "error").size(), found.filter(func(r: Dictionary) -> bool: return r["severity"] == "warn").size()])
	for r: Dictionary in found.slice(0, 40):
		print("          %s %s %s: %s" % [r["severity"], r["check"], r["where"], r["what"]])

func test_shader_defaults_and_old_saves() -> void:
	for saved: Dictionary in [{}, {"amount": 0}, {"look": 0.0}]:
		eq(WorldLook.from_save(saved).strength, 0.6, "old untouched default")
	eq(WorldLook.from_save({"amount": 0.8}).strength, 0.8, "explicit legacy strength")
	eq(WorldLook.from_save({"version": 2, "strength": 0.0}).strength, 0.0, "Bright is now explicit")
	var before := WorldLook.values()
	for name: String in WorldLook.PRESETS:
		WorldLook.apply(WorldLook.PRESETS[name], false)
		var v := WorldLook.values()
		eq(WorldLook.from_save(v.merged({"version": 2})), v, name)
		eq(WorldLook.light_params().dark, v.strength, "world follows " + name)
		eq(WorldLook.paper().get_shader_parameter("strength"), v.strength, "menu follows " + name)
	WorldLook.apply(before, false)
