class_name Railway
extends Node3D
## The railroad: trains on the line, and the lights, bells and gates where a street crosses it. A crossing
## tells the signal beside it that a train is coming a little before its own lights begin, so that the
## queue has gone from the track by the time the gates are down.

const WARN := 30.0                  # seconds of lights and bells before the train
const ADVANCE := 8.0                # seconds before those that the signal is told
const GATE_WAIT := 4.0              # seconds of lights before the gates move
const HALF := 1.7                   # half the width a train takes up
const STOP := 7.7                   # the stop line, from the middle of the track
const CLEAR := 4.2                  # past this a car's tail is off the track
const REACH := 1300.0

var traffic: Traffic
var signals: Signals
var game: Game
var name_ := ""
var pts := PackedVector3Array()
var cum := PackedFloat32Array()
var crossings: Array[Dictionary] = []
var trains: Array[Dictionary] = []
var hits := 0                       # cars struck, for the tests
var _due := 90.0
var _rng := RandomNumberGenerator.new()
static var _meshes := {}


func setup(net: Dictionary, t: Traffic, s: Signals) -> void:
	traffic = t
	signals = s
	_rng.randomize()
	for q: Dictionary in net.get("spurs", []):
		_spur(q)
	if not net.get("rail"):
		return
	name_ = net.rail.name
	var p: Array = net.rail.pts
	for i in p.size() / 3:
		pts.append(Vector3(p[i * 3], p[i * 3 + 1], p[i * 3 + 2]))
		cum.append(0.0 if i == 0 else cum[i - 1] + pts[i].distance_to(pts[i - 1]))
	for i in net.rail.crossings.size():
		var d: Dictionary = net.rail.crossings[i]
		var at := Vector3(d.p[0], d.p[1], d.p[2])
		var x := {"i": i, "at": at, "dir": Vector3(d.d[0], 0, d.d[1]), "street": d.street, "s": _s_of(at), "on": false, "closed": false, "called": false, "idle": false, "hits": 0, "t": 0.0, "up": 1.0, "arms": [], "a": _lamp(), "b": _lamp(), "steady": _lamp(), "site": null}
		for q in signals.sites:
			if not q.rail.is_empty() and q.rail.x == i:
				x.site = q
		crossings.append(x)
		traffic.rails[int(d.e)] = x
		_gear(x, d)
		_signs(d)


func _s_of(at: Vector3) -> float:
	var best := 1e9
	var s := 0.0
	for i in pts.size() - 1:
		var p := Geometry3D.get_closest_point_to_segment(at, pts[i], pts[i + 1])
		if p.distance_to(at) < best:
			best = p.distance_to(at)
			s = cum[i] + p.distance_to(pts[i])
	return s


## A spur to a wharf or a mill. No train comes there while anybody looks: the cars that were left on it stand still,
## and the signs that a map has ahead of its crossings go up like all the others.
func _spur(q: Dictionary) -> void:
	var line := PackedVector3Array()
	var far := PackedFloat32Array()
	for i in q.pts.size() / 3:
		line.append(Vector3(q.pts[i * 3], q.pts[i * 3 + 1], q.pts[i * 3 + 2]))
		far.append(0.0 if i == 0 else far[i - 1] + line[i].distance_to(line[i - 1]))
	for d: Dictionary in q.crossings:
		_signs(d)
	for row: Array in q.get("cars", []):
		var s: float = row[0]
		for i in range(1, row.size()):
			var kind: String = row[i]
			var long: float = STOCK[kind]
			var a: Vector3 = Traffic.along(line, far, s + long * 0.84)[0]
			var b: Vector3 = Traffic.along(line, far, s + long * 0.16)[0]
			s += long + 0.9
			var n := MeshInstance3D.new()
			n.mesh = _mesh(kind, i % 4)
			n.visibility_range_end = 900.0
			if kind == "flat":
				_load(n, int(row[0]) + i)
			n.transform = Transform3D(Basis.looking_at(a - b, Vector3.UP), (a + b) * 0.5)
			add_child(n)
			var body := StaticBody3D.new()
			body.collision_layer = 2
			var cs := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = Vector3(3.0, 3.6, long)
			cs.shape = box
			cs.position.y = 2.2
			body.add_child(cs)
			n.add_child(body)


# ---------------------------------------------------------------- trains

const STOCK := {"engine": 20.0, "boxcar": 17.4, "hopper": 16.2, "tank": 17.0, "flat": 18.6, "coach": 25.9}

func _process(delta: float) -> void:
	if crossings.is_empty():
		return
	_run(delta)
	_due -= delta
	if _due < 0.0 and not traffic.led and trains.is_empty() and game != null and game.started and not GameState.automated:
		var busy: bool = str(game.jobs.active.get("kind", "")).begins_with("rail")
		_due = _rng.randf_range(70.0, 110.0) if busy else _rng.randf_range(260.0, 620.0)
		var here: Vector3 = traffic.foci.any(traffic.focus, traffic.facing, _rng.randf())[0]
		var near := _nearest(here)
		if near.at.distance_to(here) < 900.0:
			send(near.i, "", _rng.randf_range(WARN + ADVANCE + 6.0, WARN + ADVANCE + 20.0))


func _nearest(p: Vector3) -> Dictionary:
	var best := crossings[0]
	for x in crossings:
		if x.at.distance_to(p) < best.at.distance_to(p):
			best = x
	return best


## A train that will be at a crossing in `secs`.
func send(i: int, kind := "", secs := 44.0, way := 0, made := 0) -> Dictionary:
	# The same number makes the same train, on another player's computer too.
	if made == 0:
		made = _rng.randi() % 1000000 + 1
	var after := _rng.randi()
	_rng.seed = made
	# Drawn even where they are given, or the cars that follow would be others.
	var some := "freight" if _rng.randf() < 0.55 else "passenger"
	var either := 1 if _rng.randf() < 0.5 else -1
	if kind == "":
		kind = some
	if way == 0:
		way = either
	var cars := []
	if kind == "freight":
		cars = ["engine", "engine"]
		for k in _rng.randi_range(12, 20):
			cars.append(["boxcar", "boxcar", "hopper", "hopper", "tank", "flat"][_rng.randi() % 6])
	else:
		cars = ["engine", "coach", "coach", "coach", "coach", "coach"]
	var t := {"kind": kind, "way": way, "v": 15.6 if kind == "freight" else 22.0, "cars": [], "length": 0.0, "blown": false, "call": [i, kind, secs, way, made]}
	t.s = crossings[i].s - way * t.v * secs
	for k: String in cars:
		var n := Node3D.new()
		var mi := MeshInstance3D.new()
		mi.mesh = _mesh(k, _rng.randi() % 4)
		n.add_child(mi)
		if k == "flat":
			_load(n, made + t.cars.size())
		var b := AnimatableBody3D.new()
		b.sync_to_physics = false
		b.collision_layer = 2
		b.collision_mask = 0
		var cs := CollisionShape3D.new()
		var bx := BoxShape3D.new()
		bx.size = Vector3(3.0, 3.6, STOCK[k] - 0.4)
		cs.shape = bx
		cs.position.y = 2.2
		b.add_child(cs)
		n.add_child(b)
		add_child(n)
		t.cars.append([n, t.length + STOCK[k] * 0.5, STOCK[k]])
		t.length += STOCK[k] + 0.9
	var head: Node3D = t.cars[0][0]
	var beam := SpotLight3D.new()
	beam.position = Vector3(0, 3.6, -STOCK.engine * 0.5 - 0.1)
	beam.spot_range = 150.0
	beam.spot_angle = 16.0
	beam.light_energy = 14.0
	head.add_child(beam)
	t.beam = beam
	t.horn = _player(head, Sounds.train_horn(), 900.0, 26.0)
	t.engine = _player(head, Motor.turning("m_truck_idle"), 320.0, 9.0)
	t.engine.pitch_scale = 0.7
	t.engine.play()
	t.roll = _player(t.cars[t.cars.size() / 2][0], Sounds.rolling(), 260.0, 9.0)
	t.roll.pitch_scale = 0.32
	t.roll.play()
	_rng.seed = after
	trains.append(t)
	_place(t)
	Party.train(t)
	return t


func _player(at: Node3D, what: AudioStream, far: float, size: float) -> AudioStreamPlayer3D:
	var a := AudioStreamPlayer3D.new()
	a.stream = what
	a.max_distance = far
	a.unit_size = size
	at.add_child(a)
	return a


## No trains and every gate up, for a jump across the map.
func clear() -> void:
	for t in trains:
		_drop(t)
	trains.clear()
	for x in crossings:
		x.up = 1.0
	_run(0.0)


func _drop(t: Dictionary) -> void:
	for c: Array in t.cars:
		c[0].queue_free()


func _place(t: Dictionary) -> void:
	for c: Array in t.cars:
		var mid: float = t.s - t.way * c[1]
		var a: Vector3 = Traffic.along(pts, cum, mid + t.way * c[2] * 0.34)[0]
		var b: Vector3 = Traffic.along(pts, cum, mid - t.way * c[2] * 0.34)[0]
		# A car that has yet to come on to the line, or has left it, waits out of sight.
		var here := mid >= 0.0 and mid <= cum[-1]
		if c[0].visible != here:
			c[0].visible = here
			c[0].position = Vector3(0, -600.0, 0)
		if here and a.distance_to(b) > 0.1:
			c[0].global_transform = Transform3D(Basis.looking_at(a - b, Vector3.UP), (a + b) * 0.5)


## Whether the tail of a train is far from everybody and going farther.
func _passed(tail: Vector3, way: Vector3) -> bool:
	if tail.distance_to(traffic.focus) <= REACH or (tail - traffic.focus).dot(way) <= 0.0:
		return false
	return traffic.foci.list.all(func(o: Foci.Other) -> bool: return tail.distance_to(o.at) > REACH and (tail - o.at).dot(way) > 0.0)


func _run(delta: float) -> void:
	for t: Dictionary in trains.duplicate():
		t.s += t.way * t.v * delta
		var tail: float = t.s - t.way * t.length
		# Off the end of the line. One that has yet to come on at the other end is not.
		var end: bool = t.s < 0.0 if t.way < 0 else t.s > cum[-1]
		var there: Vector3 = Traffic.along(pts, cum, tail)[0]
		var here: Vector3 = Traffic.along(pts, cum, t.s)[0]
		if end or _passed(there, here - there):
			_drop(t)
			trains.erase(t)
			continue
		_place(t)
		if not traffic.led:
			_strike(t)
		# Every player's own computer looks after them and their truck.
		_out_of_the_way(t)
	for x in crossings:
		_crossing(x, delta)
	for t in trains:
		var sound := false
		for x in crossings:
			var left: float = (x.s - t.s) * t.way / t.v
			# Two long, one short, one long, held until the engine is on the crossing.
			sound = sound or left < 18.0 and left > 14.5 or left < 13.3 and left > 10.0 or left < 8.8 and left > 7.8 or left < 6.8 and left > -0.3
		if sound != t.horn.playing:
			if sound:
				t.horn.play()
			else:
				t.horn.stop()


## Seconds until a train is on a crossing: under zero while it is there, or a great many.
func due(x: Dictionary) -> float:
	var least := 9999.0
	for t in trains:
		var far: float = (x.s - t.s) * t.way
		if far + t.length > -8.0:
			least = minf(least, far / t.v)
	return least


func _crossing(x: Dictionary, delta: float) -> void:
	# Nothing coming, and it has been put to rest already.
	if trains.is_empty() and x.idle:
		return
	var left := due(x)
	x.called = left <= WARN + ADVANCE
	x.on = left <= WARN
	if x.site != null:
		x.site.rail.call = x.called
	if x.get("failed", false):
		# No current at the crossing: the train comes, and neither the lights nor the gates know it.
		x.on = false
	x.t = x.t + delta if x.on else 0.0
	x.up = move_toward(x.up, 0.0 if x.on and x.t > GATE_WAIT else 1.0, delta / 8.0)
	x.closed = x.on or x.up < 0.98
	for a: Array in x.arms:
		a[0].rotation.z = -deg_to_rad(87.0) * smoothstep(0.0, 1.0, x.up)
	var beat := fmod(Time.get_ticks_msec() / 1000.0, 1.2) < 0.6
	for q: Array in [[x.a, x.closed and beat], [x.b, x.closed and not beat], [x.steady, x.closed]]:
		# As bright as a signal, and no whiter: lens.gdshader says why.
		q[0].emission_energy_multiplier = lerpf(1.0, 0.55, GameState.night) if q[1] else 0.0
		q[0].albedo_color = Color(0.30, 0.01, 0.008) if q[1] else Color(0.10, 0.008, 0.007)
	x.idle = not x.closed and x.up == 1.0
	if x.closed != x.bell.playing:
		if x.closed:
			x.bell.play()
		else:
			x.bell.stop()


# ---------------------------------------------------------------- what is in the way

func _strike(t: Dictionary) -> void:
	for x in crossings:
		var far: float = (x.s - t.s) * t.way
		if far > 0.5 or far + t.length < 0.0:
			continue
		for c in traffic.cars.duplicate():
			if not c.link.is_empty() or c.pos.distance_squared_to(x.at) > 900.0:
				continue
			var l := traffic.lane(c.lane)
			if l.rail.is_empty() or not is_same(l.rail.x, x):
				continue
			if c.s > l.rail.at - HALF and c.s - c.length < l.rail.at + HALF:
				hits += 1
				x.hits += 1
				if game != null:
					game.crashes.train(c, x.site, Traffic.along(pts, cum, t.s)[1] * t.way * t.v)
				else:
					print("    struck: %s lane %d dir %s s %.1f track %.1f of %.1f, v %.1f, stopped %.0f s, want %s, queue ahead %s" % [c.kind, c.lane, traffic.net.lanes[c.lane].dir, c.s, l.rail.at, l.length, c.v, c.stopped, l.next[c.want].mv if c.want >= 0 else "-", l.cars.slice(0, l.cars.find(c)).map(func(q: Traffic.Car) -> String: return "%s %.0f v%.0f st%.0f %s" % [q.kind, q.s, q.v, q.stopped, l.next[q.want].mv])])
					traffic.pull(c)


## The person and the truck are got out of the way: nobody dies in this game.
func _out_of_the_way(t: Dictionary) -> void:
	if game == null or not game.started:
		return
	var pl := game.player
	for c: Array in t.cars.slice(0, 2):
		var n: Node3D = c[0]
		if pl.truck == null and pl.perch.is_empty():
			var q := n.to_local(pl.global_position)
			if absf(q.x) < 2.0 and q.z < 0.0 and q.z > -c[2] * 0.5 - t.v * 0.35 - 1.0 and absf(q.y) < 4.0:
				var side := n.global_basis.x * (3.6 if q.x >= 0.0 else -3.6)
				if pl.bike:
					pl.bike.global_position += side - n.global_basis.x * q.x
					pl.bike.speed = 0.0
				pl.global_position += side - n.global_basis.x * q.x
				GameState.toast.emit("You jumped clear of a train. Stay off the track.", "danger")
				GameState.deed.emit("track", null, null)
		var k := n.to_local(game.truck.global_position)
		if absf(k.x) < 3.6 and k.z < 0.0 and k.z > -c[2] * 0.5 - t.v * 0.5 - 3.0 and absf(k.y) < 4.0:
			var h := -game.truck.global_basis.z
			var x := _nearest(game.truck.global_position)
			var out: Vector3 = x.dir * (1.0 if (game.truck.global_position - x.at).dot(x.dir) >= 0.0 else -1.0)
			var at := game.truck.global_position + out * 9.0
			at.y = game.main.world.ground(at, at.y, at.y + 3.0)
			game.truck.speed = 0.0
			game.truck.put(at, h)
			GameState.toast.emit("The truck was on the track. You got it off with a second to spare.", "danger")
			GameState.deed.emit("track", null, null)


# ---------------------------------------------------------------- the crossing's own things

func _lamp() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.10, 0.008, 0.007)
	m.emission_enabled = true
	m.emission = Hardware.RED
	m.emission_energy_multiplier = 0.0
	m.roughness = 0.45
	m.metallic_specular = 0.25
	return m


func _lens(parent: Node3D, m: Material, at: Vector3, r: float, thick := 0.03) -> void:
	var mi := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = thick
	c.radial_segments = 20
	c.rings = 1
	mi.mesh = c
	mi.material_override = m
	mi.position = at
	mi.rotation.x = PI / 2.0
	mi.visibility_range_end = 700.0
	parent.add_child(mi)


## Two red lights side by side on black discs. They face +Z, and -Z too with `both`.
func _pair(n: Node3D, kit: Dictionary, x: Dictionary, at: Vector3, both: bool) -> void:
	Hardware.tube(kit, "black", [at + Vector3(-0.38, 0, 0), at + Vector3(0.38, 0, 0)], [0.025, 0.025], 8)
	for s: float in [-1.0, 1.0]:
		for f: float in ([1.0, -1.0] if both else [1.0]):
			var c := at + Vector3(s * 0.38, 0, f * 0.16)
			Hardware.tube(kit, "black", [c - Vector3(0, 0, f * 0.14), c], [0.12, 0.17], 16)
			Hardware.tube(kit, "black", [c, c + Vector3(0, 0, f * 0.012)], [0.305, 0.305], 24)
			_lens(n, x.a if s * f > 0.0 else x.b, c + Vector3(0, 0, f * 0.02), 0.15)
			# The hood over the light.
			for k in 5:
				var a := deg_to_rad(20.0 + k * 35.0)
				Hardware.box(kit, "black", Transform3D(Basis(Vector3(0, 0, 1), a - PI / 2.0), c + Vector3(cos(a), sin(a), 0) * 0.165 + Vector3(0, 0, f * 0.10)), Vector3(0.056, 0.004, 0.09))


func _gear(x: Dictionary, d: Dictionary) -> void:
	var dir: Vector3 = x.dir
	for way: float in [1.0, -1.0]:
		var h := dir * way
		var right := Vector3(-h.z, 0, h.x)
		var half: float = d.hr if way > 0.0 else d.hl
		var n := Node3D.new()
		n.transform = Transform3D(Basis.looking_at(h, Vector3.UP), x.at - h * 5.3 + right * (half + 0.95) + Vector3(0, 0.13, 0))
		add_child(n)
		var kit := {}
		var wide := int(d.n) > 1
		Hardware.box(kit, "concrete", Transform3D(Basis.IDENTITY, Vector3(0, -0.15, 0)), Vector3(0.42, 0.22, 0.42))
		Hardware.tube(kit, "galv", [Vector3(0, 0.05, 0), Vector3(0, 4.0, 0)], [0.064, 0.064], 14)
		_pair(n, kit, x, Vector3(0, 2.75, 0), true)
		# The gate: its machine, the arm and the weights that balance it.
		Hardware.box(kit, "alu", Transform3D(Basis.IDENTITY, Vector3(0, 0.95, -0.30)), Vector3(0.20, 0.34, 0.17))
		var arm := Node3D.new()
		arm.position = Vector3(0, 1.10, 0.0 - 0.52)
		n.add_child(arm)
		var ak := {}
		var long := half + 0.95 - 0.35
		Hardware.box(ak, "galv", Transform3D(Basis.IDENTITY, Vector3(0.35, 0, 0)), Vector3(0.45, 0.035, 0.02))
		Hardware.box(ak, "galv", Transform3D(Basis.IDENTITY, Vector3(0.80, 0, 0)), Vector3(0.14, 0.20, 0.07))
		var k := 0
		var u := 0.1
		while u < long:
			var w := minf(0.41, long - u)
			Hardware.box(ak, "red" if k % 2 == 0 else "white", Transform3D(Basis.IDENTITY, Vector3(-u - w * 0.5, 0, 0)), Vector3(w * 0.5, lerpf(0.055, 0.035, u / long), 0.018))
			u += w
			k += 1
		for q: Array in [[long - 0.1, x.steady], [long * 0.62, x.a], [long * 0.32, x.b]]:
			Hardware.box(ak, "black", Transform3D(Basis.IDENTITY, Vector3(-q[0], 0.10, 0)), Vector3(0.055, 0.055, 0.03))
			for f: float in [1.0, -1.0]:
				_lens(arm, q[1], Vector3(-q[0], 0.10, f * 0.035), 0.048, 0.02)
		var am := MeshInstance3D.new()
		am.mesh = Hardware.commit(ak)
		arm.add_child(am)
		x.arms.append([arm])
		if wide:
			# Lights over the lanes too, where a truck in the next lane would hide those at the side.
			var px := 0.75
			Hardware.tube(kit, "galv", [Vector3(px, -0.1, 0.1), Vector3(px, 6.5, 0.1)], [0.15, 0.13], 16)
			var out := half - 1.2
			for y: float in [6.35, 5.85]:
				Hardware.tube(kit, "galv", [Vector3(px, y, 0.1), Vector3(-out, y, 0.1)], [0.055, 0.045], 10)
			for i in 8:
				var a := lerpf(px, -out, i / 8.0)
				var b := lerpf(px, -out, (i + 1) / 8.0)
				Hardware.tube(kit, "galv", [Vector3(a, 5.85 if i % 2 == 0 else 6.35, 0.1), Vector3(b, 6.35 if i % 2 == 0 else 5.85, 0.1)], [0.022, 0.022], 6)
			for q: float in [out * 0.52, out - 0.45]:
				_pair(n, kit, x, Vector3(-q, 6.1, 0.24), false)
		var mi := MeshInstance3D.new()
		mi.mesh = Hardware.commit(kit)
		mi.visibility_range_end = 700.0
		n.add_child(mi)
		_crossbuck(n, Vector3(0, 3.55, 0.09))
		var no := Node3D.new()
		# On a post of its own past the track, with its bottom 7 ft up: under the lights it would hang too low.
		no.position = Vector3(0, 2.53, 0.05)
		_post(x.at + h * 6.6 + right * (half + 1.0) + Vector3(0, 0.13, 0), h).add_child(no)
		SignArt.plate(no, 0.61, 0.76, Color(0.93, 0.93, 0.91), Color(0.03, 0.03, 0.03))
		for i in 4:
			SignArt.text(no, ["DO NOT", "STOP", "ON", "TRACKS"][i], 0.105, Color(0.03, 0.03, 0.03), Vector3(0, 0.25 - i * 0.165, 0.005), 0.5)
		var blue := Node3D.new()
		blue.position = Vector3(0, 1.38, 0.09)
		n.add_child(blue)
		SignArt.plate(blue, 0.38, 0.23, Color(0.0, 0.12, 0.42), Color(0.9, 0.9, 0.9))
		for i in 3:
			SignArt.text(blue, ["REPORT EMERGENCY", "1-800-555-0144", "X-ING 052 %d%s" % [781 + x.i, "GLKR"[x.i % 4]]][i], 0.034, Color(0.95, 0.95, 0.95), Vector3(0, 0.065 - i * 0.065, 0.005), 0.34)
		var body := StaticBody3D.new()
		body.collision_layer = 2
		var cs := CollisionShape3D.new()
		var cy := CylinderShape3D.new()
		cy.radius = 0.3
		cy.height = 4.0
		cs.shape = cy
		cs.position.y = 2.0
		body.add_child(cs)
		n.add_child(body)
		if way > 0.0:
			x.bell = _player(n, Sounds.bell(), 220.0, 6.0)
			x.bell.position.y = 4.0
	# The steel house with the railroad's own relays and batteries.
	var r := Vector3(-dir.z, 0, dir.x)
	var hut := Node3D.new()
	hut.transform = Transform3D(Basis.looking_at(-dir, Vector3.UP), x.at + dir * 5.6 + r * (float(d.hr) + float(d.verge) + float(d.walk) + 3.6))
	add_child(hut)
	var hk := {}
	Hardware.box(hk, "concrete", Transform3D(Basis.IDENTITY, Vector3(0, -0.4, 0)), Vector3(1.4, 0.55, 1.1))
	Hardware.box(hk, "alu", Transform3D(Basis.IDENTITY, Vector3(0, 1.35, 0)), Vector3(1.22, 1.2, 0.92))
	Hardware.box(hk, "alu", Transform3D(Basis.IDENTITY, Vector3(0, 2.6, 0)), Vector3(1.32, 0.06, 1.02))
	Hardware.box(hk, "bare", Transform3D(Basis.IDENTITY, Vector3(0.45, 1.25, -0.93)), Vector3(0.42, 1.0, 0.02))
	Hardware.box(hk, "dull", Transform3D(Basis.IDENTITY, Vector3(0.15, 1.25, -0.96)), Vector3(0.02, 0.09, 0.02))
	Hardware.box(hk, "dull", Transform3D(Basis.IDENTITY, Vector3(-0.5, 2.0, -0.93)), Vector3(0.25, 0.14, 0.01))
	var hm := MeshInstance3D.new()
	hm.mesh = Hardware.commit(hk)
	hm.visibility_range_end = 500.0
	hut.add_child(hm)
	var hb := StaticBody3D.new()
	hb.collision_layer = 2
	var hs := CollisionShape3D.new()
	var hx := BoxShape3D.new()
	hx.size = Vector3(2.5, 2.8, 1.9)
	hs.shape = hx
	hs.position.y = 1.3
	hb.add_child(hs)
	hut.add_child(hb)


## The crossbuck: one blade over the other.
func _crossbuck(n: Node3D, at: Vector3) -> void:
	for q: Array in [[-PI / 4.0, 0.0, "RAIL      ROAD"], [PI / 4.0, 0.012, "CROSSING"]]:
		var b := Node3D.new()
		b.position = at + Vector3(0, 0, q[1])
		b.rotation.z = q[0]
		n.add_child(b)
		SignArt.plate(b, 1.22, 0.23, Color(0.93, 0.93, 0.91), Color(0.03, 0.03, 0.03), 0.0, true)
		SignArt.text(b, q[2], 0.13, Color(0.03, 0.03, 0.03), Vector3(0, 0, 0.005), 1.08)


## Warnings ahead, where the map's builder planned them: the round one on the street itself, and on a street
## close beside the track one that says the track is just round the corner.
func _signs(d: Dictionary) -> void:
	var ink := Color(0.03, 0.03, 0.03)
	var amber := Color(0.98, 0.74, 0.02)
	for q: Dictionary in d.get("signs", []):
		var h := Vector3(q.h[0], 0, q.h[1])
		var n := _post(Vector3(q.p[0], q.p[1], q.p[2]), h)
		var up := float(q.up)
		if q.k == "W10-1":
			_lens(n, SignArt.paint(ink), Vector3(0, up, 0.05), 0.457, 0.006)
			_lens(n, SignArt.paint(amber), Vector3(0, up, 0.053), 0.443, 0.006)
			for a: float in [PI / 4.0, -PI / 4.0]:
				var b := Node3D.new()
				b.position = Vector3(0, up, 0.058)
				b.rotation.z = a
				n.add_child(b)
				SignArt.plate(b, 0.86, 0.085, ink)
			for s: float in [-1.0, 1.0]:
				SignArt.text(n, "R", 0.20, ink, Vector3(s * 0.27, up, 0.064))
			continue
		var p := Node3D.new()
		p.position = Vector3(0, up, 0.05)
		n.add_child(p)
		var dia := Node3D.new()
		dia.rotation.z = PI / 4.0
		p.add_child(dia)
		SignArt.plate(dia, 0.914, 0.914, amber, ink)
		var to := float(q.to)
		_bar(p, 0.0, 0.0, 0.09, 0.79, ink)
		_bar(p, to * 0.19, 0.0, 0.36, 0.07, ink)
		_bar(p, to * 0.20, 0.0, 0.026, 0.41, ink)
		_bar(p, to * 0.28, 0.0, 0.026, 0.41, ink)
		for i in 4:
			_bar(p, to * 0.24, -0.156 + i * 0.104, 0.144, 0.022, ink)


func _bar(p: Node3D, x: float, y: float, w: float, h: float, c: Color) -> void:
	var n := Node3D.new()
	n.position = Vector3(x, y, 0.006)
	p.add_child(n)
	SignArt.plate(n, w, h, c)


func _post(at: Vector3, h: Vector3) -> Node3D:
	var n := Node3D.new()
	n.transform = Transform3D(Basis.looking_at(h, Vector3.UP), at)
	add_child(n)
	var kit := {}
	Hardware.box(kit, "galv", Transform3D(Basis.IDENTITY, Vector3(0, 1.5, 0)), Vector3(0.025, 1.7, 0.025))
	var mi := MeshInstance3D.new()
	mi.mesh = Hardware.commit(kit)
	mi.visibility_range_end = 260.0
	n.add_child(mi)
	return n


# ---------------------------------------------------------------- what runs on it

## What a flat car carries: a long container or two short ones. The same number loads it the same way on every computer.
static func _load(on: Node3D, number: int) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = number * 7919 + 13
	var short := r.randf() < 0.45
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = ContainerShape.of(ContainerShape.PLAIN)
	mm.instance_count = 2 if short else 1
	for i in mm.instance_count:
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, PI * (r.randi() % 2)), Vector3(0, 1.26, (i * 2 - 1) * 3.067 if short else 0.0)))
		mm.set_instance_color(i, Containers.some(r, Containers.SHORT if short else 0))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.visibility_range_end = 900.0
	on.add_child(mmi)


static func _mesh(kind: String, shade: int) -> ArrayMesh:
	var key := "%s%d" % [kind, shade if kind in ["boxcar", "hopper", "tank"] else 0]
	if _meshes.has(key):
		return _meshes[key]
	var kit := {}
	var l: float = STOCK[kind] * 0.5
	var steel := "col:3a3b3d"
	var paint: String = {"boxcar": ["col:6e3526", "col:2f5a3c", "col:a9742c", "col:31486b"], "hopper": ["col:8b8d8c", "col:5c5f61", "col:7a4a35", "col:8b8d8c"], "tank": ["col:1c1c1e", "col:d6d6d2", "col:1c1c1e", "col:54575a"]}.get(kind, ["", "", "", ""])[shade]
	# Two trucks of four wheels under everything.
	for z: float in [-l * 0.68, l * 0.68]:
		for a: float in [-0.95, 0.95]:
			for s: float in [-0.75, 0.75]:
				Vehicles.drum(kit, steel, Vector3(s, 0.45, z + a), 0.45, 0.12, false, -1.0, 18)
		for s: float in [-0.95, 0.95]:
			Vehicles.block(kit, "trim", Vector3(s - 0.08, 0.32, z - 1.5), Vector3(s + 0.08, 0.72, z + 1.5), 0.3, 0.3)
	Vehicles.block(kit, "trim", Vector3(-0.35, 0.75, -l - 0.3), Vector3(0.35, 1.0, l + 0.3))
	match kind:
		"engine":
			var blue := "col:12345c"
			var gold := "col:d8a02c"
			Vehicles.block(kit, "trim", Vector3(-1.5, 0.75, -l + 0.2), Vector3(1.5, 1.35, l - 0.2))
			Vehicles.block(kit, blue, Vector3(-1.52, 1.35, -l + 0.1), Vector3(1.52, 1.55, l - 0.1))
			Vehicles.block(kit, blue, Vector3(-0.85, 1.55, -l + 1.3), Vector3(0.85, 2.75, -l + 3.2), 0.25, 0.0, 0.05)
			Vehicles.block(kit, blue, Vector3(-1.5, 1.55, -l + 3.1), Vector3(1.5, 4.35, -l + 5.9), 0.12, 0.05, 0.16)
			for s: float in [-1.0, 1.0]:
				Vehicles.block(kit, "glass", Vector3(s * 0.72 - 0.5, 3.15, -l + 3.13), Vector3(s * 0.72 + 0.42, 3.85, -l + 3.3))
				Vehicles.block(kit, "glass", Vector3(s * 1.46 - 0.05, 3.1, -l + 3.7), Vector3(s * 1.46 + 0.05, 3.85, -l + 5.2))
				Vehicles.block(kit, gold, Vector3(s * 0.93 - 0.02, 2.2, -l + 6.1), Vector3(s * 0.93 + 0.02, 2.55, l - 1.5))
				Vehicles.block(kit, "head", Vector3(s * 0.62 - 0.13, 1.6, -l + 0.02), Vector3(s * 0.62 + 0.13, 1.86, -l + 0.2))
				for i in 9:
					Vehicles.block(kit, "steel", Vector3(s * 1.47 - 0.02, 1.55, -l + 6.2 + i * 1.45), Vector3(s * 1.47 + 0.02, 2.5, -l + 6.24 + i * 1.45))
				Vehicles.block(kit, "steel", Vector3(s * 1.47 - 0.02, 2.47, -l + 6.2), Vector3(s * 1.47 + 0.02, 2.51, l - 1.9))
			Vehicles.block(kit, blue, Vector3(-0.92, 1.55, -l + 5.9), Vector3(0.92, 4.05, l - 1.3), 0.0, 0.2, 0.14)
			Vehicles.block(kit, "trim", Vector3(-0.96, 2.9, l - 5.2), Vector3(0.96, 3.75, l - 1.7))
			for z: float in [-1.0, 3.0, 5.0]:
				Vehicles.drum(kit, "trim", Vector3(0, 4.12, z), 0.55, 0.2, true)
			Vehicles.block(kit, "head", Vector3(-0.28, 4.0, -l + 3.06), Vector3(0.28, 4.25, -l + 3.3))
			Vehicles.block(kit, gold, Vector3(-1.45, 0.62, -l - 0.02), Vector3(1.45, 1.35, -l + 0.2), 0.0)
		"coach":
			var silver := "col:b9bdc0"
			var purple := "col:4b2263"
			Vehicles.block(kit, "trim", Vector3(-1.3, 0.7, -l * 0.42), Vector3(1.3, 1.2, l * 0.42))
			Vehicles.block(kit, silver, Vector3(-1.52, 1.15, -l + 0.1), Vector3(1.52, 3.75, l - 0.1))
			Vehicles.block(kit, silver, Vector3(-1.52, 3.75, -l + 0.1), Vector3(1.52, 4.2, l - 0.1), 0.0, 0.0, 0.45)
			for s: float in [-1.0, 1.0]:
				Vehicles.block(kit, purple, Vector3(s * 1.53 - 0.01, 2.05, -l + 0.1), Vector3(s * 1.53 + 0.01, 2.25, l - 0.1))
				Vehicles.block(kit, "glass", Vector3(s * 1.53 - 0.015, 2.35, -l + 2.6), Vector3(s * 1.53 + 0.015, 3.15, l - 2.6))
				for i in 13:
					Vehicles.block(kit, silver, Vector3(s * 1.54 - 0.02, 2.33, -l + 3.9 + i * 1.5), Vector3(s * 1.54 + 0.02, 3.17, -l + 4.05 + i * 1.5))
				for z: float in [-l + 0.7, l - 1.7]:
					Vehicles.block(kit, "trim", Vector3(s * 1.53 - 0.01, 1.2, z), Vector3(s * 1.53 + 0.01, 3.3, z + 1.0))
			Vehicles.block(kit, "tail", Vector3(-1.2, 1.5, l - 0.12), Vector3(-0.95, 1.75, l - 0.06))
			Vehicles.block(kit, "tail", Vector3(0.95, 1.5, l - 0.12), Vector3(1.2, 1.75, l - 0.06))
			for z: float in [-l, l - 0.12]:
				Vehicles.block(kit, "trim", Vector3(-0.5, 1.2, z), Vector3(0.5, 3.3, z + 0.12))
		"boxcar":
			Vehicles.block(kit, paint, Vector3(-1.5, 1.05, -l + 0.2), Vector3(1.5, 4.35, l - 0.2))
			Vehicles.block(kit, "steel", Vector3(-1.48, 4.35, -l + 0.2), Vector3(1.48, 4.5, l - 0.2), 0.0, 0.0, 0.6)
			for s: float in [-1.0, 1.0]:
				for i in 14:
					var z := -l + 0.9 + i * (2.0 * l - 1.8) / 13.0
					if absf(z) > 1.7:
						Vehicles.block(kit, paint, Vector3(s * 1.52 - 0.03, 1.1, z - 0.05), Vector3(s * 1.52 + 0.03, 4.3, z + 0.05))
				Vehicles.block(kit, paint, Vector3(s * 1.55 - 0.03, 1.2, -1.5), Vector3(s * 1.55 + 0.03, 4.15, 1.5))
				Vehicles.block(kit, "steel", Vector3(s * 1.57 - 0.03, 1.1, 1.3), Vector3(s * 1.57 + 0.03, 4.2, 1.36))
		"hopper":
			Vehicles.block(kit, paint, Vector3(-1.5, 2.0, -l + 0.8), Vector3(1.5, 4.4, l - 0.8), 0.0, 0.0, 0.15)
			Vehicles.block(kit, paint, Vector3(-1.4, 4.4, -l + 0.8), Vector3(1.4, 4.6, l - 0.8), 0.0, 0.0, 0.7)
			for z: float in [-l * 0.42, 0.0, l * 0.42]:
				var lo := {}
				Vehicles.block(lo, paint, Vector3(-1.4, 0.0, -2.0), Vector3(1.4, 1.35, 2.0), 1.4, 1.4, 1.0)
				# Upside down: the bins narrow toward the ground.
				for k: String in lo:
					var arr: Array = lo[k].commit_to_arrays()
					var st := Vehicles._st(kit, k)
					for v: Vector3 in arr[Mesh.ARRAY_VERTEX]:
						st.set_smooth_group(-1)
						st.set_color(Color.WHITE)
						st.add_vertex(Vector3(-v.x, 2.0 - v.y, v.z + z))
			for s: float in [-1.0, 1.0]:
				for i in 9:
					var z := -l + 1.2 + i * (2.0 * l - 2.4) / 8.0
					Vehicles.block(kit, paint, Vector3(s * 1.45 - 0.06, 2.0, z - 0.05), Vector3(s * 1.45 + 0.08, 4.2, z + 0.05))
			for z: float in [-l + 0.3, l - 0.5]:
				Vehicles.block(kit, "trim", Vector3(-1.4, 1.0, z), Vector3(1.4, 1.2, z + 0.2))
		"tank":
			var rings := 14
			for i in 24:
				var a := TAU * i / 24.0
				var b := TAU * (i + 1) / 24.0
				for q: Array in [[-l + 0.9, 1.45, l - 0.9, 1.45], [-l + 0.45, 0.95, -l + 0.9, 1.45], [l - 0.9, 1.45, l - 0.45, 0.95], [-l + 0.3, 0.0, -l + 0.45, 0.95], [l - 0.45, 0.95, l - 0.3, 0.0]]:
					Vehicles.quad(kit, paint, Vector3(cos(b) * q[1], 2.65 + sin(b) * q[1], q[0]), Vector3(cos(a) * q[1], 2.65 + sin(a) * q[1], q[0]), Vector3(cos(a) * q[3], 2.65 + sin(a) * q[3], q[2]), Vector3(cos(b) * q[3], 2.65 + sin(b) * q[3], q[2]), 1)
			Vehicles.drum(kit, paint, Vector3(0, 4.2, 0), 0.5, 0.5, true)
			Vehicles.block(kit, "steel", Vector3(-1.2, 4.05, -1.4), Vector3(1.2, 4.1, 1.4))
			for z: float in [-l * 0.68, l * 0.68]:
				Vehicles.block(kit, "trim", Vector3(-1.2, 0.95, z - 0.4), Vector3(1.2, 1.7, z + 0.4))
			rings = 0
		"flat":
			Vehicles.block(kit, "col:4a3a2c", Vector3(-1.45, 0.95, -l + 0.2), Vector3(1.45, 1.25, l - 0.2))
	_meshes[key] = Vehicles.commit(kit)
	return _meshes[key]
