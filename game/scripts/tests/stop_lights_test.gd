extends Node
## Tests of the lights on STOP signs (StopLights, SolarPost, SolarKit), without a window:
##   godot --headless --path game res://scenes/stop_lights_test.tscn -- --test
## They flash 50 to 60 times a minute by a real clock, also at a faster game speed and in a power outage; only those within sight are
## there; a map without any is fine; and those of the built maps stand at STOP signs, and never where a flasher hangs overhead.

var fails := 0
var checks := 0
var signals: Signals


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		print("FAIL  ", what)


func _ready() -> void:
	Mats.setup()
	signals = Signals.new()
	add_child(signals)
	signals.setup({"signals": []}, 3000.0)
	var none := StopLights.new()
	add_child(none)
	none.setup({}, signals)
	check(none.list.is_empty() and not none.is_processing(), "a map without any has nothing to do")
	var all := StopLights.new()
	add_child(all)
	all.setup({"stop_lights": [_made(0, 0.0, 0), _made(1, 60.0, 16), _made(2, 90.0, 48), _made(3, 5000.0, 0)]}, signals)
	for i in 4:
		var t := Time.get_ticks_usec()
		all.refresh()
		print("  one built in %.1f ms" % ((Time.get_ticks_usec() - t) / 1000.0))
	check(all.near.size() == 3 and all.list[3].post == null, "those near by are there and the far one is not")
	for l in all.near:
		_shape(l)
	await _flash(all, 1.0, 10.0)
	await _flash(all, 4.0, 5.0)
	GameState.outages = [Vector4(0, 0, 900, 1)]
	await _flash(all, 1.0, 5.0)
	GameState.outages = []
	_faults(all)
	# Told to stop, drivers see nothing.
	all.near[1].post.wanted = false
	await get_tree().process_frame
	await get_tree().process_frame
	check(not all.near[1].post.flashing and not all.near[1].post.lit(), "one that should not flash is dark")
	all.near[1].post.wanted = true
	GameState.reduce_flashing = true
	var still := true
	for i in 90:
		await get_tree().process_frame
		still = still and all.near.all(func(l: StopLights.Light) -> bool: return l.post.lit())
	check(still, "with less flashing they glow and do not flash")
	GameState.reduce_flashing = false
	var t := Time.get_ticks_usec()
	for i in 1000:
		all._process(0.0001)
	print("  %.1f us a frame for three" % ((Time.get_ticks_usec() - t) / 1000.0))
	signals.focus = Vector3(5000, 0, 0)
	all.refresh()
	check(all.near.size() == 1 and not all.list[0].post.visible, "and when one is far away they are put aside")
	_maps()
	print("%d checks, %d failed" % [checks, fails])
	get_tree().quit(1 if fails > 0 else 0)


static func _made(id: int, x: float, leds: int) -> Dictionary:
	var d := {"id": id, "node": id, "leg": 0, "name": "Test %d" % id, "why": "fast", "p": [x, 0, 0], "f": [0.6, 0.8], "up": 2.56, "w": 0.762, "high": 3.8, "rate": 55, "lit": 0.5}
	if leds > 0:
		d.merge({"kind": "edge", "neck": 2.94 if id == 1 else 0.0, "leds": {"n": leds, "flat": 0.3715, "color": "R" if id == 1 else "W"}})
	else:
		d.merge({"kind": "above", "heads": [[0, 3.468]], "body": "black"})
	return d


## What there is of it, how heavy it is, and that its LEDs are in the border of the sign.
func _shape(l: StopLights.Light) -> void:
	var tris := 0
	var surfaces := 0
	for mi: MeshInstance3D in l.post.find_children("*", "MeshInstance3D", true, false):
		surfaces += mi.mesh.get_surface_count()
		for i in mi.mesh.get_surface_count():
			var a := mi.mesh.surface_get_arrays(i)
			tris += (a[Mesh.ARRAY_INDEX].size() if a[Mesh.ARRAY_INDEX] else a[Mesh.ARRAY_VERTEX].size()) / 3
	print("  %s: %d surfaces, %d triangles" % [l.d.name, surfaces, tris])
	check(tris < 3500 and surfaces <= 8, "%s stays cheap to draw" % l.d.name)
	check((l.post.basis * Vector3.FORWARD).dot(Vector3(0.6, 0, 0.8)) > 0.999, "%s looks where its sign does" % l.d.name)
	if l.d.has("leds"):
		var at := SolarKit.around(int(l.d.leds.n), float(l.d.leds.flat))
		var ok := at.size() == int(l.d.leds.n)
		for p in at:
			var out := 0.0
			for k in 8:
				out = maxf(out, p.dot(Vector2.from_angle(k * PI / 4.0)))
			ok = ok and out < 0.381 - SolarKit.LED + 0.0001 and out > 0.381 - 0.0191
		check(ok, "%s: every LED is in the white border" % l.d.name)


## Every fault of one: what drivers see then, that it is told to others as it is, and that nothing is left of it afterwards.
func _faults(all: StopLights) -> void:
	var bad := {"battery": {"in": true, "bad": {"worn": true}}, "unit": {"in": true, "bad": {"dead": true}}, "lamps": {0: "dead"}, "mode": "OFF"}
	for l in all.near:
		var parts := l.post.get_child_count()
		for k: String in bad:
			all.put(l, {k: bad[k]})
			l.post.show_(20.0)
			check(not l.post.flashing and not l.post.lit() and not l.fine(), "%s: %s makes it dark" % [l.d.name, k])
		all.put(l, {"lamps": {0: "few"}})
		l.post.show_(20.0)
		check(l.post.flashing and not l.fine(), "%s: half of a light still flashes" % l.d.name)
		all.put(l, {"unit": {"in": true, "bad": {"stuck": true}}})
		var always := true
		for i in 20:
			l.post.show_(20.0 + i * 0.13)
			always = always and l.post.lit()
		check(always and not l.post.flashing, "%s: a stuck one is on and does not flash" % l.d.name)
		var was := l.post.basis
		all.put(l, {"twist": 1.0})
		check(absf(was.z.angle_to(l.post.basis.z) - 1.0) < 0.01, "%s: knocked round, it looks elsewhere" % l.d.name)
		var told: Variant = bytes_to_var(var_to_bytes(l.state))
		check(l.fits({"battery": bad.battery, "door": true}) and l.fits(told) == l.turns and not l.fits({"twist": INF}) and not l.fits({"lamps": {3: "dead"}}) and not l.fits({"clock": 5}), "%s: only what can be is let in" % l.d.name)
		check(all.changed().keys() == [l.id] and all.find(l.id) == l, "%s is the one that is saved" % l.d.name)
		all.put(l, {})
		check(l.fine() and l.post.basis.is_equal_approx(was) and all.changed().is_empty() and l.post.get_child_count() <= parts, "%s: put right, nothing is left of it" % l.d.name)
		all.at_hand(l)
		check(l.post.has_node("Case") and l.post.box.uses.has("lamp0") and not l.post.box.uses.has("battery"), "%s: with the door shut the battery is out of reach" % l.d.name)
		l.post.change("door", true)
		check(l.post.box.uses.has("battery") and l.post.box.uses.has("out0"), "%s: with the door open it is not" % l.d.name)
		all.put(l, {})
		l.post.near(false)
		check(not l.post.has_node("Case"), "%s: with nobody near it is one piece again" % l.d.name)
	var far := all.list[3]
	all.put(far, {})
	check(far.post == null, "one that nobody has seen is not made for nothing")


func _flash(all: StopLights, speed: float, seconds: float) -> void:
	Engine.time_scale = speed
	await get_tree().process_frame
	var n := all.near.size()
	var ups := []
	var lit := []
	var was := []
	for i in n:
		ups.append(0)
		lit.append(0)
		was.append(all.near[i].post.lit())
	var frames := 0
	var clock := signals.clock + signals.since()
	var wall := Time.get_ticks_msec()
	while Time.get_ticks_msec() - wall < seconds * 1000.0:
		await get_tree().process_frame
		frames += 1
		for i in n:
			var now := all.near[i].post.lit()
			ups[i] += int(now and not was[i])
			lit[i] += int(now)
			was[i] = now
	var passed := signals.clock + signals.since() - clock
	Engine.time_scale = 1.0
	for i in n:
		print("  %d times as fast, %s: on %d times in %.1f s, %.1f a minute, lit for %.2f of it" % [speed, all.near[i].d.name, ups[i], passed, ups[i] / passed * 60.0, float(lit[i]) / frames])
		check(absf(ups[i] - passed * 55.0 / 60.0) <= 1.0, "%s goes on %d times in %.1f s" % [all.near[i].d.name, ups[i], passed])
		check(absf(float(lit[i]) / frames - 0.5) < 0.12, "%s is lit for half of the time" % all.near[i].d.name)


func _maps() -> void:
	for m: Dictionary in Maps.all():
		var net: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(str(m.dir).path_join("world.json")))
		var over := {}
		for b: Dictionary in net.get("beacons", []):
			over[int(b.node)] = true
		var kinds := {}
		var seen := {}
		for d: Dictionary in net.get("stop_lights", []):
			kinds[d.kind] = kinds.get(d.kind, 0) + 1
			var n: Dictionary = net.nodes[int(d.node)]
			check(n.ctl == "stop" and n.legs[int(d.leg)].stops, "%s, %s: a STOP sign is there" % [m.id, d.name])
			check(not over.has(int(d.node)), "%s, %s: no flasher hangs over it" % [m.id, d.name])
			check(not seen.has(int(d.node)), "%s, %s: one at a junction" % [m.id, d.name])
			seen[int(d.node)] = true
			check(d.has("heads") != d.has("leds") and d.rate >= 50 and d.rate <= 60 and d.why in ["fast", "hidden", "crashes"], "%s, %s: a head or LEDs, at a lawful pace, for a reason" % [m.id, d.name])
			if d.has("heads"):
				var gap: float = d.heads[0][1] - Hardware.SECTION / 2.0 - d.up - d.w / 2.0
				check(gap >= 0.304 and gap <= 0.611, "%s, %s: the head is %.2f m over the sign" % [m.id, d.name, gap])
		print("%s: %d lights on STOP signs %s" % [m.id, seen.size(), kinds])
