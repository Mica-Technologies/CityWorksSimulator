extends Node3D
## Pictures of the metro's stations as riders and train operators see them, on one sheet for each station, and what each view costs:
##   godot --path game res://scenes/station_shots.tscn -- --test --quality=2 [--studio=lowell,loom,crossing,brickyard] [--plain]
## They land in .tmp/a as station_<id>.jpg. --big=1 keeps every picture by itself as well, --only=cab,edge takes only those views, and
## --plain=1 shows the bare walls of the map.

const TILE := Vector2i(800, 450)

var cam := Camera3D.new()
var sky := SkyDome.new()
var m := Metro.new()
var _pics: Array[Image] = []


func _ready() -> void:
	get_window().size = Vector2i(1600, 900)
	Mats.setup()
	RenderingServer.global_shader_parameter_set("detail", 2.0)
	add_child(sky)
	sky.hour = float(GameState.args.get("hour", "15.0"))
	sky.settle()
	cam.near = 0.05
	cam.far = 900.0
	cam.attributes = sky.lens
	add_child(cam)
	cam.current = true
	GameState.player = Player.new()
	var map := Maps.find(GameState.map_id)
	m.set_process(false)
	add_child(m)
	m.net = MetroNet.open(map.dir)
	m.sim = MetroSim.make(m.net)
	m.add_child(m.squares)
	m.squares.setup(map, m.net.data.index)
	m.bed.net = m.net
	m.add_child(m.bed)
	m._gear()
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	for id: String in String(GameState.args.get("studio", "lowell,loom,crossing,brickyard")).split(","):
		_pics.clear()
		if GameState.args.has("tunnel"):
			await _tunnel(m.net.stations[id])
		else:
			await _station(m.net.stations[id])
		_save(id)
	GameState.player.free()
	GameState.player = null
	get_tree().quit()


## A train that stands at this station with its doors open.
func _train(s: MetroNet.Station) -> MetroCars:
	m.sim.populate(12.0 * 3600.0)
	for i in 9000:
		for t in m.sim.trains:
			if t.line == s.line and t.state == "stop" and t.at_stop().get("id", "") == s.id and (t.open[0] or t.open[1]):
				var c := MetroCars.make(t, Color(str(m.net.lines[t.line].color)).srgb_to_linear(), m)
				m.add_child(c)
				for k in 30:
					c.show_(0.0, 0.1)
				return c
		m.sim.step(0.1)
	return null


func _station(s: MetroNet.Station) -> void:
	sky.under = 0.0 if s.open else 1.0
	m.squares.focus = s.c
	m.squares.under = not s.open
	m.squares.near_way = true
	if not GameState.args.has("plain"):
		var t := Time.get_ticks_usec()
		m._dress(s.c)
		print("%s: %.1f ms on the main thread to begin" % [s.id, (Time.get_ticks_usec() - t) / 1000.0])
		t = Time.get_ticks_msec()
		while not m._dressed.all(func(d: MetroDress) -> bool: return d.ready_):
			await get_tree().process_frame
		print("  fitted out after %d ms" % (Time.get_ticks_msec() - t))
	for i in 600:
		await get_tree().process_frame
		if i > 30 and m.squares.settled(s.c, 90.0):
			break
	for i in 900:
		if m._dressed.all(func(d: MetroDress) -> bool: return d.ready_):
			break
		await get_tree().process_frame
	if not GameState.args.has("plain"):
		m.sim.time = 10.0 * 3600.0 + 9.0 * 60.0
		m._dress(s.c)
	await get_tree().create_timer(1.0).timeout
	var i := s.kind == "island"
	var z := 2.9 if i else 5.6
	var track := MetroNet.v3([0, 0, 0]) + Vector3(0, 0, Metro.ISLAND if i else MetroCars.WIDE + 0.6)
	var side := -1.0 if i else 1.0
	# As the operator sees it coming in on the right-hand track.
	await _shoot(s, "cab_far", Vector3(-95, 2.5, track.z - 0.45), Vector3(0, 1.6, track.z), 65.0)
	await _shoot(s, "cab_in", Vector3(-47, 2.5, track.z - 0.45), Vector3(0, 1.7, track.z + side * 0.9), 70.0)
	await _shoot(s, "cab_stop", Vector3(20, 2.5, track.z - 0.45), Vector3(40, 1.9, track.z + side * 2.2), 75.0)
	# And whoever waits.
	await _shoot(s, "platform", Vector3(-20, 2.7, z if i else 5.0), Vector3(20, 2.4, z * 0.5 if i else 4.4), 70.0)
	await _shoot(s, "edge", Vector3(-32, 2.7, 3.0 if i else 5.1), Vector3(-27, 0.9, 4.4 if i else 3.7), 65.0)
	await _shoot(s, "bench", Vector3(31.5, 2.6, 2.6 if i else 4.4), Vector3(34.6, 1.7, 0.0 if i else 7.0), 65.0)
	await _shoot(s, "map", Vector3(23.4, 2.65, 1.9 if i else 5.3), Vector3(24.7, 2.3, 0.0 if i else 7.1), 65.0)
	await _shoot(s, "sign", Vector3(-26.0, 2.7, 2.0 if i else 5.0), Vector3(-31, 3.6, 2.0 if i else 5.0), 60.0)
	await _shoot(s, "wall", Vector3(3, 2.7, 3.4 if i else 4.6), Vector3(1.0, 2.5, 8.2 if i else -7.2), 70.0)
	if not s.steps.is_empty():
		var low := s.to_local(s.steps[0][0])
		var high := s.to_local(s.steps[0][1])
		var d := signf(high.x - low.x)
		await _shoot(s, "stairs", low + Vector3(-d * 4.0, 1.65, 0.5), low + Vector3(d * 4.0, 2.4, 0), 70.0)
		await _shoot(s, "down", high + Vector3(d * 1.2, 1.65, 0.3), high + Vector3(-d * 4.0, -1.2, 0), 70.0)
	if not s.gates.is_empty() and not s.ways.is_empty():
		var g := s.to_local(s.gates[0].lerp(s.gates[-1], 0.5))
		var foot := s.to_local(MetroNet.v3(s.ways[0].foot))
		var o := signf(foot.z)
		await _shoot(s, "gates", g + Vector3(2.4, 1.65, -o * 3.6), g + Vector3(0, 0.9, 0), 70.0)
		await _shoot(s, "hall", Vector3(-9, g.y + 1.65, -o * 3.4), Vector3(9, g.y + 1.3, o * 2.0), 75.0)
		# From the street.
		sky.under = 0.0
		m.squares.under = false
		var p := s.to_local(MetroNet.v3(s.ways[0].p))
		var st := s.to_local(MetroNet.v3(s.ways[0].stair))
		var q := signf(p.x - st.x)
		await _shoot(s, "street", p + Vector3(q * 8.0, 1.7, -o * 5.5), st + Vector3(0, 1.4, 0), 60.0)
		await _shoot(s, "steps", p + Vector3(q * 0.8, 1.7, 0), st + Vector3(-q * 5.0, -1.6, 0), 70.0)
		m.squares.under = not s.open
		sky.under = 0.0 if s.open else 1.0
	var c := _train(s)
	if c:
		var l := s.to_local(c.cars[2].global_position)
		await _shoot(s, "train", Vector3(-20, 2.7, (2.2 if i else 6.1) * signf(l.z)), Vector3(12, 2.2, l.z * 0.95), 70.0)
		c.free()


## The signals and lamps in the tunnel past a station, from the cab and close by: --studio=... --tunnel=1
func _tunnel(s: MetroNet.Station) -> void:
	var t: MetroNet.Track = m.net.tracks[s.line + "0"]
	var best := {}
	for q: Dictionary in m.net.signals:
		if q.t == t.id and q.way > 0 and q.s > s.at[0][1] - 1.0 and (best.is_empty() or q.s < best.s):
			best = q
	if best.is_empty():
		return
	var at := MetroSignal.place(m.net, best)
	sky.under = 1.0 if t.roofed(best.s) else 0.0
	m.squares.under = t.roofed(best.s)
	m.sim.populate(12.0 * 3600.0)
	m._show_signals(at.origin)
	m._dress(at.origin)
	m.bed.update(at.origin, true, true)
	for a in 3:
		for q: Array in m._lamps:
			if q[2]:
				q[2].show_(a, false)
		await get_tree().create_timer(0.7).timeout
		if a == 0:
			await _view("signal_80m", at * Vector3(-1.5, 0.0, 80.0), at.origin, 40.0)
			await _view("signal_side", at * Vector3(-1.3, -0.5, 1.6), at * Vector3(0.1, -0.2, -0.2), 60.0)
			await _view("signal_stop", at * Vector3(-1.6, -1.7, 1.5), at * Vector3(-1.4, -2.55, -0.2), 60.0)
			await _view("signal_back", at * Vector3(-1.7, -0.3, -2.0), at * Vector3(0.1, -0.5, -0.2), 65.0)
		await _view("signal_cab_%d" % a, at * Vector3(-2.4, 0.0, 9.0), at * Vector3(-0.9, -0.6, 0.0), 60.0)
	# And a lamp.
	for c: String in m.bed._on:
		if not c.begins_with(t.id):
			continue
		for mi: Node in m.bed._on[c].get_children():
			var mm := (mi as MultiMeshInstance3D).multimesh
			if mm.mesh == MetroBed._shape("tunnel_lamp"):
				var l := mm.get_instance_transform(0)
				await _view("lamp", l * Vector3(0.7, -0.5, -1.3), l.origin, 60.0)
				await _view("lamp_cab", l * Vector3(9.0, -0.5, -2.7), l * Vector3(0, -0.4, -1.0), 65.0)
				return


func _view(name_: String, from: Vector3, to: Vector3, fov: float) -> void:
	var s := MetroNet.Station.new()      # a place of the map as it is
	s.id = "tunnel"
	s.d = Vector3.RIGHT
	s.r = Vector3.BACK
	await _shoot(s, name_, from, to, fov)


func _shoot(s: MetroNet.Station, name_: String, from: Vector3, to: Vector3, fov: float) -> void:
	if GameState.args.has("only") and not name_ in str(GameState.args.only).split(","):
		return
	cam.fov = fov
	cam.look_at_from_position(s.place(from.x, from.y, from.z), s.place(to.x, to.y, to.z))
	m.squares.focus = cam.global_position
	var ms := 0.0
	for i in 40:
		await get_tree().process_frame
		if i >= 30:
			ms += RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid()) / 10.0
	print("%-10s %-9s %6d triangles %4d draws %5.0f MB %5.2f ms" % [s.id, name_, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576.0, ms])
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var pic := get_viewport().get_texture().get_image()
	pic.convert(Image.FORMAT_RGB8)
	if GameState.args.has("big"):
		pic.save_jpg("res://../.tmp/a/station_%s_%s.jpg" % [s.id, name_], 0.92)
	pic.resize(TILE.x, TILE.y, Image.INTERPOLATE_LANCZOS)
	_pics.append(pic)


func _save(id: String) -> void:
	if _pics.is_empty():
		return
	var big := Image.create(TILE.x * 3, TILE.y * ceili(_pics.size() / 3.0), false, Image.FORMAT_RGB8)
	for i in _pics.size():
		big.blit_rect(_pics[i], Rect2i(Vector2i.ZERO, TILE), Vector2i(i % 3, i / 3) * TILE)
	big.save_jpg("res://../.tmp/a/%s_%s.jpg" % ["tunnel" if GameState.args.has("tunnel") else "station", id], 0.9)
