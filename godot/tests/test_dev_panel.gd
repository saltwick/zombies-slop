extends TestCase
## Every page of the panel opens, lists its rows and draws a detail for them. A script error in any page fails this.

const Host := preload("res://ui/dev/dev_host.gd")
const Lint := preload("res://ui/dev/dev_lint.gd")

func _host() -> CanvasLayer:
	await tree.process_frame # the root is still setting up when the first test starts
	var host: CanvasLayer = Host.new()
	tree.root.add_child(host)
	host.open()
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
