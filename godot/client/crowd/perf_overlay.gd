extends CanvasLayer
## Lightweight F3 overlay. Leave the profiler off between uses.
class Graph extends Control:
	var frames := PackedFloat32Array()
	var cursor := 0
	func _init() -> void:
		frames.resize(180)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		draw_rect(Rect2(0,0,396,157),Color("15122be8"))
		draw_rect(Rect2(14,98,368,48),Color("0e1020"))
		for i in frames.size():
			var ms := frames[(cursor+i)%frames.size()]
			var col := Color("68eed6") if ms <= 6.25 else (Color("ffcf65") if ms < 10.0 else Color("ff744d"))
			draw_rect(Rect2(18+i*2,144-minf(ms*2.0,44),1.7,minf(ms*2.0,44)),col)
		draw_line(Vector2(14,131.5),Vector2(382,131.5),Color("ffffff88"))

var graph := Graph.new()
var label := Label.new()
var ctx: RefCounted
var _rid: RID
var _refresh := 0.0
var _stamp := 0
var _main := 0.0
var _frame := 0

func setup(context: RefCounted) -> void:
	ctx = context
	layer = 95
	add_child(graph)
	graph.position = Vector2(16,16)
	graph.add_child(label)
	label.position = Vector2(13,6)
	label.add_theme_color_override("font_color",Color("f8f5df"))
	label.add_theme_font_size_override("font_size",15)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rid = get_viewport().get_viewport_rid()
	get_tree().process_frame.connect(_begin)
	RenderingServer.frame_pre_draw.connect(_end)
	_toggle(Args.dev())

func _input(ev: InputEvent) -> void:
	if ev is InputEventKey and ev.pressed and not ev.echo and ev.keycode == KEY_F3:
		_toggle(not visible)
		get_viewport().set_input_as_handled()

func _toggle(enabled: bool) -> void:
	visible = enabled
	_frame = Time.get_ticks_usec()
	_refresh = 0
	if Args.text("scenario") != "bench_horde":
		RenderingServer.viewport_set_measure_render_time(_rid,enabled)

func _begin() -> void:
	if not visible:
		return
	_stamp = Time.get_ticks_usec()
	var dt := (_stamp-_frame)*0.000001
	_frame = _stamp
	graph.frames[graph.cursor] = dt*1000.0
	graph.cursor = (graph.cursor+1)%graph.frames.size()
	_refresh -= dt
	if _refresh > 0:
		return
	_refresh = 0.2
	var cpu := RenderingServer.viewport_get_measured_render_time_cpu(_rid)
	var gpu := RenderingServer.viewport_get_measured_render_time_gpu(_rid)
	var net := "offline"
	if "net" in ctx and ctx.net:
		net = "%d ms  %s" % [ctx.net.ping,ctx.net.bytes_note]
	var tick := "offline" if net == "offline" else "remote"
	var stats: Dictionary = App.debug_stats().get("tick",{})
	if stats.has("avg"):
		tick = "%.2f ms" % stats.avg
	label.text = "%d FPS     %d draws     %dK triangles\n" % [Engine.get_frames_per_second(),Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)/1000.0)]
	label.text += "Main %.2f   Render %.2f   GPU %.2f ms\n" % [_main,cpu,gpu]
	label.text += "Sim %s     Zombies %d / %d\n" % [tick,ctx.crowd.visible_count,ctx.zombies.size()]
	label.text += "Network   " + net
	graph.queue_redraw()

func _end() -> void:
	if visible:
		_main = lerpf(_main,(Time.get_ticks_usec()-_stamp)*0.001,0.12)

func _exit_tree() -> void:
	if visible and _rid.is_valid():
		RenderingServer.viewport_set_measure_render_time(_rid,false)
