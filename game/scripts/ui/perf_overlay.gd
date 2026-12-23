class_name PerfOverlay
extends PanelContainer
## The performance readout in the corner: frames a second, or with detail the frame times, a
## graph of the last few seconds, and what the graphics card is drawing.

const KEEP := 180

var _text: Label
var _graph: Control
var _times := PackedFloat32Array()
var _timer := 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_theme_stylebox_override("panel", UI.box(Color(UI.DARK.BG, 0.72), 6, 8))
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(v)
	_text = UI.label("", 17, UI.DARK.TEXT)
	v.add_child(_text)
	_graph = Control.new()
	_graph.custom_minimum_size = Vector2(230, 46)
	_graph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_graph.draw.connect(_draw_graph)
	v.add_child(_graph)
	RenderingServer.viewport_set_measure_render_time.call_deferred(Engine.get_main_loop().root.get_viewport_rid(), true)


func _process(delta: float) -> void:
	visible = GameState.overlay > 0
	if not visible:
		return
	_times.append(delta * 1000.0)
	if _times.size() > KEEP:
		_times.remove_at(0)
	var full := GameState.overlay == 2
	_graph.visible = full
	if full:
		_graph.queue_redraw()
	_timer -= delta
	if _timer > 0.0:
		return
	_timer = 0.25
	var fps := Engine.get_frames_per_second()
	_text.text = "%d FPS" % fps if not full else report(fps)
	_text.add_theme_color_override("font_color", UI.DARK.GREEN if fps >= 55 else (UI.DARK.AMBER if fps >= 30 else UI.DARK.RED))


func report(fps: float) -> String:
	var sorted := _times.duplicate()
	sorted.sort()
	var worst: float = sorted[int(sorted.size() * 0.99)] if not sorted.is_empty() else 0.0
	var vp := get_tree().root.get_viewport_rid()
	var gpu := RenderingServer.viewport_get_measured_render_time_gpu(vp)
	var cpu := RenderingServer.viewport_get_measured_render_time_cpu(vp) + RenderingServer.get_frame_setup_time_cpu()
	var size := get_tree().root.get_visible_rect().size
	var px := get_tree().root.size
	size = Vector2(px) * get_tree().root.scaling_3d_scale
	return "%d FPS     slowest 1%%: %.1f ms\nGraphics card %.1f ms   Drawing %.1f ms\nGame %.1f ms   Physics %.1f ms\n%d draws   %s triangles\n%d nodes   Memory %d MB\nVideo memory %d MB   3D at %d x %d" % [
		fps, worst, gpu, cpu,
		Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), _short(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)),
		Performance.get_monitor(Performance.OBJECT_NODE_COUNT), Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0,
		Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, size.x, size.y]


static func _short(n: float) -> String:
	return "%.1f M" % (n / 1.0e6) if n >= 1.0e6 else "%d k" % (n / 1000.0)


func _draw_graph() -> void:
	var s := _graph.size
	var top := 50.0
	for ms in [16.7, 33.3]:
		var y: float = s.y * (1.0 - ms / top)
		_graph.draw_line(Vector2(0, y), Vector2(s.x, y), Color(1, 1, 1, 0.16))
	for i in _times.size():
		var ms := minf(_times[i], top)
		var x := s.x * (KEEP - _times.size() + i) / KEEP
		_graph.draw_line(Vector2(x, s.y), Vector2(x, s.y * (1.0 - ms / top)),
			UI.DARK.GREEN if ms < 18.0 else (UI.DARK.AMBER if ms < 34.0 else UI.DARK.RED), 1.3)
