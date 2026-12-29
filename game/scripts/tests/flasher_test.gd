extends Node
## Tests of the flashers over STOP signs (Beacon, BeaconView, Beacons), without a window:
##   godot --headless --path game res://scenes/flasher_test.tscn -- --test
## They flash as often as the map says by a real clock, at the game's own speed and faster, far away and near by; they are dark
## without power; and what the built maps have hung keeps to the rules.

var fails := 0
var checks := 0
var signals: Signals
var world: World


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		print("FAIL  ", what)


func _ready() -> void:
	Mats.setup()
	world = World.new()
	world.net = {"beacons": [_made(0, true, 52, false), _made(1, false, 59, true)]}
	signals = Signals.new()
	add_child(signals)
	signals.setup({"signals": []}, 3000.0)
	var all := Beacons.new()
	add_child(all)
	all.setup(world, signals)
	all.refresh()
	check(all.views.size() == 2, "both are drawn")
	for v: BeaconView in all.views.values():
		v.complete()
		check(v.head_at.size() == 4 and v.hangers.size() == 1, "four heads under one hanger")
		var parts := v.find_children("*", "MeshInstance3D", true, false)
		var tris := 0
		var surfaces := 0
		for mi: MeshInstance3D in parts:
			surfaces += mi.mesh.get_surface_count()
			for i in mi.mesh.get_surface_count():
				var a := mi.mesh.surface_get_arrays(i)
				tris += (a[Mesh.ARRAY_INDEX].size() if a[Mesh.ARRAY_INDEX] else a[Mesh.ARRAY_VERTEX].size()) / 3
		print("flasher %d: %d meshes, %d surfaces, %d triangles" % [v.b.id, parts.size(), surfaces, tris])
		check(tris < 16000 and surfaces < 16, "a flasher stays cheap to draw")
		# What hangs on a wire swings, what sits under an arm does not.
		var loose := v.hangers[0].find_children("*", "MeshInstance3D", true, false).filter(func(m: MeshInstance3D) -> bool: return m.is_in_group(Wind.GROUP) and m.get_instance_shader_parameter(&"hang") != null and m.get_instance_shader_parameter(&"hang").z > 0.0)
		check(loose.size() == (v.hangers[0].find_children("*", "MeshInstance3D", true, false).size() if v.b.d.has("wire") else 0), "the wind moves %d meshes of a flasher %s" % [loose.size(), "on a wire" if v.b.d.has("wire") else "under an arm"])
		check(loose.is_empty() or loose[0].get_meta(Wind.GROUP) == PackedVector3Array(v.head_at), "and knows where somebody would work on it")
	await _flash(all, 1.0, 10.0)
	# With bulbs in all of them, the first one near by and the second far away.
	for v: BeaconView in all.views.values():
		v._kind.fill(LampKind.pack(LampKind.BULB, 0, 0, 0.5))
	GameState.quality = 2
	await _flash(all, 1.0, 10.0)
	await _flash(all, 4.0, 5.0)
	await _calm(all)
	await _dark(all)
	_faults(all)
	world.free()
	_maps()
	print("%d checks, %d failed" % [checks, fails])
	get_tree().quit(1 if fails > 0 else 0)


## A junction of two streets, all of whose approaches stop or two of them.
static func _made(id: int, allway: bool, rate: int, arm: bool) -> Dictionary:
	var x := id * 200.0
	var faces := []
	var approaches := []
	for i in 4:
		var h := Vector2.UP.rotated(i * PI / 2.0)
		var red: bool = allway or i % 2 == 1
		approaches.append({"leg": i, "bound": "", "street": "", "heading": [h.x, h.y], "stop": [x - h.x * 9.0, 0, -h.y * 9.0], "mph": 30, "stops": red, "lanes": [{"o": 1.7}]})
		faces.append({"leg": i, "c": "R" if red else "Y", "circuit": 1 if red else 0, "size": 12})
	var d := {"id": id, "node": id, "name": "Test", "p": [x, 0, 0], "allway": allway, "era": 0.3, "rate": rate, "lit": 0.5, "approaches": approaches, "cabinet": {"pole": 0, "f": [0, 1]}}
	if arm:
		d.poles = [{"kind": "mast", "p": [x - 10, 0, 0], "h": 6.8, "arms": [{"dir": [1, 0], "len": 10.2, "y": 6.2}]}]
	else:
		d.poles = [{"kind": "strain", "p": [x - 10, 0, 10], "h": 7.0, "wood": true, "arms": []}, {"kind": "strain", "p": [x + 10, 0, -10], "h": 7.0, "wood": false, "arms": []}]
		d.wire = {"a": [x - 10, 6.6, 10], "b": [x + 10, 6.6, -10], "sag": 0.8}
	d.hangers = [{"on": [x, 5.8, 0], "drop": 0.7, "faces": faces}]
	return d


## Counts how often each lamp comes on and goes out, for some seconds of the clock on the wall.
func _flash(all: Beacons, speed: float, seconds: float) -> void:
	Engine.time_scale = speed
	await get_tree().process_frame
	var ups := {}
	var downs := {}
	var was := {}
	var lit := {}
	var half := {}
	var frames := 0
	var clock := signals.clock + signals.since()
	var wall := Time.get_ticks_msec()
	while Time.get_ticks_msec() - wall < seconds * 1000.0:
		await get_tree().process_frame
		frames += 1
		for v: BeaconView in all.views.values():
			for i in v.b.lamps.size():
				var k := Vector2i(v.b.id, i)
				var now := v._glow[i] > 0.5
				if was.has(k) and now != was[k]:
					var into: Dictionary = ups if now else downs
					into[k] = into.get(k, 0) + 1
				was[k] = now
				lit[k] = lit.get(k, 0) + int(now)
				half[v.b.n] = half.get(v.b.n, 0) + int(v._glow[i] > 0.0 and v._glow[i] < 1.0)
	var passed := signals.clock + signals.since() - clock
	var real := (Time.get_ticks_msec() - wall) / 1000.0
	Engine.time_scale = 1.0
	check(absf(passed - real * speed) < 0.12 * real * speed + 0.3, "at %d times the speed the clock went on %.1f s in %.1f" % [speed, passed, real])
	check(half.get(1, 0) == 0, "far away a lamp is lit or dark, and never in between")
	if speed == 1.0 and int(all.views[Beacon.FIRST]._kind[0]) % 8 == LampKind.BULB:
		check(half.get(0, 0) > 0, "near by a bulb is seen to warm up and to fade")
	for v: BeaconView in all.views.values():
		for i in v.b.lamps.size():
			var k := Vector2i(v.b.id, i)
			var want: float = passed * float(v.b.d.rate) / 60.0
			print("  %d times as fast, flasher %d lamp %d: on %d times and out %d times in %.1f s, %.1f meant, lit for %.2f of it" % [speed, v.b.id, i, ups.get(k, 0), downs.get(k, 0), passed, want, float(lit[k]) / frames])
			check(absf(ups.get(k, 0) - want) <= 1.0 and absf(downs.get(k, 0) - want) <= 1.0, "lamp %d of flasher %d goes on %d times and out %d times, %.1f are meant" % [i, v.b.id, ups.get(k, 0), downs.get(k, 0), want])
			check(absf(float(lit[k]) / frames - 0.5) < 0.12, "and is lit for half of the time")


## With less flashing asked for they swell and fade, and never go out.
func _calm(all: Beacons) -> void:
	GameState.reduce_flashing = true
	var least := 1.0
	var step := 0.0
	var before := -1.0
	for i in 90:
		all.held = i / 60.0
		await get_tree().process_frame
		var g: float = all.views[Beacon.FIRST]._glow[0]
		least = minf(least, g)
		step = maxf(step, absf(g - before)) if before >= 0.0 else 0.0
		before = g
	check(least > 0.2 and step < 0.1, "with less flashing it only swells and fades, %.2f at least and %.2f from one picture to the next" % [least, step])
	GameState.reduce_flashing = false
	all.held = -1.0


func _dark(all: Beacons) -> void:
	GameState.outages = [Vector4(0, 0, 90, 1)]
	all.refresh()
	for i in 40:
		await get_tree().process_frame            # a bulb takes a moment
	var most := 0.0
	var other := 0.0
	var from := Time.get_ticks_msec()
	while Time.get_ticks_msec() - from < 2600:
		await get_tree().process_frame
		for i in 4:
			most = maxf(most, all.views[Beacon.FIRST]._glow[i])
			other = maxf(other, all.views[Beacon.FIRST + 1]._glow[i])
	check(most == 0.0, "without power none of its lamps lights up")
	check(other > 0.9, "and the next one, which has power, goes on flashing")
	GameState.outages = []
	all.refresh()
	from = Time.get_ticks_msec()
	most = 0.0
	while Time.get_ticks_msec() - from < 1600:
		await get_tree().process_frame
		most = maxf(most, all.views[Beacon.FIRST]._glow[0])
	check(most > 0.9, "with the power back it flashes again")


## What can go wrong with one, how it is told to others, and that nothing else is let in.
func _faults(all: Beacons) -> void:
	var b := all.list[1]
	var v: BeaconView = all.views[b.id]
	var table := Ledger.new()
	table.table.callv(all.table())
	check(b.circuits() == [0, 1] and all.list[0].circuits() == [1], "both circuits are used where one street does not stop")
	var lit := func(c: int) -> Array: return [0.1, 0.6].map(func(t: float) -> bool: return b.on(c, t))
	check(lit.call(0) == [true, false] and lit.call(1) == [false, true], "two circuits in turn")
	for q: Array in [[{"stuck1": true}, [true, true], [false, true]], [{"stuck2": true}, [true, false], [true, true]], [{"1": true}, [false, false], [false, true]], [{"1": true, "2": true}, [false, false], [false, false]]]:
		all.put(b, {"flasher": {"in": true, "bad": q[0]}})
		check(lit.call(0) == q[1] and lit.call(1) == q[2], "a flasher with %s" % [q[0]])
		check(not b.fine() and table.changes().size() == 1, "is told to the others once")
		b.powered = false
		check(not b.on(0, 0.1) and not b.on(1, 0.6), "and without power even that is dark")
		b.powered = true
	all.change(b, "flasher", {"in": false, "bad": {}})
	check(lit.call(0) == [false, false] and lit.call(1) == [false, false] and not b.fine(), "nothing lights up with the flasher pulled out")
	all.change(b, "flasher", {"in": true, "bad": {}})
	check(b.state.is_empty() and b.fine(), "with a good one it is as it was hung")
	var straight: Vector3 = v.head_at[0]
	all.change(b, "turned", {0: 0.75})
	check(v.head_at[0].distance_to(straight) > 0.2 and (v.uses["head:0"] as Usable).global_position.distance_to(v.head_at[0] + v.hangers[0].basis * (b.lamps[0].way as Vector3) * 0.09) < 0.01, "a turned head is somewhere else, and so is what one points at")
	check(not b.d.has("wire") or v.hangers[0].get_child(0).get_meta(Wind.GROUP) == PackedVector3Array(v.head_at), "and it is held still there too")
	all.change(b, "turned", {})
	check(v.head_at[0].distance_to(straight) < 0.001 and b.state.is_empty(), "and back")
	for bad: String in ["dead", "out"]:
		all.change(b, "lamps", {1: bad})
		check(not b.lit(1, 0.1) and not b.lit(1, 0.6) and b.on(b.lamps[1].circuit, 0.6 if b.lamps[1].circuit == 1 else 0.1), "a lamp that is %s stays dark while its wire has power" % bad)
		check(b.lit(3, 0.6 if b.lamps[3].circuit == 1 else 0.1) and not b.fine(), "and the one beside it blinks")
	var whole := v._kind[1]
	all.change(b, "leds", {1: true})
	all.change(b, "lamps", {})
	check(b.kind(1) == LampKind.NEW and int(v._kind[1]) % 8 == LampKind.NEW and b.fine(), "a new one is an LED, and nothing is wrong with that: %s, %s before" % [v._kind[1], whole])
	all.put(b, {})
	all.change(b, "door", true)
	check(v.open and v.uses.has("flasher") and b.fine(), "the box is open, and nothing is wrong with it for that")
	var saved: Dictionary = JSON.to_native(JSON.parse_string(JSON.stringify(JSON.from_native({b.id: {"turned": {0: -0.75}, "flasher": {"in": true, "bad": {"stuck1": true}}}}))))
	check(b.fits(saved.get(b.id)), "it comes out of a file as it went in")
	var fits: Callable = all.table()[5]
	for bad: Array in [[b.id, {"turned": {7: 0.5}}], [b.id, {"turned": {0: INF}}], [b.id, {"flasher": {"in": true, "bad": {"smoke": true}}}], [b.id, {"flasher": true}], [b.id, {"cat": 1}], [b.id, {"lamps": {4: "dead"}}], [b.id, {"lamps": {0: "wet"}}], [b.id, {"leds": {-1: true}}], [b.id, 4], [Beacon.FIRST + 2, {}], [3, {}], ["a", {}]]:
		check(not fits.call(bad[0], bad[1]), "%s is not let in" % [bad])
	check(fits.call(b.id, null) and fits.call(b.id, {"door": true}), "what can be is let in")
	all.put(b, {})
	check(not v.open, "all of it can be put right at once")


## Every flasher of the maps that are here: a face for each approach, never yellow where all stop, and a flash as the Manual has it.
func _maps() -> void:
	for m: Dictionary in Maps.all():
		var net: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(str(m.dir).path_join("world.json")))
		var n := 0
		for d: Dictionary in net.get("beacons", []):
			var b := Beacon.new(d)
			n += 1
			for ap: Dictionary in d.approaches:
				var mine := b.lamps.filter(func(l: Dictionary) -> bool: return l.leg == int(ap.leg))
				check(not mine.is_empty() and mine.all(func(l: Dictionary) -> bool: return l.red == ap.stops), "%s, %s: red where there is a STOP sign and yellow where there is none" % [d.name, ap.bound])
				check(net.nodes[int(d.node)].legs[int(ap.leg)].stops == ap.stops, "%s: as the junction has it" % d.name)
			var ups := 0
			var lit := 0
			for i in 6000:
				var on := b.on(1, b.beat(i * 0.01))
				ups += int(on and not b.on(1, b.beat((i - 1) * 0.01)))
				lit += int(on)
			check(ups >= 50 and ups <= 60 and lit >= 2950 and lit <= 4050, "%s: %d flashes a minute, lit for %.2f" % [d.name, ups, lit / 6000.0])
		print("%s: %d flashers" % [m.id, n])
