extends "res://scripts/tests/job_test.gd"
## The signal trade with the hardware of the Southwest, on a map that asks for it:
##   node tools/world/build.mjs southwest_test
##   godot --headless --path game res://scenes/swsignal_test.tscn -- --test [--map=southwest_test]
## Every kind of call there can be is found and mended as in job_test, the monitor sees what it should, the battery backup
## does what it says, everything in the cabinet and on the street can be pointed at, and nothing goes by its name on the
## other map. With --cost it only counts what a signal costs to draw, on whichever map.

var signals := Signals.new()


func _ready() -> void:
	if not GameState.args.has("map"):
		GameState.map_id = "southwest_test"
	var map := Maps.find(GameState.map_id)
	if map.is_empty() or not FileAccess.file_exists(map.dir.path_join("world.json")):
		print("FAIL  the map is not built: node tools/world/build.mjs southwest_test")
		get_tree().quit(1)
		return
	var net: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(map.dir.path_join("world.json")))
	for i in net.rail.crossings.size() if net.get("rail") else 0:
		Signals._tie(net, i)
	for d: Dictionary in net.signals:
		signals.sites.append(SignalSite.new(d, 36000.0))
	if GameState.args.has("cost"):
		_cost()
		get_tree().quit()
		return
	ok(SignalGear.west(), "the map asks for this set")
	if signals.sites.all(func(s: SignalSite) -> bool: return s.rail.is_empty()):
		# The crossings of the small map are too far from its signals. One is given a track, so that the relay for it is tried too.
		var d: Dictionary = net.signals[0].duplicate(true)
		d.name = "Made-up crossing"
		d.rail = {"x": 0, "phase": int(d.approaches[0].phase), "omit": [], "room": 20.0, "green": 16.0}
		signals.sites.append(SignalSite.new(d, 36000.0))
	ok(signals.sites.all(func(s: SignalSite) -> bool: return s.d.style == "west" and s.d.cabinet.kind == "rack_west" and s.cab.unit_kind == "rack"), "every signal has it")
	Kit.PARTS = SignalGear.parts(Kit.PARTS)
	Kit.reset()
	_street_side()
	_words()
	_kinds()
	_monitor()
	_backup()
	_cards()
	await _pointed()
	print("swsignal: %d checks, %d failed" % [n, bad])
	get_tree().quit(1 if bad else 0)


func _kinds() -> void:
	var jobs := Jobs.new()
	jobs.setup(signals)
	jobs._rng.seed = 5
	var none: Array[String] = []
	for kind: String in Jobs.kinds():
		var list := signals.sites.filter(func(s: SignalSite) -> bool: return Jobs.suits(kind, s))
		if list.is_empty():
			none.append(kind)
			continue
		for s: SignalSite in list.slice(0, 4):
			_run(s, 900)
			ok(s.cab.healthy(), "%s: %s healthy before" % [kind, s.d.name])
			Kit.reset()
			jobs.active = {}
			jobs.take(jobs.make(kind, s))
			_run(s, 2400)
			var j := jobs.active
			ok(_shows(kind, s) and (kind != "bbs" or not s.cab.bbs_good() and s.cab.healthy()), "%s shows at %s (%s %s)" % [kind, s.d.name, s.cab.fault, s.cab.mode])
			ok(not (jobs.mended(j) and s.dead_lamps().is_empty() and Jobs._parts_good(s.cab)), "%s is not done before it is mended" % kind)
			if kind == "bbs":
				s.cab.bbs.bad = {}
			else:
				_mend(kind, s, j)
			if s.cab.m_state == Cabinet.M_FAULT:
				s.cab.reset()
			_run(s, 1500)
			ok(jobs.mended(j) and s.cab.healthy() and s.dead_lamps().is_empty() and _switches(s) and s.cab.bbs_good(), "%s mended at %s: %s %s" % [kind, s.d.name, s.cab.fault, s.ctl.audit()])
			jobs.heal(s)
			_run(s, 900)
			ok(s.cab.healthy(), "%s healed at %s" % [kind, s.d.name])
	# This small map has no such signal. A new kind that suits nothing has to be looked at.
	print("no signal here can have: ", ", ".join(none))
	ok(none.all(func(k: String) -> bool: return k in ["fish_dead", "puck_flat", "puck_hub", "bike_min", "cam_dirty", "cam_dead", "cam_aim", "zones", "radar_dead", "radar_aim"]), "only ways of seeing traffic are missing: %s" % [none])


## Each channel that is in use, with its red gone and then with a green that stays on.
func _monitor() -> void:
	var s: SignalSite = signals.sites[0]
	for q in signals.sites:
		if q.d.heads.size() > s.d.heads.size():
			s = q
	var c := s.cab
	for ph in range(1, 9):
		if not s.ctl.prog.in_use[ph]:
			continue
		c.ls[ph].bad = {"R": "open"}
		_run(s, 2400)
		ok(c.mode == Cabinet.FLASH and c.fault == "RED FAIL" and ph in c.fault_ch, "no red on channel %d: %s %s" % [ph, c.fault, c.fault_ch])
		c.ls[ph].bad = {}
		c.reset()
		_run(s, 900)
		ok(c.healthy(), "and it runs again after RESET")
		c.ls[ph].bad = {"G": "short"}
		_run(s, 2400)
		ok(c.mode == Cabinet.FLASH and c.fault != "" and ph in c.fault_ch, "a green that stays on at channel %d: %s %s" % [ph, c.fault, c.fault_ch])
		c.reset()
		_run(s, 900)
		ok(c.mode == Cabinet.FLASH, "RESET does not hold while the switch pack is bad")
		c.ls[ph].bad = {}
		c.reset()
		_run(s, 900)
		ok(c.healthy(), "a new switch pack at channel %d" % ph)
	c.mmu.card = false
	_run(s, 100)
	ok(c.mode == Cabinet.FLASH, "without its program card it flashes")
	c.mmu.card = true
	c.reset()
	_run(s, 900)
	ok(c.healthy(), "and with it it runs")


func _backup() -> void:
	var with := signals.sites.filter(func(q: SignalSite) -> bool: return q.d.cabinet.bbs)
	ok(not with.is_empty() and with.size() < signals.sites.size(), "%d of %d signals have batteries" % [with.size(), signals.sites.size()])
	for s: SignalSite in signals.sites:
		var c := s.cab
		ok(c.battery.is_empty() != s.d.cabinet.bbs, "%s: batteries where there is a cabinet for them" % s.d.name)
		c.utility = false
		_run(s, 300)
		ok(c.source() == ("battery" if s.d.cabinet.bbs else "") and (c.mode != Cabinet.DARK) == s.d.cabinet.bbs, "%s with the power out: %s" % [s.d.name, c.source()])
		if s.d.cabinet.bbs:
			ok(c.battery.cap >= 7200.0, "good for two hours")
			for how: String in ["dead", "out", "bypass"]:
				c.bbs = {"in": how != "out", "bad": {"dead": true} if how == "dead" else {}}
				c.bypass = how == "bypass"
				_run(s, 300)
				ok(c.mode == Cabinet.DARK and c.source() == "", "%s: dark when the batteries are %s" % [s.d.name, how])
			c.bbs = {"in": true, "bad": {}}
			c.bypass = false
			ok(absf(c.read("string") - 48.0) < 9.0, "%.1f V on the string" % c.read("string"))
			c.bbs.bad = {"dead": true}
			ok(c.read("string") < 36.0, "and %.1f V when one is dead" % c.read("string"))
			c.bbs.bad = {}
			ok(absf(c.read("service")) < 2.0, "nothing at the meter")
		c.utility = true
		_run(s, 300)
		if c.m_state == Cabinet.M_FAULT:
			c.reset()
		_run(s, 1500)
		ok(c.healthy() and c.read("service") > 100.0, "%s runs again: %s" % [s.d.name, c.fault])


## Every detector has a card and a light, however many there are.
func _cards() -> void:
	for s: SignalSite in signals.sites:
		var seen := {}
		for q: Array in s.card_lights:
			for i in q:
				seen[i] = true
		for i in s.ctl.detectors.size():
			ok(seen.has(i), "%s: detector %d has a light" % [s.d.name, i])
			ok(s.card_of(i) >= 1 and s.card_of(i) <= s.cards_n(), "%s: detector %d has a card" % [s.d.name, i])
		if s.sees == "loop":
			for i in s.ctl.detectors.size():
				ok(i in s.card_lights[s.light_of(i) - 1] and (s.light_of(i) - 1) / 2 + 1 == s.card_of(i), "%s: loop %d is on its own card" % [s.d.name, i])


func _street_side() -> void:
	for s: SignalSite in signals.sites:
		ok(s.lamps.size() + s.d.peds.size() <= SiteView.MAX, "%s has %d lights, more than the shader has room for" % [s.d.name, s.lamps.size() + s.d.peds.size()])
		for a: Dictionary in s.d.approaches:
			var mine: Array = s.d.heads.filter(func(q: Dictionary) -> bool: return int(q.get("leg", -1)) == int(a.leg))
			if a.get("left", "") == "protected":
				ok(mine.filter(func(q: Dictionary) -> bool: return int(q.phase) == int(a.leftPhase)).size() >= 2, "%s %s: two arrows at least for the left turn" % [s.d.name, a.bound])
			# On the stem of a T the arrows run on the phase of the left turn, so it is the movement that counts.
			ok(mine.filter(func(q: Dictionary) -> bool: return int(q.phase) == int(a.phase) or int(q.get("thru", -1)) == int(a.phase)).size() >= 2, "%s %s: two faces at least" % [s.d.name, a.bound])


## No word of the other map's hardware is left, on a part, in the guide or in what gave a fault away.
func _words() -> void:
	var said: Array[String] = []
	for k: String in Kit.PARTS:
		said.append(str(Kit.PARTS[k][0]))
	for p: Array in SignalGear.pages(GuideDetectors.with(Guide.PAGES)):
		said.append(p[0])
		said.append(p[1])
	for k: String in Jobs.kinds():
		said.append(Jobs.cause(k))
		said.append(SignalGear.tell(k))
		ok(Dispatcher.SIGNAL_CALLS.has(k), "the desk has a line for " + k)
	for t in said:
		for w: String in ["load switch", "malfunction", "handhole", "detector rack", "contactor", "on the door", "2070"]:
			ok(w not in t.to_lower(), "\"%s\" is not what it is called here: %s" % [w, t.left(90)])
	ok(Kit.PARTS.has("bbs") and Kit.stock.has("bbs"), "the truck carries batteries")


## The cabinet and the street hardware as they stand, with a ray from where a person could be to everything there is.
func _pointed() -> void:
	for sees: String in ["loop", "bullet", "radar", "hybrid", "thermal"]:
		var list := signals.sites.filter(func(q: SignalSite) -> bool: return q.sees == sees)
		list.sort_custom(func(a: SignalSite, b: SignalSite) -> bool: return int(a.d.cabinet.bbs) * 2 + int(not a.rail.is_empty()) > int(b.d.cabinet.bbs) * 2 + int(not b.rail.is_empty()))
		if not list.is_empty():
			await _point_at(list[0])
	for s in signals.sites:
		if not s.rail.is_empty():
			await _point_at(s)
			break


func _point_at(s: SignalSite) -> void:
	var c := Cabinet3D.new(s)
	add_child(c)
	c.set_open(true, true)
	if s.d.cabinet.bbs:
		c.open_backup(true, true)
	for i in 4:
		await get_tree().physics_frame
	var want := ["supply", "fl0", "breaker:main", "breaker:signal", "breaker:aux", "contactor", "surge", "terms", "det1", "walks", "sw:CONTROLLER", "sw:STOP TIME", "sw:SIGNALS", "service"]
	for i in range(1, 17):
		want.append("ls%d" % i)
	for i in range(1, 7):
		want.append("ftr%d" % i)
	if s.d.cabinet.bbs:
		want.append_array(["bbs", "bbs_unit", "bypass"])
	if not s.evp.is_empty():
		want.append("evp")
	if not s.rail.is_empty():
		want.append("rail")
	for k: String in want:
		ok(c.uses.has(k), "%s has %s" % [s.d.name, k])
	var space := (c as Node3D).get_world_3d().direct_space_state
	for k: String in c.uses:
		var u: Usable = c.uses[k]
		if not is_instance_valid(u) or u.is_queued_for_deletion() or u.collision_layer == 0:
			continue
		# Doors that stand open are out of the way.
		if k in ["door", "police", "bbs_door", "battery"]:
			continue
		var from: Node3D = c if k != "service" else u
		var hit := false
		for q: Vector3 in [Vector3(0, 1.62, 1.1), Vector3(0, 0.95, 1.1), Vector3(0.45, 1.62, 1.1), Vector3(-0.45, 1.62, 1.1), Vector3(0.45, 0.95, 1.0), Vector3(-0.45, 0.95, 1.0), Vector3(-0.8, 1.3, 1.2), Vector3(0.8, 1.3, 1.2)]:
			var eye := from.global_position + from.global_basis.x * q.x - from.global_basis.z * q.z
			eye.y = c.global_position.y - 0.12 + q.y
			var ray := PhysicsRayQueryParameters3D.create(eye, eye + (u.global_position - eye) * 1.05, Usable.LAYER)
			ray.collide_with_areas = true
			var r := space.intersect_ray(ray)
			if not r.is_empty() and r.collider == u:
				hit = true
				break
		ok(hit, "%s: %s (%s) can be pointed at" % [s.d.name, k, Usable.say(u.label)])
	c.queue_free()
	await get_tree().process_frame


## Triangles, surfaces and nodes of a signal: the street side, and its cabinet shut and open.
func _cost() -> void:
	Mats.setup()
	var by := {}
	for s in signals.sites.slice(0, 60) if signals.sites.size() > 60 else signals.sites:
		var v := SiteView.new(s)
		add_child(v)
		v.complete()
		var c := Cabinet3D.new(s)
		add_child(c)
		var row := _count(v) + _count(c)
		c.set_open(true, true)
		if c._b_door:
			c.open_backup(true, true)
		row += _count(c)
		v.free()
		c.free()
		if not by.has(s.d.style):
			by[s.d.style] = []
		by[s.d.style].append([row, s.approaches.size(), s.d.heads.size(), s.d.poles.size()])
	for k: String in by:
		var all: Array = by[k]
		var sum := [0, 0, 0, 0, 0, 0, 0, 0, 0]
		for q: Array in all:
			for i in 6:
				sum[i] += q[0][i]
			for i in 3:
				sum[6 + i] += q[i + 1]
		print("%s, %d signals, on average: street %d triangles in %d surfaces; cabinet shut %d in %d, open %d in %d; %.1f approaches, %.1f heads, %.1f poles; most in the street %d in %d" % ([k, all.size()] + sum.slice(0, 6).map(func(x: int) -> int: return x / all.size()) + sum.slice(6).map(func(x: int) -> float: return float(x) / all.size()) + [all.map(func(q: Array) -> int: return q[0][0]).max(), all.map(func(q: Array) -> int: return q[0][1]).max()]))


func _count(root: Node) -> Array:
	var tris := 0
	var draws := 0
	for m: Node in root.find_children("*", "GeometryInstance3D", true, false):
		if m is MeshInstance3D and m.mesh:
			draws += m.mesh.get_surface_count()
			tris += m.mesh.get_faces().size() / 3
		elif m is Label3D:
			draws += 1
			tris += 2 * (m as Label3D).text.length()
	return [tris, draws]
