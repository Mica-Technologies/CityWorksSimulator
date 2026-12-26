extends Node
## Takes pictures for checking the look of things: --shot=<file.json>, a list of
## {name, at: [x, up, z] (up above the ground), look: [x, up, z], hour, weather, fov}.

var main: Node3D


func _ready() -> void:
	main = get_parent()
	var list: Array = JSON.parse_string(FileAccess.get_file_as_string(GameState.args.shot))
	var folk := []
	var cam := Camera3D.new()
	cam.far = 6000.0
	cam.near = 0.05
	add_child(cam)
	cam.current = true
	cam.attributes = main.sky.lens
	get_window().size = Vector2i(1600, 900)
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	for s: Dictionary in list.duplicate():
		# "site": a signal by number, seen from an approach: `back` metres before the stop line.
		if s.has("cabinet"):
			# A cabinet by signal number, its door open: from and to are millimetres in its front view.
			var g: SignalSite = main.signals.sites[int(s.cabinet)]
			s.at = [g.d.cabinet.p[0], 1.5, g.d.cabinet.p[2]]
			s.look = s.at
			print(s.name, "  ", g.d.name, "  ", g.d.cabinet.kind)
		if s.has("site"):
			var g: SignalSite = main.signals.sites[int(s.site)]
			var ap: Dictionary = g.approaches[int(s.get("approach", 0))]
			var h := Vector2(ap.heading[0], ap.heading[1])
			var r := Vector2(-h.y, h.x)
			var q := Vector2(ap.stop[0], ap.stop[2]) - h * float(s.get("back", 25.0)) + r * float(s.get("side", 2.0))
			s.at = [q.x, s.get("up", 1.5), q.y]
			var t := q + h * 60.0
			s.look = [t.x, s.get("aim", 5.0), t.y]
			print(s.name, "  ", g.d.name, "  ", g.d.style, "  ", ap.left, "  ", ap.lanes.size(), " lanes")
	for s: Dictionary in list:
		main.sky.hour = s.get("hour", 14.0)
		main.sky.weather = int(s.get("weather", 0))
		main.sky.settle()
		cam.fov = s.get("fov", 65.0)
		var at := Vector3(s.at[0], 0, s.at[2])
		if s.has("place"):
			at = main.premises.find(s.place).at(s.at[0], 0, s.at[2])
		main.focus_on(at)
		main.world.refresh()
		var t := Time.get_ticks_msec()
		while not main.world.settled(GameState.view_chunks - 2) or not main.world.idle():
			await get_tree().process_frame
			if Time.get_ticks_msec() - t > 30000:
				print("slow to load: ", s.name)
				break
		while not main.premises.settled() and Time.get_ticks_msec() - t < 30000:
			await get_tree().process_frame
		if s.has("place"):
			# Heights and places are the building plan's own.
			var pl: Premises.Place = main.premises.find(s.place)
			for i in 30:
				await get_tree().process_frame
			at = pl.at(s.at[0], s.at[1], s.at[2])
		await get_tree().physics_frame
		await get_tree().physics_frame
		for i in 40:
			main.signals.refresh()
		main.signals.clock = main.sky.hour * 3600.0
		main.traffic.hour = main.sky.hour
		main.signals.finish()
		main.traffic.populate()
		for i in int(float(s.get("run", 20.0)) * 15.0):
			main.traffic._step()
			if i % 3 < 2:
				main.signals.step()
		var to := Vector3(s.look[0], 0, s.look[2])
		if s.has("place"):
			to = main.premises.find(s.place).at(s.look[0], s.look[1], s.look[2])
		else:
			at.y = main.world.ground(at, 60.0) + s.at[1]
			to.y = main.world.ground(to, at.y) + s.look[1]
		if s.has("cabinet"):
			var c: Cabinet3D = main.signals.cabs[main.signals.sites[int(s.cabinet)].id]
			if s.get("open", true):
				c.set_open(true, true)
			for k: String in str(s.get("keys", "")).split(" ", false):
				c.panel.key(k)
			at = c.to_global(c._p(s.from[0], s.from[1], c._l.d + s.from[2]))
			to = c.to_global(c._p(s.to[0], s.to[1], s.to[2]))
		if at.distance_to(to) > 0.01:
			cam.look_at_from_position(at, to)
		if int(s.get("at_phase", 0)) > 0:
			var g: SignalSite = main.signals.sites[int(s.site)]
			for i in 3000:
				if g.ctl.out[int(s.at_phase)] == 4:
					break
				main.traffic._step()
				if i % 3 < 2:
					main.signals.step()
		for h: Node in folk:
			h.queue_free()
		folk.clear()
		for i in int(s.get("people", 0)):
			var h := Human.make(i + int(s.get("seed", 0)), str(s.get("role", "")))
			add_child(h)
			var way := (to - at).normalized()
			var p := at + way * (3.0 + (i % 5) * 1.9) + way.cross(Vector3.UP) * (((i * 7) % 11) / 10.0 - 0.5) * (2.5 + (i % 5) * 1.6)
			h.position = Vector3(p.x, main.world.ground(p, at.y), p.z)
			h.rotation.y = i * 2.4 if i % 3 else atan2(at.x - p.x, at.z - p.z) + PI
			h.umbrella = s.get("umbrella", false) and i % 3 > 0
			h.phone = not h.umbrella and i % 5 == 0
			for n in 30:
				if i % 2:
					h.walk(1.4, 0.05)
				else:
					h.stand(0.05)
			folk.append(h)
		if s.has("walkers"):
			var pd := Pedestrians.new()
			pd.signals = main.signals
			pd.world = main.world
			pd.traffic = main.traffic
			pd.hour = main.sky.hour
			pd.raining = main.sky.weather >= SkyDome.RAIN
			add_child(pd)
			for i in int(float(s.walkers) * 10.0):
				pd._process(0.1)
				if i % 3 < 2:
					main.signals.step()
			print("walkers ", pd.list.size())
			folk.append(pd)
		var gpu := 0.0
		for i in 60:
			await get_tree().process_frame
			if i > 40 and main.world.grass.settled():
				gpu = maxf(gpu, 0.0) + RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid()) / 19.0
		await RenderingServer.frame_post_draw
		var im := get_viewport().get_texture().get_image()
		im.save_jpg("res://../.tmp/a/%s.jpg" % s.name, 0.9)
		print("shot ", s.name, "  load ", Time.get_ticks_msec() - t, " ms  draws ", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), "  tris ", int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000.0), "k  gpu ", snappedf(gpu, 0.1), " ms  video ", int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0), " MB")
	get_tree().quit()
