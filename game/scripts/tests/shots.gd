extends Node
## Takes pictures for checking the look of things: --shot=<file.json>, a list of
## {name, at: [x, up, z] (up above the ground), look: [x, up, z], hour, weather, fov}.
## "through": "car" or "bike" has one on its way through the junction it looks at.
## "beam": "low" or "high", the two headlights of a truck in whose seat the camera is, for what sends light back.
## "level": both heights are above the ground under the camera, for what stands where it looks.
## "flasher": a flasher over STOP signs by its number, from the seat of a driver "back" meters before the stop line of an "approach",
## and "beat": where in its flash it stands still. With "hanger": close to one of its hangers.
## "strip": so many pictures of that flasher in a row while it flashes, in one: see _strip.
## "lamps": which lamps of the signal "of" (its number or the name of its corner) are lit in the picture, whatever its
## controller says: "R", "Y", "G" or several of them, "none", or "hand", "walk" and "count" on its pedestrian heads.
## "as": what all of them are for the picture, a name of LampKind.NAMES, "gone": how their LEDs have failed, [pattern, how much,
## dice], as LampKind.gone has it, and "warm": how far on a bulb is, 0 to 1.
## "fault": the lamp of the signal "of" whose LEDs go first is failing, 1 to 5 for one nobody has been called about yet, and
## "part" for a call; "head" -1 is the head it is in.
## "swap": a head of the signal "of" by its number in HeadSwap, and how it is: "tilt" and the like, "gone", "new", "crossed", or
## what a new one is instead of the right thing, as {"body": "gray"}.
## "strips": how far the reflective border of each plate of the signal "of" is, {"0": 2}, as in Strips.
## "set": new heads for the signal "of", {"0": 1}, as far as Renewal has them, and 4 for one that has taken over. "body": their paint.
## "film": this many frames in a row, as they come, from the moment a bulb of that head comes on or goes out.
## "head" or "ped": one of the heads of the signal "of", seen from "off" metres before it and "turn" degrees round it.
## "sensor": what sees the cars of the signal "of", by its number there, from "off" metres before it, "turn" degrees round and "up" metres higher.
## "button": with "of", the push button of a pedestrian head by its number, "off" meters away.
## "board": a road sign next to that head, by its number in the manual, to compare the two.
## "beams": true has the headlights of a car on, whose driver the camera is.
## "flash": 1 or 2, the beacons of the school zones at work whatever the light, with their first or second lamp lit, and children among
## the "walkers".
## "crossing": a crossing in the middle of a block by its number, from the seat of a driver "back" meters before it, "dir" 0 or 1, or with
## "post" from "off" meters before one of its posts, "turn" degrees round it. "press": its button has just been pressed. With "walkers"
## the people come to this one. "state": what is wrong with the post, and "ladder". "film" is then so many frames of its lamps as they come, "crop" pixels wide.
## "round": how far a hybrid beacon there is, a number of Hybrid's and the seconds since that began; it stands still then.
## "stoplight": the STOP sign with lights of that number, from "back" meters before it, or from "eye" to "see" in its post's own space. With "strip" too, as it flashes.
## "officer": a police officer directs traffic in the middle of the signal "of".
## "strollers": people out along the river, after so many seconds of it.
## "wind": the second, within the ten minutes in which it repeats, at which the wind stands still for the picture. With
## --still=1 nothing is made to swing, for comparing what that costs.
## With --tally=1 it takes none, needs no screen, and says what the triangles of each view belong to. A view with more
## than --most=<thousands> of them fails.

var main: Node3D


var _shown: Array[Node] = []       # the vehicles that were asked for


func _ready() -> void:
	main = get_parent()
	var list: Array = JSON.parse_string(FileAccess.get_file_as_string(GameState.args.shot))
	var folk := []
	var cast := []                      # the lamps of the view before
	var over := 0
	# A count of a city that is half there would pass whatever it holds.
	var wait := 180000 if GameState.args.has("tally") else 30000
	var cam := Camera3D.new()
	cam.far = 6000.0
	cam.near = 0.05
	add_child(cam)
	cam.current = true
	cam.attributes = main.sky.lens
	get_window().size = Vector2i(1600, 900)
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	for s: Dictionary in list.duplicate():
		# "site": a signal by number or by the name of its corner, which a rebuilt map keeps, seen from an approach:
		# `back` metres before the stop line.
		var gone: Variant = s.get("cabinet", s.get("site"))
		if gone != null and _signal(gone) == null:
			print("FAIL %s: no signal %s" % [s.name, gone])
			list.erase(s)
			over += 1
			continue
		if s.has("cabinet"):
			# A cabinet by signal number, its door open: from and to are millimetres in its front view.
			var g: SignalSite = _signal(s.cabinet)
			s.at = [g.d.cabinet.p[0], 1.5, g.d.cabinet.p[2]]
			s.look = s.at
			print(s.name, "  ", g.d.name, "  ", g.d.cabinet.kind)
		if s.has("site"):
			var g: SignalSite = _signal(s.site)
			var ap: Dictionary = g.approaches[int(s.get("approach", 0))]
			var h := Vector2(ap.heading[0], ap.heading[1])
			var r := Vector2(-h.y, h.x)
			var q := Vector2(ap.stop[0], ap.stop[2]) - h * float(s.get("back", 25.0)) + r * float(s.get("side", 2.0))
			s.at = [q.x, s.get("up", 1.5), q.y]
			var t := q + h * 60.0
			s.look = [t.x, s.get("aim", 5.0), t.y]
			print(s.name, "  ", g.d.name, "  ", g.d.style, "  ", ap.left, "  ", ap.lanes.size(), " lanes")
		if s.has("stoplight"):
			# Before the STOP sign with lights of that number, "back" meters from it and "side" to the left of who looks at it.
			var l: StopLights.Light = main.stop_lights.list[int(s.stoplight)]
			var f := Vector3(l.d.f[0], 0, l.d.f[1])
			var from := l.at + f * float(s.get("back", 12.0)) + f.cross(Vector3.UP) * float(s.get("side", 2.4))
			s.at = [from.x, s.get("up", 1.4), from.z]
			s.look = [l.at.x, s.get("aim", 3.0), l.at.z]
			print(s.name, "  ", l.d.name, "  ", l.d.kind, "  ", l.d.why)
			if s.has("state"):
				# As SolarPost.state has it. With "ladder" there is one against the post.
				var st: Dictionary = s.state.duplicate(true)
				if st.has("lamps"):
					st.lamps = {0: st.lamps["0"]}
				main.stop_lights.put(l, st)
				var box: SolarBox = main.stop_lights.at_hand(l)
				if s.get("ladder", false):
					box.lean(box._side(), box._in * SolarKit.MIDDLE + Vector3(0, 0.35, 0))
				if s.has("eye"):
					var o: Transform3D = l.post.global_transform
					var a: Vector3 = o * Vector3(s.eye[0], s.eye[1], s.eye[2])
					var b: Vector3 = o * Vector3(s.see[0], s.see[1], s.see[2])
					s.at = [a.x, a.y - l.at.y, a.z]
					s.look = [b.x, b.y - l.at.y, b.z]
		if s.has("mast"):
			# The corner of a mast arm: "eye" is meters along the arm, to its right and up from the new foundation, "aim" the same.
			var g: SignalSite = _signal(s.of)
			var p: Dictionary = g.d.poles[int(s.mast)]
			var o := MastWork.place(p)
			var b := Basis(MastWork.dir(p), Vector3.UP, MastWork.dir(p).cross(Vector3.UP))
			for q: Array in [["at", s.eye], ["look", s.aim]]:
				var v := o + b * Vector3(q[1][0], q[1][2], q[1][1])
				s[q[0]] = [v.x, v.y - o.y, v.z]
		if s.has("flasher"):
			var g: Beacon = main.beacons.list[int(s.flasher)]
			var ap: Dictionary = g.d.approaches[int(s.get("approach", 0))]
			var h := Vector2(ap.heading[0], ap.heading[1])
			var r := Vector2(-h.y, h.x)
			var q := Vector2(ap.stop[0], ap.stop[2]) - h * float(s.get("back", 25.0)) + r * float(s.get("side", 1.4))
			s.at = [q.x, s.get("up", 1.25), q.y]
			var t := q + h * (float(s.get("back", 25.0)) + 30.0)
			s.look = [t.x, s.get("aim", 3.0), t.y]
			print(s.name, "  ", g.d.name, "  ", ap.bound, "  ", g.d.style)
		if s.has("crossing"):
			var w: Crossings.Walk = main.crossings.list[int(s.crossing)]
			var h := w.right.cross(Vector3.UP) * (-1.0 if int(s.get("dir", 0)) == 0 else 1.0)
			var r := h.cross(Vector3.UP)
			var q := w.at - h * float(s.get("back", 25.0)) + r * float(s.get("side", 1.4))
			s.at = [q.x, s.get("up", 1.25), q.z]
			var t := w.at + h * 10.0 + r * float(s.get("to", 0.0))
			s.look = [t.x, s.get("aim", 1.6), t.z]
			print(s.name, "  ", w.d.street, "  ", w.d.level, "  ", "trail" if w.d.has("trail") else "")
	var beams := _beams()
	cam.add_child(beams)
	for s: Dictionary in list:
		beams.visible = s.get("beams", false)
		main.sky.hour = s.get("hour", 14.0)
		main.sky.weather = int(s.get("weather", 0))
		# A quarter to eight: every school has its children on the way.
		if s.has("flash"):
			main.signals.set_clock(475.0 * 60.0)
			main.school_zones.refresh()
		main.sky.fog = float(s.get("fog", 0.0))
		main.sky.settle()
		cam.fov = s.get("fov", 65.0)
		var at := Vector3(s.at[0], 0, s.at[2])
		if s.has("place"):
			at = main.premises.find(s.place).at(s.at[0], 0, s.at[2])
		# "out": how far around the power is off, in metres.
		if main.world.grid:
			var g: PowerGrid = main.world.grid
			g.set_out("shot", [], g.within([Vector4(at.x, at.z, s.out, 1.0)]) if s.has("out") else [])
			for q in main.signals.sites:
				q.cab.utility = not g.cut_off(q.at)
				if not q.cab.battery.is_empty():
					q.cab.battery.left = q.cab.battery.cap if q.cab.utility else 0.0
		main.focus_on(at)
		main.world.refresh()
		var t := Time.get_ticks_msec()
		while not main.world.settled(GameState.view_chunks - 2) or not main.world.idle():
			await get_tree().process_frame
			if Time.get_ticks_msec() - t > wait:
				print("slow to load: ", s.name)
				break
		while not main.premises.settled() and Time.get_ticks_msec() - t < wait:
			await get_tree().process_frame
		while GameState.args.has("tally") and Plain.busy() and Time.get_ticks_msec() - t < wait:
			await get_tree().process_frame
		if GameState.args.has("most") and Time.get_ticks_msec() - t > wait:
			print("FAIL %s: not all of it was there" % s.name)
			over += 1
		if s.has("place"):
			# Heights and places are the building plan's own.
			var pl: Premises.Place = main.premises.find(s.place)
			# A room takes its light from a probe of its own, and until that has looked round it is lit by the sky.
			for i in 30 if GameState.args.has("tally") else 400:
				await get_tree().process_frame
			at = pl.at(s.at[0], s.at[1], s.at[2])
			if GameState.args.has("tally"):
				await _all_in(pl, t + wait)
				if not pl.fire.peopled():
					print("FAIL %s: not everybody was there" % s.name)
					over += 1
		await get_tree().physics_frame
		await get_tree().physics_frame
		for i in 40:
			main.signals.refresh()
		main.beacons.refresh()
		for i in main.stop_lights.list.size():
			main.stop_lights.refresh()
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
			to.y = (at.y - s.at[1] if s.get("level", false) else main.world.ground(to, at.y)) + s.look[1]
		if s.has("cabinet"):
			var c: Cabinet3D = main.signals.cabs[_signal(s.cabinet).id]
			if s.get("open", true):
				c.set_open(true, true)
			for k: String in str(s.get("keys", "")).split(" ", false):
				c.panel.key(k)
			at = c.to_global(c._p(s.from[0], s.from[1], c._l.d + s.from[2]))
			to = c.to_global(c._p(s.to[0], s.to[1], s.to[2]))
		if s.has("fault"):
			var g: SignalSite = _signal(s.of)
			var i := LampKind.first_to_go(g)
			if s.fault is String:
				g.lamps[i].bad = s.fault
			else:
				g.lamps[i].bad = ""
				g.losing = {i: int(s.fault)}
			if int(s.get("head", 0)) < 0:
				s.head = g.lamps[i].head
		if s.has("set"):
			var g: SignalSite = _signal(s.of)
			g.beside.clear()
			g.fresh.clear()
			g.renew = {"body": s.get("body", "black"), "plate": "border", "wait": false}
			for h: String in s.set:
				Renewal.hang(g, int(h), HeadSwap.right(g, int(h)))
				g.beside[int(h)].stage = mini(int(s.set[h]), Renewal.OPEN)
				if int(s.set[h]) > Renewal.OPEN:
					Renewal.swap(g, int(h))
					HeadSwap.aim(g, int(h))
			main.signals.rebuild(g)
			await get_tree().process_frame
			await get_tree().process_frame
			main.signals.finish()
		if s.has("mast"):
			# "stage" and "step" as in MastWork. With "lift" the crane has something in the air for so many seconds.
			var g: SignalSite = _signal(s.of)
			var pi := int(s.mast)
			if GameState.truck == null:
				# What lies on the ground asks it where that is.
				GameState.truck = Truck.new()
				GameState.truck.world = main.world
			g.raising.clear()
			g.crane = []
			MastWork.apply(g)
			g.masts = MastWork.blank(s.get("finish", "galv")) if s.has("stage") else {}
			if s.has("stage"):
				g.masts.stage = int(s.stage)
			MastWork.surveying = -1 if s.has("stage") else g.id
			if s.has("step"):
				g.raising[pi] = MastWork.OLD if int(s.step) >= MastWork.OLD else int(s.step)
				while MastWork.at(g, pi) < int(s.step) and int(s.step) >= MastWork.OLD:
					MastWork.step(g, pi)
			if s.has("crane"):
				var o := MastWork.place(g.d.poles[pi])
				var d := MastWork.dir(g.d.poles[pi])
				var h := d.cross(Vector3.UP)
				var c := o + d * float(s.crane[0]) + h * float(s.crane[1])
				g.crane = [c.x, main.world.ground(c, o.y, o.y + 2.0), c.z, atan2(-h.x, -h.z)]
			main.signals.rebuild(g)
			await get_tree().process_frame
			await get_tree().process_frame
			main.signals.finish()
			if s.has("lift"):
				MastView._lift(main.signals.views[g.id], pi, int(s.step), func() -> void: pass)
				await get_tree().create_timer(float(s.lift)).timeout
		if s.has("strips"):
			var g: SignalSite = _signal(s.of)
			g.strips.clear()
			for h: String in s.strips:
				g.strips[int(h)] = int(s.strips[h])
			main.signals.rebuild(g)
			await get_tree().process_frame
			await get_tree().process_frame
			main.signals.finish()
		if s.has("swap"):
			var g: SignalSite = _signal(s.of)
			var h := int(s.swap[0])
			HeadSwap.settle(g)
			g.fresh.clear()
			for l: Dictionary in g.lamps:
				l.bad = ""
			if s.swap[1] is String and s.swap[1] in Housings.DAMAGE:
				HeadSwap.damage(g, h, s.swap[1], int(s.swap[2]) if s.swap.size() > 2 else 0)
			else:
				HeadSwap.unwire(g, h)
				HeadSwap.lower(g, h)
				if str(s.swap[1]) != "gone":
					HeadSwap.hang(g, h, HeadSwap.right(g, h).merged(s.swap[1] if s.swap[1] is Dictionary else {}, true))
					if str(s.swap[1]) == "crossed":
						HeadSwap.next_wire(g, h)
					for k in HeadSwap.lamps(g, h).size():
						HeadSwap.join(g, h, k)
					HeadSwap.aim(g, h)
			main.signals.rebuild(g)
			await get_tree().process_frame
			await get_tree().process_frame
			main.signals.finish()
		if s.has("sensor"):
			# What sees the cars, "off" metres before it.
			var q: Dictionary = _signal(s.of).sensors[int(s.sensor)]
			to = q.at
			at = to + (q.out as Vector3).rotated(Vector3.UP, deg_to_rad(float(s.get("turn", 20.0)))) * float(s.get("off", 3.0)) + Vector3(0, float(s.get("up", 0.0)), 0)
		if s.has("head"):
			# Face to face with one head of the signal in "of", "off" metres before it.
			var g: SignalSite = _signal(s.of)
			var q: Dictionary = g.d.heads[int(s.head)]
			to = main.signals.views[g.id].head_at[int(s.head)]
			to = (main.signals.views[g.id] as Node3D).to_global(to) + Vector3(0, float(s.get("up", 0.0)), 0)
			var way := Vector3(q.h[0], 0, q.h[1]).rotated(Vector3.UP, deg_to_rad(float(s.get("turn", 0.0))))
			at = to - way * float(s.get("off", 4.0)) + Vector3(0, float(s.get("over", -0.12 * float(s.get("off", 4.0)))), 0)
			if s.has("board"):
				var b := SignBoard.sign_(s.board)
				main.add_child(b)
				b.look_at_from_position(to + way.cross(Vector3.UP).normalized() * 0.95, at, Vector3.UP, true)
		if s.has("button"):
			# Before the push button of a pedestrian head, by its number.
			var g: SignalSite = _signal(s.of)
			var out := PushButtons.looks(g.d, int(s.button))
			to = (main.signals.views[g.id] as SiteView).button_at[int(s.button)] + Vector3(0, float(s.get("up", 0.12)), 0)
			at = to + (out + out.cross(Vector3.UP) * float(s.get("side", 0.15))).normalized() * float(s.get("off", 2.0)) + Vector3(0, float(s.get("over", 0.1)), 0)
		if s.has("ped"):
			# The same before a pedestrian head, "turn" degrees round it from its face.
			var g: SignalSite = _signal(s.of)
			var q: Dictionary = g.d.peds[int(s.ped)]
			to = (main.signals.views[g.id] as SiteView).ped_at[int(s.ped)]
			var way := Vector3(q.face[0], 0, q.face[1]).rotated(Vector3.UP, deg_to_rad(float(s.get("turn", 0.0))))
			at = to + way * float(s.get("off", 2.0)) + Vector3(0, float(s.get("over", -0.3)), 0)
		if at.distance_to(to) > 0.01:
			cam.look_at_from_position(at, to)
		for l: Node in cast:
			l.queue_free()
		cast.clear()
		for x: float in ([-0.75, 0.75] if s.has("beam") else []):
			var l := SpotLight3D.new()
			l.spot_range = 60.0
			l.spot_angle = 32.0
			l.light_color = Color(1.0, 0.95, 0.87)
			Headlamps.lit(l)
			if s.beam == "high":
				l.light_energy *= 1.6
			cam.add_child(l)
			cast.append(l)
			l.position = Vector3(x, -0.95, -1.6)
			l.global_rotation.x = deg_to_rad(-4.0 if s.beam == "low" else 0.0)
		if int(s.get("at_phase", 0)) > 0:
			var g: SignalSite = _signal(s.site)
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
		if s.has("officer"):
			var g := _signal(s.of)
			var f := PoliceFigure.make("traffic", g.id * 31 + 7)
			f.officer = Officer.at(main.traffic, g)
			f.officer.start()
			f.officer.wave(int(s.officer))
			add_child(f)
			f.global_position = Vector3(g.at.x, main.world.ground(g.at, g.at.y), g.at.z)
			folk.append(f)
		if s.has("walkers"):
			var pd := Pedestrians.new()
			pd.signals = main.signals
			pd.world = main.world
			pd.traffic = main.traffic
			pd.schools = main.school_zones
			main.crossings.peds = pd
			pd.hour = main.sky.hour
			pd.raining = main.sky.weather >= SkyDome.RAIN
			add_child(pd)
			if s.has("crossing"):
				for i in 4:
					pd.crossings = main.crossings
					pd._between(main.crossings.list[int(s.crossing)].at)
			for i in int(float(s.walkers) * 10.0):
				if s.has("crossing"):
					# Until somebody is in the road: with the cars, who have to stop for them.
					var w: Crossings.Walk = main.crossings.list[int(s.crossing)]
					main.traffic.obstacles = pd.in_road()
					main.traffic._step()
					main.crossings._process(1.0 / 15.0)
					pd._process(1.0 / 15.0)
					if w.over.any(func(q: Vector2) -> bool: return absf(q.x) < 4.0):
						break
				else:
					pd._process(0.1)
				if i % 3 < 2:
					main.signals.step()
			print("walkers ", pd.list.size())
			folk.append(pd)
		if s.has("strollers"):
			var some := Strollers.new()
			some.setup(main.world)
			some.hour = main.sky.hour
			add_child(some)
			for i in int(float(s.strollers) * 10.0):
				some.near(at, 0.1)
			print("strollers ", some.list.size())
			folk.append(some)
		_line_up(s.get("cars", []), at, to, float(s.get("lit", 0.0)))
		if s.has("through"):
			_through(to, s.through == "bike", int(s.get("way", 0)))
		if s.has("lamps"):
			_lamps(_signal(s.of), str(s.lamps), s)
		if s.has("crossing"):
			var w: Crossings.Walk = main.crossings.list[int(s.crossing)]
			main.crossings.refresh()
			main.signals.set_process(not s.has("round"))
			if s.has("round"):
				w.site.catch_up = 0
				Hybrid.rest(w.site.ctl)
				w.site.ctl.hy_t = 99.0
				w.site.press_button(0)
				for i in 3000:
					if w.site.ctl.hy == int(s.round[0]) and w.site.ctl.hy_t >= float(s.round[1]) - 0.05:
						break
					main.signals._run(w.site)
					# The one next door, whose cars it lets by first, has to go on as well.
					for q: SignalSite in main.signals.sites:
						if q.ctl == w.site.ctl.mate:
							main.signals._run(q)
				print("  %s: %s, %.1f s in" % [s.name, Hybrid.NAMES[w.site.ctl.hy], w.site.ctl.hy_t])
			if s.has("state"):
				# As SolarPost.state has it, for the post in "post". With "ladder" there is one against it.
				var e: CrossingEnds.End = w.ends[int(s.get("post", 0))]
				main.crossings.ends.put(e, s.state)
				var box: SolarBox = main.crossings.ends.at_hand(e)
				if s.get("ladder", false):
					box.lean(box._side(), SolarKit.panel_at(e.post.spec, 0.0).origin)
			if s.get("press", false):
				main.crossings.press(w)
			if s.has("post"):
				var p := w.posts[int(s.post)]
				to = p.position + Vector3(0, float(s.get("up", 2.3)), 0)
				var way := (-p.basis.z).rotated(Vector3.UP, deg_to_rad(float(s.get("turn", 0.0))))
				cam.look_at_from_position(to + way * float(s.get("off", 4.0)) + Vector3(0, float(s.get("over", -0.7)), 0), to)
		main.school_zones.set_process(not s.has("flash"))
		for w: SchoolZones.Way in main.school_zones.ways if s.has("flash") else []:
			w.post.show_(0.2 if int(s.flash) == 1 else 0.2 + 0.5 / SolarPost.RATE)
		if s.has("state") and s.has("flasher"):
			# What is wrong with the flasher in "flasher", as Beacon.state has it, with whole numbers for the hangers.
			var b: Beacon = main.beacons.list[int(s.flasher)]
			var st: Dictionary = s.state.duplicate(true)
			if st.has("turned"):
				st.turned = {0: float(st.turned)}
			for k: String in ["lamps", "leds"]:
				if st.has(k):
					var by := {}
					for n: String in st[k]:
						by[int(n)] = st[k][n]
					st[k] = by
			main.beacons.views[b.id].complete()
			main.beacons.put(b, st)
			print("flasher ", b.d.name, ": ", range(b.lamps.size()).map(func(q: int) -> String: return LampKind.NAMES[b.kind(q)]))
			await get_tree().create_timer(1.0).timeout
			if s.has("inside"):
				# Before its box, so many metres off, and to the side.
				var box: Transform3D = main.beacons.views[b.id]._box_at()
				to = box * Vector3(0, 1.55, -0.2)
				cam.look_at_from_position(box * Vector3(float(s.get("beside", 0.1)), 1.62, -float(s.inside) - 0.2), to)
		if s.has("solar"):
			_solar(s.solar, cam)
		if s.has("hanger"):
			# Before one hanger of the flasher in "flasher", "off" metres from it and "turn" degrees round it from the approach.
			var v: BeaconView = main.beacons.views[Beacon.FIRST + int(s.flasher)]
			var h: Array = v.b.d.approaches[int(s.get("approach", 0))].heading
			var way := Vector3(h[0], 0, h[1]).rotated(Vector3.UP, deg_to_rad(float(s.get("turn", 0.0))))
			to = v.hangers[int(s.hanger)].position - Vector3(0, v.drop[int(s.hanger)] * 0.75, 0)
			cam.look_at_from_position(to - way * float(s.get("off", 4.0)) + Vector3(0, float(s.get("over", -1.0)), 0), to)
		# "beat": how far through a flash all flashers over STOP signs stand still.
		main.beacons.held = float(s.get("beat", -1.0))
		main.sky.wind.set_process(not s.has("wind"))
		if s.has("wind"):
			main.sky.wind.settle(float(s.wind))
		var gpu := 0.0
		for i in 60:
			await get_tree().process_frame
			if i > 40 and main.world.grass.settled():
				gpu = maxf(gpu, 0.0) + RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid()) / 19.0
		if GameState.args.has("tally"):
			# What has come since the city was there gets its simpler versions too, or it would count in full.
			while Plain.busy() and Time.get_ticks_msec() - t < wait:
				await get_tree().process_frame
			for i in 3:
				await get_tree().process_frame
			var n := _tally(s.name, cam)
			main.signals.process_mode = PROCESS_MODE_INHERIT
			if n > int(GameState.args.get("most", 1000000000)):
				print("FAIL %s: %d thousand triangles, and %s are the most there may be" % [s.name, n, GameState.args.most])
				over += 1
			continue
		if s.has("strip"):
			await _strip(s, cam)
			continue
		if s.has("film") and s.has("crossing"):
			await _rapid(s, cam)
			continue
		if s.has("film"):
			await _film(s, cam)
			continue
		await RenderingServer.frame_post_draw
		main.signals.process_mode = PROCESS_MODE_INHERIT
		var im := get_viewport().get_texture().get_image()
		im.save_jpg("res://../.tmp/a/%s.jpg" % s.name, 0.9)
		print("shot ", s.name, "  load ", Time.get_ticks_msec() - t, " ms  draws ", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), "  tris ", int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000.0), "k  gpu ", snappedf(gpu, 0.1), " ms  video ", int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0), " MB")
	get_tree().quit(1 if over else 0)


## The same of a STOP sign with lights of its own.
func _strip_stop(s: Dictionary, cam: Camera3D) -> void:
	var l: StopLights.Light = main.stop_lights.list[int(s.stoplight)]
	var n := int(s.strip)
	var c := int(s.get("crop", 200))
	var out: Image
	var says := []
	var from: float = main.signals.clock + main.signals.since()
	for i in n:
		while main.signals.clock + main.signals.since() < from + i * 0.1:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var im := get_viewport().get_texture().get_image()
		var p := cam.unproject_position(l.at + Vector3(0, float(l.d.heads[0][1]) - 0.4 if l.d.has("heads") else float(l.d.up), 0))
		var piece := im.get_region(Rect2i(clampi(int(p.x) - c / 2, 0, im.get_width() - c), clampi(int(p.y) - c / 2, 0, im.get_height() - c), c, c))
		piece.resize(200, 200, Image.INTERPOLATE_NEAREST)
		if out == null:
			out = Image.create(200 * mini(n, 8), 200 * ceili(n / 8.0), false, piece.get_format())
		out.blit_rect(piece, Rect2i(0, 0, 200, 200), Vector2i(i % 8 * 200, i / 8 * 200))
		says.append("%.2f %s" % [main.signals.clock + main.signals.since() - from, "lit" if l.post.lit() else "dark"])
	main.signals.process_mode = PROCESS_MODE_INHERIT
	out.save_jpg("res://../.tmp/a/%s.jpg" % s.name, 0.92)
	print("strip ", s.name, "  ", ", ".join(says))


## A flasher over STOP signs as it runs: "strip" pictures of it a tenth of a second apart, "crop" pixels of each round its heads, side
## by side, and what its first lamp of each color does in them.
func _strip(s: Dictionary, cam: Camera3D) -> void:
	if s.has("stoplight"):
		await _strip_stop(s, cam)
		return
	var v: BeaconView = main.beacons.views[Beacon.FIRST + int(s.flasher)]
	var n := int(s.strip)
	var c := int(s.get("crop", 200))
	var out: Image
	var says := []
	var from: float = main.signals.clock + main.signals.since()
	for i in n:
		while main.signals.clock + main.signals.since() < from + i * 0.1:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var im := get_viewport().get_texture().get_image()
		var p := cam.unproject_position(v.hangers[0].position - Vector3(0, v.drop[0], 0))
		var piece := im.get_region(Rect2i(clampi(int(p.x) - c / 2, 0, im.get_width() - c), clampi(int(p.y) - c / 2, 0, im.get_height() - c), c, c))
		piece.resize(200, 200, Image.INTERPOLATE_NEAREST)
		if out == null:
			out = Image.create(200 * mini(n, 8), 200 * ceili(n / 8.0), false, piece.get_format())
		out.blit_rect(piece, Rect2i(0, 0, 200, 200), Vector2i(i % 8 * 200, i / 8 * 200))
		var line := "%.2f" % (main.signals.clock + main.signals.since() - from)
		for red: bool in [true, false]:
			for k in v.b.lamps.size():
				if v.b.lamps[k].red == red:
					line += " %s%.2f" % ["R" if red else "Y", v._glow[k]]
					break
		says.append(line)
	out.save_jpg("res://../.tmp/a/%s.jpg" % s.name, 0.9)
	print("strip ", s.name, "  ", v.b.d.name, "  ", v.b.d.rate, " a minute, lamps ", LampKind.NAMES[int(v._kind[0]) % 8], ":  ", ", ".join(says))


## The lamps of a crossing while they flash: "film" frames one after another as they come, side by side, and when each came.
func _rapid(s: Dictionary, cam: Camera3D) -> void:
	var w: Crossings.Walk = main.crossings.list[int(s.crossing)]
	var p := w.posts[int(s.get("post", 0))]
	var c := int(s.get("crop", 200))
	var all: Array[Image] = []
	var says := []
	var from := Time.get_ticks_msec()
	for i in int(s.film):
		await RenderingServer.frame_post_draw
		says.append(Time.get_ticks_msec() - from)
		var im := get_viewport().get_texture().get_image()
		var m := cam.unproject_position(p.position + Vector3(0, float(w.d.posts[int(s.get("post", 0))].bar), 0))
		all.append(im.get_region(Rect2i(clampi(int(m.x) - c / 2, 0, im.get_width() - c), clampi(int(m.y) - c / 4, 0, im.get_height() - c / 2), c, c / 2)))
		await get_tree().process_frame
	var out := Image.create(200 * 8, 100 * ceili(all.size() / 8.0), false, all[0].get_format())
	for i in all.size():
		all[i].resize(200, 100, Image.INTERPOLATE_BILINEAR)
		out.blit_rect(all[i], Rect2i(0, 0, 200, 100), Vector2i(i % 8 * 200, i / 8 * 100))
	out.save_jpg("res://../.tmp/a/%s.jpg" % s.name, 0.9)
	print("film ", s.name, "  at ms ", says)


## Vehicles to look at, instead of whatever drives by: {kind, at: [to the right of what is looked at, away from the camera],
## turn: degrees from facing the camera, paint, gone: metres it has rolled, steer, fast, empty}. All of it works on
## versions whose wheels stand still, too.
func _line_up(all: Array, eye: Vector3, to: Vector3, lamps: float) -> void:
	for v: Node in _shown:
		v.queue_free()
	_shown.clear()
	if all.is_empty():
		return
	for c: Traffic.Car in main.traffic.cars.duplicate():
		if c.pos.distance_to(to) < 30.0:
			main.traffic._remove(main.traffic.cars.find(c))
	var way := Vector3(to.x - eye.x, 0, to.z - eye.z).normalized()
	for d: Dictionary in all:
		var p := to + way.cross(Vector3.UP) * float(d.at[0]) + way * float(d.at[1])
		p.y = main.world.ground(p, eye.y)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = true
		mm.mesh = Vehicles.mesh(d.kind)
		mm.instance_count = 1
		mm.set_instance_transform(0, Transform3D.IDENTITY)
		var paint := Color(str(d.get("paint", "d8d8d4"))).srgb_to_linear()
		var lit := Color(lamps, 0, 0, 0)
		if ResourceLoader.exists("res://scripts/vehicles/rolling.gd"):
			var w: RefCounted = load("res://scripts/vehicles/rolling.gd").new()
			w.roll(d.kind, float(d.get("gone", 0.0)), 0.0)
			w.steer = float(d.get("steer", 0.0))
			w.blur = float(d.get("fast", 0.0))
			paint = w.coat(paint, not d.get("empty", false))
			lit = w.lamps(lit)
		mm.set_instance_color(0, paint)
		mm.set_instance_custom_data(0, lit)
		var v := MultiMeshInstance3D.new()
		v.multimesh = mm
		add_child(v)
		v.global_transform = Transform3D(Basis.looking_at(-way.rotated(Vector3.UP, deg_to_rad(float(d.get("turn", 0.0))))), p)
		_shown.append(v)


## The signal goes on by itself, with somebody standing at the camera.
func _film(s: Dictionary, cam: Camera3D) -> void:
	var g: SignalSite = _signal(s.of)
	var v: SiteView = main.signals.views[g.id]
	var p := Player.new()
	p.process_mode = PROCESS_MODE_DISABLED
	add_child(p)
	p.global_position = cam.global_position
	GameState.player = p
	cam.make_current()
	var of_head := func(i: int) -> bool: return g.lamps[i].head == int(s.head)
	var until := Time.get_ticks_msec() + 120000
	while not v._fades.any(of_head) and Time.get_ticks_msec() < until:
		await get_tree().process_frame
	var ims: Array[Image] = []
	var from := Time.get_ticks_usec()
	for n in int(s.film):
		await RenderingServer.frame_post_draw
		var line := ""
		for i in g.lamps.size():
			if of_head.call(i):
				line += "  %s %.2f" % ["RYG"[g.lamps[i].section] if g.lamps[i].section < 3 else "?", v._glow[i]]
		print("film %s %d  %d ms%s" % [s.name, n, (Time.get_ticks_usec() - from) / 1000, line])
		ims.append(get_viewport().get_texture().get_image())
	for n in ims.size():
		ims[n].save_jpg("res://../.tmp/a/%s_%02d.jpg" % [s.name, n], 0.9)
	GameState.player = null
	p.queue_free()


## Two headlights where a driver has them, below him and ahead.
func _beams() -> Node3D:
	var out := Node3D.new()
	for x: float in [-0.4, 1.1]:
		var l := SpotLight3D.new()
		l.position = Vector3(x, -0.55, -1.9)
		l.spot_range = 60.0
		l.spot_angle = 32.0
		l.light_color = Color(1.0, 0.95, 0.87)
		Headlamps.lit(l)
		out.add_child(l)
	return out


## Holds a signal still with these lamps lit, until the picture is taken.
func _lamps(g: SignalSite, which: String, s := {}) -> void:
	main.signals.process_mode = PROCESS_MODE_DISABLED
	var v: SiteView = main.signals.views[g.id]
	v._lit.fill(0.0)
	v._digits.fill(-1.0)
	for i in mini(g.lamps.size(), SiteView.MAX):
		var l: Dictionary = g.lamps[i]
		if l.head < 0:
			v._lit[i] = 1.0 if (l.section == 0 and which in ["hand", "count"]) or (l.section == 1 and which == "walk") else 0.0
			if l.section == 0 and which == "count":
				v._digits[i] = 12.0
		else:
			v._lit[i] = 1.0 if SignalSite.sections(g.d.heads[l.head].type)[l.section][0] in which else 0.0
	if s.has("warm"):
		for i in v._lit.size():
			v._lit[i] *= float(s.warm)
	v._mat.set_shader_parameter("lit", v._lit)
	v._glow.fill(-1.0)                  # what is in the lens is not from there
	v._mat.set_shader_parameter("digits", v._digits)
	v._lamp_kinds()
	if s.has("as"):
		var gone: Array = s.get("gone", [0, 0, 0.3])
		v._kind.fill(LampKind.pack(LampKind.NAMES.find_key(s.as), int(gone[0]), int(gone[1]), float(gone[2])))
		v._mat.set_shader_parameter("kind", v._kind)


## Puts a car or a rider a little way into the junction nearest a place, on the `n`th of the ways through it.
func _through(at: Vector3, bike: bool, n: int) -> void:
	var tr: Traffic = main.traffic
	var node := 0
	for i in tr.net.nodes.size():
		var p: Array = tr.net.nodes[i].p
		var q: Array = tr.net.nodes[node].p
		if Vector2(p[0] - at.x, p[2] - at.z).length() < Vector2(q[0] - at.x, q[2] - at.z).length():
			node = i
	var ways := []
	if bike:
		for l: Dictionary in tr.net.nodes[node].legs:
			var t := tr.riders.track(int(l.e) * 2 + 1 - int(l.end))
			for w: Dictionary in (tr.riders._ways(t) if t else []):
				ways.append([t, w])
	else:
		for id: int in tr._into[node]:
			for w: Dictionary in tr.lane(id).next:
				ways.append([id, w])
	if ways.is_empty():
		print("nothing goes through there")
		return
	for c: Traffic.Car in tr.cars.duplicate():
		if c.pos.distance_to(at) < 45.0:
			tr._remove(tr.cars.find(c))
	var way: Array = ways[n % ways.size()]
	var w: Dictionary = way[1]
	if bike:
		tr.riders.list.clear()
		var r := tr.riders.add(way[0], way[0].length - 1.0)
		r.link = w
		r.s = w.length * 0.35
		r.v = 3.0
		tr.riders._place(r)
		r.old_pos = r.pos
		r.old_dir = r.dir
	else:
		var c := tr.add_car(way[0], tr.lane(way[0]).length - 1.0)
		tr.lane(way[0]).cars.erase(c)
		c.link = w
		c.s = w.length * 0.35
		c.v = 4.0
		w.cars.append(c)
		tr._on_node.get_or_add(w.node, []).append(c)
		tr._place(c)
		c.old_pos = c.pos
		c.old_dir = c.dir
	print("through: ", "bike" if bike else "car", " ", w.mv)


## The same people in a building each time, and all of them in their places before anything is counted.
func _all_in(pl: Premises.Place, until: int) -> void:
	var f := pl.fire
	if f.crowd == null or not f.crowd.has_people():
		return
	while not f.crowd.started and Time.get_ticks_msec() < until:
		await get_tree().process_frame
	f.crowd.rng.seed = 7
	f.crowd.start(f.crowd.clock)
	for i in 3:
		await get_tree().process_frame
	while not f.peopled() and Time.get_ticks_msec() < until:
		await get_tree().process_frame


## What is in front of the camera and near enough to be drawn, with its shadows, the most first. Of a square's many
## copies all count, as they do for the renderer. The shadows are a guess: whatever may throw one near by, once.
func _tally(what: String, cam: Camera3D) -> int:
	var names := {}
	for k: String in main.world._prefabs:
		names[main.world._prefabs[k]] = k
	var eye := cam.global_position
	var planes := cam.get_frustum()
	var by := {}
	var sizes := {}
	var all := 0
	for g: GeometryInstance3D in main.find_children("*", "GeometryInstance3D", true, false):
		var many := 1
		var m: Mesh
		if g is MultiMeshInstance3D and g.multimesh:
			m = g.multimesh.mesh
			many = g.multimesh.visible_instance_count if g.multimesh.visible_instance_count >= 0 else g.multimesh.instance_count
		elif g is MeshInstance3D:
			m = g.mesh
		if m == null or not g.is_visible_in_tree():
			continue
		# What there is many of in a square is as far off as the square is.
		var land := g.get_parent().get_child(0) as MeshInstance3D if g is MultiMeshInstance3D and g.get_parent().get_parent() == main.world else null
		var box: AABB = g.global_transform * (land if land else g).get_aabb()
		var away := eye.distance_to(box.get_center())
		if (g.visibility_range_end > 0.0 and away > g.visibility_range_end) or away < g.visibility_range_begin:
			continue
		if not sizes.has(m):
			sizes[m] = range(m.get_surface_count()).map(func(i: int) -> int:
				var a := m.surface_get_arrays(i)
				return (a[Mesh.ARRAY_INDEX].size() if a[Mesh.ARRAY_INDEX] else a[Mesh.ARRAY_VERTEX].size()) / 3)
		var near := box.get_center() - (box.get_center() - eye).limit_length(box.size.length() / 2.0)
		var size := 0
		for i in m.get_surface_count():
			var one: int = sizes[m][i]
			for l: Array in (m.get_meta("lods")[i] if m.has_meta("lods") else []):
				# As the engine picks: how wide its error is on the screen, in pixels.
				if l[0] * g.global_basis.get_scale().x / maxf(0.01, eye.distance_to(near) * 2.0 * tan(deg_to_rad(cam.fov / 2.0)) * 16.0 / 9.0) * 1600.0 < main.get_viewport().mesh_lod_threshold:
					one = l[1]
			size += one
		var n := size * many
		var seen: bool = g.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY and planes.all(func(q: Plane) -> bool: return q.distance_to(box.get_support(-q.normal)) < 0.0)
		var shade: bool = g.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and eye.distance_to(near) < main.sky._sun.directional_shadow_max_distance
		var key: String = names.get(m, "")
		if key == "":
			var up: Node = g
			while up != main and key.count(" < ") < 2:
				var file: String = up.get_script().resource_path.get_file().get_basename() if up.get_script() else ""
				if file != "" and not key.ends_with(file):
					key += (" < " if key != "" else "") + file
				elif up.get_parent() == main.premises:
					key += " < " + up.name
				up = up.get_parent()
			if g.get_parent().get_parent() == main.world:
				key = "land" if g.get_index() == 0 else "buildings"
		var q: Array = by.get_or_add(key, [0, 0, 0])
		q[0] += many
		q[1] += n if seen else 0
		q[2] += n if shade else 0
		all += (n if seen else 0) + (n if shade else 0)
	var keys := by.keys()
	keys.sort_custom(func(a: String, b: String) -> bool: return by[a][1] + by[a][2] > by[b][1] + by[b][2])
	print("tally ", what, "  ", all / 1000, "k")
	for k: String in keys.slice(0, 14):
		print("    %-52s %6d of them  %6dk seen  %6dk in shadows" % [k, by[k][0], by[k][1] / 1000, by[k][2] / 1000])
	return all / 1000


func _signal(which: Variant) -> SignalSite:
	var all: Array = main.signals.sites
	if which is String:
		var i := all.find_custom(func(q: SignalSite) -> bool: return q.d.name == which)
		return all[i] if i >= 0 else null
	return all[int(which)] if int(which) < all.size() else null


## A post of a school zone from close by: which `way`, its `state`, the `page` on its screen, and from where to where one looks,
## in the post's own space. With `ladder` it stands there too.
func _solar(q: Dictionary, cam: Camera3D) -> void:
	var zones: SchoolZones = get_tree().root.find_children("*", "SchoolZones", true, false)[0]
	var w := zones.ways[int(q.get("way", 0))]
	var state: Dictionary = q.get("state", {}).duplicate(true)
	if state.has("lamps"):
		state.lamps = {int(state.lamps.keys()[0]): state.lamps.values()[0]}
	if state.has("clock"):
		state.clock = int(state.clock)
	zones.put(w, state)
	var box := zones.at_hand(w)
	box.page = int(q.get("page", 0))
	box._write()
	if q.get("ladder", false):
		box.lean(1.0 if w.post.spec.south.x >= 0.0 else -1.0, SolarKit.panel_at(w.post.spec, 0.0).origin)
	var at := w.post.global_transform
	cam.look_at_from_position(at * Vector3(q.eye[0], q.eye[1], q.eye[2]), at * Vector3(q.aim[0], q.aim[1], q.aim[2]))
