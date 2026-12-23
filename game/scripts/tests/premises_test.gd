extends Node3D
## Tests of the buildings that can be gone into, without a window:
##   godot --headless --path game res://scenes/premises_test.tscn -- --test
## Every plan holds together, the panel answers its devices as a real one does, a fire is the same fire
## every time, and the largest buildings go up, fill with people and empty again without costing much.
## --only=<part> runs one part, --plan=<name> puts up another building, and --cost prints what each piece takes.

var fails := 0
var checks := 0


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		print("FAIL  ", what)


func _ready() -> void:
	GameState.trade = "fire"
	Mats.setup()
	var only: String = GameState.args.get("only", "")
	for part: String in ["plans", "panel", "sim"]:
		if only == "" or only == part:
			await call("_" + part)
	for plan: String in ([GameState.args.plan] if GameState.args.has("plan") else ["factory", "school"]) if only in ["", "town"] else []:
		await _town(plan)
	print("%d checks, %d failed" % [checks, fails])
	get_tree().quit(1 if fails > 0 else 0)


func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


# ---------------------------------------------------------------- the plans

func _plans() -> void:
	for file in DirAccess.get_files_at("res://data/life/sites"):
		if file.ends_with(".json"):
			_plan(file.get_basename(), JSON.parse_string(FileAccess.get_file_as_string("res://data/life/sites/" + file)))


## What the builder, the fire, the people and the walk-throughs read from a plan has to be in it, and to make sense.
func _plan(n: String, m: Dictionary) -> void:
	for k: String in ["name", "site", "systems", "spawn", "occupancy", "paving", "floors", "roofs", "props", "devices", "hotspots"]:
		check(m.has(k), "%s: has %s" % [n, k])
	var rooms := []
	var ways := 0
	for f: Dictionary in m.floors:
		for r: Dictionary in f.rooms:
			check(r.rect[2] > r.rect[0] and r.rect[3] > r.rect[1], "%s: %s has a size" % [n, r.name])
			check(r.floor == "none" or MapBuilder.SURFACES.has(r.floor), "%s: %s has a floor of %s" % [n, r.name, r.floor])
			rooms.append({"name": String(r.name).to_lower(), "rect": r.rect, "y0": f.y, "y1": f.y + maxf(f.height, r.get("ceiling_height", 0.0))})
		for w: Dictionary in f.walls:
			var long := Vector2(w.a[0], w.a[1]).distance_to(Vector2(w.b[0], w.b[1]))
			check(long > 0.05 and (w.a[0] == w.b[0] or w.a[1] == w.b[1]), "%s: the wall at %s runs straight" % [n, w.a])
			for s: String in ["surface", "outside"]:
				check(not w.has(s) or MapBuilder.SURFACES.has(w[s]), "%s: a wall of %s" % [n, w.get(s)])
			var last := 0.0
			var ops: Array = w.get("openings", []).duplicate()
			ops.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.at < b.at)
			for o: Dictionary in ops:
				check(o.type in ["window", "glassdoor", "door", "opening", "bay", "overhead"], "%s: an opening of type %s" % [n, o.type])
				check(o.at - o.w / 2.0 > last - 0.02 and o.at + o.w / 2.0 < long + 0.02, "%s: the %s %s along the wall at %s fits in it" % [n, o.type, o.at, w.a])
				last = o.at + o.w / 2.0
				ways += int(w.get("exterior", false) and o.type in ["door", "glassdoor"])
	check(ways >= 2, "%s: %d ways out" % [n, ways])
	var room_at := func(p: Vector3) -> bool:
		return rooms.any(func(r: Dictionary) -> bool: return p.x > r.rect[0] - 0.7 and p.x < r.rect[2] + 0.7 and p.z > r.rect[1] - 0.7 and p.z < r.rect[3] + 0.7 and p.y > r.y0 - 0.2 and p.y < r.y1 + 0.5)
	for h: Dictionary in m.hotspots:
		check(room_at.call(Vector3(h.pos[0], h.pos[1], h.pos[2])), "%s: %s is in a room" % [n, h.name])
		check(h.get("class", "A") in FireWorld.CLASS_NAMES, "%s: %s burns as %s" % [n, h.name, h.get("class")])
	for k: String in ["work_rooms", "visit_rooms"]:
		for want: String in m.occupancy[k]:
			check(rooms.any(func(r: Dictionary) -> bool: return r.name.contains(want.to_lower())), "%s: %s names a room called %s" % [n, k, want])
	var kinds := {}
	for d: Dictionary in m.devices:
		check(Catalogue.devices.has(d.id), "%s: there is such a device as %s" % [n, d.id])
		check(MapBuilder.FACES.has(d.face), "%s: %s faces %s" % [n, d.id, d.face])
		check(d.at[0] > m.site[0] and d.at[0] < m.site[2] and d.at[2] > m.site[1] and d.at[2] < m.site[3], "%s: the %s at %s is on the lot" % [n, d.id, d.at])
		kinds[Catalogue.get_device(d.id).get("kind", "")] = true
	# The inspection goes round one of each of these.
	for k: String in ["panel", "riser", "valve", "pull", "detector", "sprinkler", "exitsign"]:
		check(kinds.has(k), "%s: has a %s" % [n, k])
	for p: Dictionary in m.props:
		check(p.box.size() == 6, "%s: a prop's box" % n)
		check(not p.has("model") or p.model in Props.MODELS or Furniture.has(p.model) or Equipment.has(p.model), "%s: there is such a thing as a %s" % [n, p.get("model")])
		check(MapBuilder.SURFACES.has(p.surface), "%s: a prop of %s" % [n, p.surface])


# ---------------------------------------------------------------- the panel

func put(s: FireSystem, id: String, zone: String) -> Device:
	var d := Device.new().setup(id, s)
	d.zone = zone
	add_child(d)
	return d


func _panel() -> void:
	var s := FireSystem.new()
	add_child(s)
	var smoke := put(s, "smoke_trivant", "OFFICE")
	var heat := put(s, "heat_ts56", "KITCHEN")
	var pull := put(s, "pull_wedgeline", "LOBBY")
	var horn := put(s, "c49_hornstrobe_red", "OFFICE")
	var gong := put(s, "water_motor_gong", "OUTSIDE")
	var riser := put(s, "sprinkler_alarm_valve", "RISER ROOM")
	var valve := put(s, "osy_gate_valve", "RISER ROOM")
	var head: Device
	for id: String in Catalogue.ids_of_kind(["sprinkler"]):
		head = put(s, id, "OFFICE")
		break
	await frames(3)
	check(not head.is_processing() and not pull.is_processing() and not horn.is_processing(), "a quiet device costs nothing")

	# Alarm, silence, reset.
	pull.interact(null)
	check(s.in_alarm and s.audible_for(horn) and pull._look == "pulled", "a pulled station sounds the horns")
	await frames(2)
	check(horn.is_processing(), "and the strobes wake")
	check(s.reset() != "" and s.in_alarm, "a reset fails while the station is down")
	s.silence()
	check(not s.audible_for(horn) and s.strobes_active(horn), "silence stops the horns and leaves the strobes")
	pull.interact(null)
	check(s.reset() == "" and not s.in_alarm, "with the station reset, so does the panel")
	await frames(3)
	check(not horn.is_processing() and not horn._lens.visible, "and the strobes go to sleep, dark")

	# Slow frames still show every flash.
	s.start_drill()
	var seen := 0
	for i in 12:
		OS.delay_msec(170)
		await get_tree().process_frame
		seen += int(s.flash_on())
	check(seen >= 2, "at six frames a second the strobes still flash: %d in two seconds" % seen)

	# A real alarm in the middle of a drill.
	s.set_program("drill_strobes_only", true)
	check(not s.audible_for(horn), "a quiet drill is quiet")
	smoke._detect()
	check(not s.drill and s.audible_for(horn) and s.state_text().begins_with("FIRE ALARM"), "smoke during a drill is a fire alarm")
	smoke.latched = false
	s.reset()

	# Verification: for smoke alone, and only for smoke that stays.
	s.set_program("alarm_verification", true)
	heat._detect()
	check(s.in_alarm, "a heat detector is not verified")
	heat.latched = false
	s.reset()
	smoke.fire_sense(true)
	check(not s.in_alarm and smoke._verifying, "smoke is looked at twice")
	smoke.fire_sense(false)
	smoke._process(Device.ALARM_VERIFY_SECONDS + 0.1)
	check(not s.in_alarm and not smoke._verifying, "a puff that has gone is no alarm")
	smoke.fire_sense(true)
	smoke._process(Device.ALARM_VERIFY_SECONDS + 0.1)
	check(s.in_alarm, "smoke that stays is")
	smoke.fire_sense(false)
	s.reset()
	smoke.interact(null)
	smoke._process(2.6)
	smoke._process(Device.ALARM_VERIFY_SECONDS + 0.1)
	check(s.in_alarm, "and so is a technician's test")
	smoke.latched = false
	s.reset()

	# Supervision.
	valve.interact(null)
	check(not s.in_alarm and s.severity() == 2, "a shut valve is supervisory, not an alarm")
	valve.interact(null)
	check(s.severity() == 0, "and clears when it is opened")
	s.set_ac_power(false)
	check(s.severity() == 1, "no mains is a trouble")
	s.set_ac_power(true)

	# The gong is driven by the water, whatever the panel has been told.
	s.set_zone_option("RISER ROOM", "disabled", true)
	riser.interact(null)
	riser._process(Device.WATERFLOW_RETARD + 0.1)
	check(riser.latched and not s.in_alarm and gong._audio.get_meta("sound", "") != "", "a disabled zone keeps the horns quiet, and the water still rings its gong")
	riser.interact(null)
	check(gong._audio.get_meta("sound", "") == "", "until it stops")
	head.fused = true
	check(head._look == "fused", "a fused head looks it")
	for c in get_children():
		c.queue_free()
	await frames(2)


# ---------------------------------------------------------------- the fire

func _burn(seed_: int) -> FireSim:
	var f := FireSim.new(seed_)
	var defs := []
	for i in 6:
		defs.append({"name": "Office %d" % i, "rect": [i * 6.0, 0.0, i * 6.0 + 6.0, 6.0], "floor_y": 0.0, "ceil_y": 3.0})
	f.add_rooms(defs)
	for i in 5:
		f.add_portal(i, i + 1, Vector3(i * 6.0 + 6.0, 0, 3), 1.0, 2.1, i % 2 == 1)
	f.add_portal(0, -1, Vector3(0, 0, 3), 1.0, 2.1, false)
	for i in 6:
		f.add_sprinkler(Vector3(i * 6.0 + 3.0, 2.9, 3.0), i)
		f.add_sensor(Vector3(i * 6.0 + 2.0, 2.9, 2.0), i, "smoke")
	return f


func _sim() -> void:
	var a := _burn(5)
	check(not a.burning() and a.touched.is_empty(), "nothing burns at first")
	a.advance(10.0)
	check(a.heads_idle, "cold heads are left alone")
	var b := _burn(5)
	b.advance(10.0)
	for f: FireSim in [a, b]:
		check(f.ignite(Vector3(3, 0.5, 3), false), "it lights")
		f.water_on = false
		f.advance(420.0)
	check(a.state_hash() == b.state_hash(), "the same seed burns the same way")
	check(a.burning() and a.touched.has(0) and a.fire_damage() > 0.0, "it is burning, and has done harm")
	check(a.touched.size() > 1, "and has gone through a doorway: %s" % [a.touched.keys()])
	check(a.sprinklers[0].fused and a.sensors[0].active, "the head and the detector over it know")
	a.water_on = true
	for f: FireSim in [a, b]:
		f.advance(120.0)
	check(a.total_q() < b.total_q() * 0.8, "water brings it down: %d kW against %d" % [a.total_q(), b.total_q()])
	for agent: String in FireSim.AGENT_EFFECT:
		for cls: String in FireWorld.CLASS_NAMES:
			check(FireSim.AGENT_EFFECT[agent].has(cls), "%s on a class %s fire does something" % [agent, cls])
	a.clear()
	a.advance(1.0)
	check(not a.burning() and a.fire_damage() == 0.0 and a.heads_idle, "cleared, it never happened")


# ---------------------------------------------------------------- a building in the town

func up(plan: String, at := Vector3.ZERO) -> Premises.Place:
	var m: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/life/sites/%s.json" % plan))
	var all := Premises.new()
	all.sky = SkyDome.new()
	all.add_child(all.sky)
	all.setup([{"id": plan, "plan": plan, "name": "Test " + plan, "origin": [at.x, at.y, at.z], "size": [m.site[2], m.site[3]]}])
	add_child(all)
	all.focus = at
	var p := all.find(plan)
	for i in 20000:
		if p.ready:
			break
		await get_tree().process_frame
	return p


func spent(what: String, times: int, f: Callable) -> float:
	var t := Time.get_ticks_usec()
	for i in times:
		f.call()
	var each := (Time.get_ticks_usec() - t) / 1000.0 / times
	if GameState.args.has("cost"):
		print("  %-28s %8.3f ms" % [what, each])
	return each


## Everything a technician has to point at can be seen from in front of it, with nothing built over it.
func _in_sight(plan: String, p: Premises.Place) -> void:
	var space := get_world_3d().direct_space_state
	for d: Device in p.builder.devices():
		if not d.kind() in ["sprinkler", "detector", "detectorstrobe", "pull", "horn", "hornstrobe", "speakerstrobe", "strobe", "panel", "elight", "exitsign"]:
			continue
		var out := -d.global_basis.z
		var from := d.global_position + out * 0.6
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, d.global_position, 3))
		var what: Object = hit.get("collider")
		var by := ""
		if what is Node3D and what != d:
			by = "%s %s, %s" % [what.name, what.global_position - p.root.global_position, hit.position]
		check(what == d, "%s: the %s in %s at %s is in the open: %s" % [plan, d.device_id, d.zone, d.global_position, by])


func _town(plan: String) -> void:
	var from := Time.get_ticks_msec()
	var p := await up(plan)
	check(p.ready, "%s goes up" % plan)
	if GameState.args.has("cost"):
		print("  %s up in %.1f s, %d devices, %d nodes" % [plan, (Time.get_ticks_msec() - from) / 1000.0, p.builder.devices().size(), get_tree().get_node_count()])
	for i in 600:
		if p.fire.crowd.started:
			break
		await get_tree().process_frame
	check(p.fire.crowd.started, "people are in it")
	var t := Time.get_ticks_usec()
	await frames(1)
	var first := (Time.get_ticks_usec() - t) / 1000.0
	await frames(30)
	if GameState.args.has("cost"):
		print("  %d people, the frame they come in %.1f ms" % [p.fire.crowd.people.size(), first])
	_in_sight(plan, p)
	var idle := 0
	for d: Device in p.builder.devices():
		idle += int(not d.is_processing())
	if GameState.args.has("cost"):
		print("  %d of %d devices idle" % [idle, p.builder.devices().size()])
	var f := p.fire
	spent("frame, all of it", 1, func() -> void: pass)
	spent("devices, a frame", 20, func() -> void:
		for d: Device in f._devices:
			if d.is_processing():
				d._process(0.016))
	spent("people, a frame", 20, func() -> void: f._process(0.016))
	spent("tick", 40, func() -> void: f._tick())
	spent("  model", 40, func() -> void: f.sim.step())
	spent("  crowd", 40, func() -> void: f.crowd.step(false, false))
	spent("  signals", 10, func() -> void: f.crowd._read_signals())
	spent("  heads and sensors", 40, func() -> void:
		f._pull_device_state()
		f._tick_devices())
	spent("  one room's ways out", 10, func() -> void: f.crowd._plan_ahead())
	spent("effects", 20, func() -> void: f._update_fx(0.2))
	spent("hearing", 20, func() -> void: f.update_hearing())
	spent("busy", 20, func() -> void: f.busy())
	spent("devices()", 20, func() -> void: p.builder.devices())
	if f.egress:
		spent("exit lights", 20, func() -> void: f.egress._run(0.0, 0.0))
	spent("crowd start", 1, func() -> void: f.crowd.start(f.crowd.busy_time()))
	p.root.get_parent().queue_free()
	await frames(3)
