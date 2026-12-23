class_name Ambulance
extends Node3D
## The ambulance: a cab with a tall box behind it, in the city's own white, teal and lime. This node is what the
## player's truck wears: the hollow box with its cupboards and bench, the rear doors that swing, the stretcher's
## place, the light bar, the siren, and the emitter that asks signals for the green. The same shape, shut, runs in
## the traffic as "ambulance". Nose along -Z, wheels on y = 0.

const L := 3.6                      # half its length
const W := 1.2                      # half the width of the box
const FRONT := -0.62                # the box begins here
const FLOOR := 0.80
const TOP := 2.96
const TEAL := "col:0f6f78"
const LIME := "col:b7cf1c"
const INSIDE := "col:d7dcd8"
const PAD := "col:27434c"
const COT := Vector3(-0.12, 0.84, 1.95)      # where the stretcher stands inside
const STAND := Vector3(0.42, 0.82, 0.45)     # and where the medic does
const MODES := ["Lights off", "Lights on", "Lights and siren"]

var truck: Truck
var mode := 0
var doors := false                   # the rear doors are to be open
var lit := false                     # somebody is in the back
var ghost: Traffic.Car               # what other drivers make way for
var _doors: Array[Node3D] = []
var _open := 0.0
var _lights: Array = []
var _siren := AudioStreamPlayer3D.new()
var _lamp := OmniLight3D.new()
var _t := 0.0
var _next: SignalSite
var held := 0                        # signals that did not see it coming
var _lane := -1


## The mesh: with its rear doors for the traffic, without them for the player's, whose doors move.
static func build(kit: Dictionary, shut := true) -> void:
	var ax := [-L + 1.1, L - 1.45]
	# The cab is the one the bucket truck has.
	kit[Vehicles.SHIFT] = Vector3(0, 0, -L + 1.45)
	Vehicles.body(kit, {"l": 1.45, "w": 1.04, "sill": 0.44, "r": 0.42, "axles": [-0.35], "lean": 0.12, "taper": 0.10, "solid": true, "cab": true,
		"belt": [[-1.45, 1.06], [-1.32, 1.17], [-0.50, 1.32], [1.45, 1.36]],
		"roof": [[-0.52, 1.31], [-0.22, 1.70], [0.10, 2.04], [0.42, 2.115], [1.20, 2.11], [1.45, 2.05]],
		"screen": [-0.52, 0.06], "back": [1.41, 1.45], "glass": [-0.18, 1.22], "posts": [0.12], "seams": [[0.13, 0.0], [1.27, -0.14]]})
	kit.erase(Vehicles.SHIFT)
	Vehicles.block(kit, "steel", Vector3(-1.02, 0.44, -L - 0.05), Vector3(1.02, 0.70, -L + 0.14), 0.08, 0.0, 0.03)
	Vehicles.block(kit, "white", Vector3(-0.152, 0.50, -L - 0.058), Vector3(0.152, 0.652, -L - 0.048))
	for s: float in [-1.0, 1.0]:
		Coachwork.truck_mirror(kit, s, 1.02, 1.66, -L + 1.34)
		Vehicles.block(kit, "trim", Vector3(s * 0.42 - 0.05, 0.50, -L + 0.4), Vector3(s * 0.42 + 0.05, FLOOR - 0.12, L - 0.1))
		Vehicles.block(kit, "steel", Vector3(s * 1.0 - 0.10, 0.40, -L + 1.66), Vector3(s * 1.0 + 0.10, 0.47, FRONT))
	# The box, hollow: floor, roof, two sides, and the wall behind the cab.
	Vehicles.block(kit, "steel", Vector3(-W, FLOOR - 0.12, FRONT), Vector3(W, FLOOR, L - 0.05))
	Vehicles.block(kit, "white", Vector3(-W, TOP - 0.06, FRONT), Vector3(W, TOP, L - 0.05), 0.05, 0.0, 0.05)
	Vehicles.block(kit, "white", Vector3(-W, FLOOR, FRONT), Vector3(W, TOP - 0.06, FRONT + 0.05))
	Vehicles.block(kit, "white", Vector3(-W, 2.2, FRONT - 0.35), Vector3(W, TOP - 0.04, FRONT), 0.25, 0.0, 0.05)
	for s: float in [-1.0, 1.0]:
		var x := s * W
		Vehicles.block(kit, "white", Vector3(minf(x, x - s * 0.05), 0.62, FRONT), Vector3(maxf(x, x - s * 0.05), TOP - 0.06, L - 0.05))
		var e := func(key: String, z0: float, z1: float, y0: float, y1: float, out := 0.004) -> void: Vehicles.block(kit, key, Vector3(x - (out if s < 0.0 else 0.0), y0, z0), Vector3(x + (out if s > 0.0 else 0.0), y1, z1))
		e.call(TEAL, FRONT + 0.01, L - 0.06, 1.18, 1.52)
		e.call(LIME, FRONT + 0.01, L - 0.06, 1.10, 1.17)
		# Lockers low down, a window high up, and handles.
		for z: float in [-0.5, 2.62]:
			e.call("trim", z, z + 0.80, 0.86, 0.875, 0.006)
			e.call("trim", z, z + 0.015, 0.72, 2.3, 0.006)
			e.call("trim", z + 0.80, z + 0.815, 0.72, 2.3, 0.006)
			e.call("steel", z + 0.62, z + 0.72, 1.60, 1.66, 0.025)
		e.call("glass", 0.7, 1.7, 2.05, 2.5, 0.006)
		# The trace of a heartbeat along the side.
		var pts := [[0.55, 1.35], [1.15, 1.35], [1.25, 1.42], [1.35, 1.35], [1.45, 1.22], [1.58, 1.50], [1.70, 1.20], [1.80, 1.35], [2.45, 1.35]]
		for i in pts.size() - 1:
			var a := Vector3(x + s * 0.010, pts[i][1], pts[i][0])
			var b := Vector3(x + s * 0.010, pts[i + 1][1], pts[i + 1][0])
			var up := (b - a).cross(Vector3(s, 0, 0)).normalized() * 0.014
			if s > 0.0:
				Vehicles.quad(kit, "white", a - up, b - up, b + up, a + up)
			else:
				Vehicles.quad(kit, "white", a + up, b + up, b - up, a - up)
			Vehicles.quad(kit, "white", a + up, b + up, b - up, a - up)
		Vehicles.block(kit, "steel", Vector3(minf(s * 0.5, s * W), 0.40, L - 0.06), Vector3(maxf(s * 0.5, s * W), 0.52, L + 0.16))
		Vehicles.block(kit, "tail", Vector3(s * 1.02 - 0.10, 0.62, L - 0.06), Vector3(s * 1.02 + 0.10, 0.76, L + 0.01))
	Vehicles.block(kit, "steel", Vector3(-0.5, 0.40, L - 0.06), Vector3(0.5, 0.52, L + 0.16))
	Vehicles.block(kit, "white", Vector3(-W, 2.72, L - 0.10), Vector3(W, TOP, L - 0.03))
	# The bar on the cab and the emitter on the box.
	Vehicles.block(kit, "trim", Vector3(-0.62, 2.10, -L + 1.86), Vector3(0.62, 2.18, -L + 2.16))
	Vehicles.block(kit, "trim", Vector3(-0.12, TOP, FRONT - 0.2), Vector3(0.12, TOP + 0.12, FRONT - 0.02))
	Vehicles._wheels(kit, 0.93, 0.42, ax, 0.28)
	if shut:
		for s: float in [-1.0, 1.0]:
			_door(kit, s, Vector3(s * W, 0, L - 0.05))


## One rear door, hinged at `at`; it reaches to the middle.
static func _door(kit: Dictionary, s: float, at: Vector3) -> void:
	var b := func(key: String, x0: float, x1: float, y0: float, y1: float, z0: float, z1: float) -> void: Vehicles.block(kit, key, at + Vector3(minf(-s * x0, -s * x1), y0, z0), at + Vector3(maxf(-s * x0, -s * x1), y1, z1))
	b.call("white", 0.01, W - 0.005, FLOOR - 0.10, 2.72, 0.0, 0.045)
	b.call("glass", 0.22, W - 0.20, 1.78, 2.42, 0.045, 0.052)
	b.call("steel", W - 0.12, W - 0.06, 1.35, 1.55, 0.045, 0.085)
	for i in 5:
		b.call(LIME if i % 2 == 0 else "engine_red", 0.03, W - 0.03, FLOOR - 0.06 + i * 0.16, FLOOR + 0.10 + i * 0.16, 0.045, 0.050)


static func _inside(kit: Dictionary) -> void:
	# The skins of the walls, the cupboards along the left, the bench on the right, the seat at the front.
	Vehicles.block(kit, "col:5e6a6c", Vector3(-W + 0.05, FLOOR, FRONT + 0.05), Vector3(W - 0.05, FLOOR + 0.015, L - 0.06))
	Vehicles.block(kit, INSIDE, Vector3(-W + 0.05, TOP - 0.10, FRONT + 0.05), Vector3(W - 0.05, TOP - 0.065, L - 0.11))
	var z := FRONT + 0.10
	for i in 5:
		Vehicles.block(kit, INSIDE, Vector3(-W + 0.05, 1.86, z + i * 0.72), Vector3(-W + 0.42, 2.80, z + i * 0.72 + 0.70))
		Vehicles.block(kit, "glass", Vector3(-W + 0.42, 1.94, z + i * 0.72 + 0.05), Vector3(-W + 0.428, 2.72, z + i * 0.72 + 0.65))
		Vehicles.block(kit, "steel", Vector3(-W + 0.428, 2.0, z + i * 0.72 + 0.08), Vector3(-W + 0.45, 2.16, z + i * 0.72 + 0.10))
	Vehicles.block(kit, INSIDE, Vector3(-W + 0.05, FLOOR, z), Vector3(-W + 0.48, 1.42, 1.0))
	Vehicles.block(kit, "steel", Vector3(-W + 0.05, 1.42, z), Vector3(-W + 0.50, 1.45, 1.0))
	Vehicles.block(kit, INSIDE, Vector3(W - 0.52, FLOOR, 0.95), Vector3(W - 0.05, 1.20, L - 0.12))
	Vehicles.block(kit, PAD, Vector3(W - 0.54, 1.20, 0.95), Vector3(W - 0.05, 1.29, L - 0.12))
	Vehicles.block(kit, PAD, Vector3(W - 0.13, 1.40, 0.95), Vector3(W - 0.06, 1.85, L - 0.12))
	for s: float in [-0.2, 0.2]:
		Vehicles.block(kit, "steel", Vector3(COT.x + s - 0.02, FLOOR + 0.015, 0.9), Vector3(COT.x + s + 0.02, FLOOR + 0.03, L - 0.1))
	Vehicles.block(kit, "yellow", Vector3(-0.55, TOP - 0.17, 0.5), Vector3(-0.52, TOP - 0.14, L - 0.3))


## Puts it on the truck the player drives.
static func fit(t: Truck) -> Ambulance:
	var a := Ambulance.new()
	a.truck = t
	t.kind = "ambulance"
	var kit := {}
	build(kit, false)
	_inside(kit)
	t._view.mesh = Vehicles.commit(kit)
	t._view.set_instance_color(0, Color(0.86, 0.87, 0.86))
	# The solid part takes in the box, so that a look from inside starts inside it.
	t._shape.size = Vector3(2.15, 2.3, 7.2)
	for c in t.get_children():
		if c is CollisionShape3D:
			c.position.y = 1.72
	for u in t.bins:
		u.collision_layer = 0
	t.bins.clear()
	t.add_child(a)
	return a


func _ready() -> void:
	for s: float in [-1.0, 1.0]:
		var n := Node3D.new()
		n.position = Vector3(s * W, 0, L - 0.05)
		var kit := {}
		_door(kit, s, Vector3.ZERO)
		var mi := MeshInstance3D.new()
		mi.mesh = Vehicles.commit(kit)
		n.add_child(mi)
		add_child(n)
		_doors.append(n)
		for q: Array in [["AMBULANCE", 2.62, 0.18], ["CITY MEDICAL 1", 1.35, 0.13]]:
			var l := Label3D.new()
			l.text = q[0]
			l.font = UI.display_font()
			l.font_size = 64
			l.pixel_size = q[2] / 64.0
			l.modulate = Color("0f6f78") if q[1] > 2.0 else Color.WHITE
			l.outline_size = 0
			l.position = Vector3(s * (W + 0.012), q[1], 1.2 if q[1] > 2.0 else 2.9)
			l.rotation.y = s * PI / 2.0
			l.double_sided = false
			l.shaded = true
			l.visibility_range_end = 90.0
			if q[1] < 2.0:
				l.position.z = -0.02
				l.pixel_size *= 0.8
			add_child(l)
	for q: Array in lamps():
		_lights.append(lamp(self, q))
	_siren.stream = Sounds.siren()
	_siren.unit_size = 12.0
	_siren.max_distance = 500.0
	add_child(_siren)
	_lamp.position = Vector3(0, TOP - 0.25, 1.2)
	_lamp.omni_range = 3.4
	_lamp.light_energy = 1.4
	_lamp.light_color = Color(0.95, 0.98, 1.0)
	_lamp.visible = false
	add_child(_lamp)


## Where its lamps are: [where, which of the three flashes].
static func lamps() -> Array:
	var out := [[Vector3(-0.42, 2.24, -L + 2.01), 0], [Vector3(0.42, 2.24, -L + 2.01), 1], [Vector3(0, 2.24, -L + 2.01), 2]]
	for s: float in [-1.0, 1.0]:
		out += [[Vector3(s * 0.95, 2.86, L + 0.0), int(s > 0.0)], [Vector3(s * 0.95, 2.80, FRONT - 0.33), int(s < 0.0)], [Vector3(s * 0.45, 0.80, -L - 0.02), int(s < 0.0)]]
	return out


static func lamp(on: Node3D, q: Array) -> Array:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	var bar: bool = absf(q[0].y - 2.24) < 0.01
	b.size = Vector3(0.38, 0.11, 0.24) if bar else Vector3(0.22, 0.10, 0.05)
	var m := StandardMaterial3D.new()
	var col := Color(1.0, 0.03, 0.02) if q[1] < 2 else Color(0.9, 0.95, 1.0)
	m.albedo_color = col * 0.35
	m.emission_enabled = true
	m.emission = col
	b.material = m
	mi.mesh = b
	mi.position = q[0]
	on.add_child(mi)
	var o: OmniLight3D = null
	if bar and q[1] < 2:
		o = OmniLight3D.new()
		o.position = q[0] + Vector3(0, 0.3, 0)
		o.omni_range = 16.0
		o.light_color = col
		on.add_child(o)
	return [m, q[1], o]


## Off, lights, lights and siren.
func set_mode(m: int) -> void:
	mode = clampi(m, 0, 2)
	if mode < 2:
		_siren.stop()
	elif not GameState.automated:
		_siren.play()
	if mode == 0:
		_drop_ghost()


func next_mode() -> void:
	set_mode((mode + 1) % 3)
	GameState.toast.emit(MODES[mode] + ".", "info")


func _exit_tree() -> void:
	_drop_ghost()


func _drop_ghost() -> void:
	if ghost and truck and truck.traffic:
		truck.traffic.beacons.erase(ghost)
	ghost = null


func _process(delta: float) -> void:
	_open = move_toward(_open, 1.0 if doors else 0.0, delta * 1.6)
	for i in 2:
		_doors[i].rotation.y = (1.0 if i == 1 else -1.0) * smoothstep(0.0, 1.0, _open) * 1.75
	_lamp.visible = lit or _open > 0.1
	var t := Time.get_ticks_msec() / 1000.0
	for q: Array in _lights:
		var on: bool = mode > 0 and fmod(t * 1.9 + q[1] * 0.5, 1.0) < 0.5 and (GameState.reduce_flashing or fmod(t * 8.0, 1.0) < 0.6)
		q[0].emission_energy_multiplier = 8.0 if on else 0.05
		if q[2] != null:
			q[2].visible = mode > 0
			q[2].light_energy = (6.0 if on else 0.0) * (1.0 if GameState.night > 0.2 else 0.3)
	if mode == 0 or truck.traffic == null:
		return
	var game: Game = (GameState.player.life as Crew).game if GameState.player and GameState.player.life else null
	if game and truck.driver:
		for q: Array in game.fire.shine(truck.global_position, -truck.global_basis.z):
			if q[0] != _next:
				_next = q[0]
				if not q[1] and not (q[0] as SignalSite).evp.is_empty():
					held += 1
	_t -= delta
	if mode == 2 and _t <= 0.0:
		_t = 0.25
		_lead()


## The traffic makes way for a car that is not there: it goes along the lane the ambulance is in.
func _lead() -> void:
	var tr := truck.traffic
	var near := 4.0
	var best := -1
	var at := 0.0
	var h := -truck.global_basis.z
	for q: Array in tr._near:
		var l := tr.lane(q[0])
		for i in l.pts.size() - 1:
			var p := Geometry3D.get_closest_point_to_segment(truck.global_position, l.pts[i], l.pts[i + 1])
			var d := Vector2(p.x - truck.global_position.x, p.z - truck.global_position.z).length()
			if d < near and (l.pts[i + 1] - l.pts[i]).normalized().dot(h) > 0.7:
				near = d
				best = l.id
				at = l.cum[i] + l.pts[i].distance_to(p)
	if best < 0:
		_drop_ghost()
		return
	if ghost == null:
		ghost = Traffic.Car.new()
		ghost.kind = "ambulance"
	ghost.lane = best
	ghost.s = at
	if ghost not in tr.beacons:
		tr.beacons.append(ghost)


# ---------------------------------------------------------------- what is carried in it

## The stretcher, standing on the ground: high, or folded low.
static func cot(low := false) -> ArrayMesh:
	var kit := {}
	var y := 0.34 if low else 0.86
	Vehicles.block(kit, PAD, Vector3(-0.27, y, -0.95), Vector3(0.27, y + 0.09, 0.95))
	Vehicles.block(kit, "white", Vector3(-0.275, y + 0.088, -0.90), Vector3(0.275, y + 0.098, 0.45))
	Vehicles.block(kit, "white", Vector3(-0.20, y + 0.09, 0.62), Vector3(0.20, y + 0.16, 0.92))
	for s: float in [-1.0, 1.0]:
		Vehicles.block(kit, "yellow", Vector3(s * 0.29 - 0.018, y - 0.03, -0.98), Vector3(s * 0.29 + 0.018, y + 0.01, 0.98))
		Vehicles.block(kit, "steel", Vector3(s * 0.31 - 0.010, y + 0.20, -0.35), Vector3(s * 0.31 + 0.010, y + 0.225, 0.40))
		for z: float in [-0.33, 0.38]:
			Vehicles.block(kit, "steel", Vector3(s * 0.31 - 0.008, y, z - 0.01), Vector3(s * 0.31 + 0.008, y + 0.21, z + 0.01))
		for z: float in [-0.78, 0.78]:
			Vehicles.block(kit, "yellow", Vector3(s * 0.25 - 0.018, 0.16, z - 0.018), Vector3(s * 0.25 + 0.018, y - 0.02, z + 0.018))
			Vehicles.drum(kit, "rubber", Vector3(s * 0.25, 0.09, z), 0.09, 0.035)
	for z: float in [-0.35, 0.0, 0.35]:
		Vehicles.block(kit, "trim", Vector3(-0.28, y + 0.097, z - 0.02), Vector3(0.28, y + 0.102, z + 0.02))
	return Vehicles.commit(kit)


## A bag or a box that stands beside the patient.
static func bag(what: String) -> ArrayMesh:
	var kit := {}
	match what:
		"airway":
			Vehicles.block(kit, "col:1d5fa8", Vector3(-0.30, 0, -0.15), Vector3(0.30, 0.28, 0.15), 0.03, 0.03, 0.03)
			Vehicles.drum(kit, "col:3f8f4f", Vector3(0, 0.34, 0), 0.06, 0.52)
			Vehicles.drum(kit, "steel", Vector3(0.29, 0.34, 0), 0.03, 0.07)
		"monitor":
			Vehicles.block(kit, "col:cfd4d2", Vector3(-0.19, 0, -0.11), Vector3(0.19, 0.31, 0.11), 0.01, 0.01, 0.01)
			Vehicles.block(kit, "trim", Vector3(-0.17, 0.09, -0.118), Vector3(0.17, 0.29, -0.108))
			Vehicles.block(kit, "col:27434c", Vector3(-0.12, 0.31, -0.02), Vector3(0.12, 0.36, 0.02))
			Vehicles.block(kit, "engine_red", Vector3(0.10, 0.03, -0.122), Vector3(0.15, 0.07, -0.108))
			Vehicles.block(kit, "yellow", Vector3(0.0, 0.03, -0.122), Vector3(0.05, 0.07, -0.108))
		"drugs":
			Vehicles.block(kit, "col:d8571a", Vector3(-0.22, 0, -0.13), Vector3(0.22, 0.24, 0.13))
			Vehicles.block(kit, "trim", Vector3(-0.23, 0.15, -0.14), Vector3(0.23, 0.165, 0.14))
			Vehicles.block(kit, "steel", Vector3(-0.08, 0.24, -0.015), Vector3(0.08, 0.275, 0.015))
		"splints":
			Vehicles.block(kit, "col:b5391f", Vector3(-0.34, 0, -0.13), Vector3(0.34, 0.24, 0.13), 0.03, 0.03, 0.03)
			for i in 3:
				Vehicles.block(kit, "yellow", Vector3(-0.42, 0.25 + i * 0.022, -0.10 + i * 0.05), Vector3(0.42, 0.268 + i * 0.022, -0.02 + i * 0.05))
		"cart":
			for y: float in [0.18, 0.60, 1.02]:
				Vehicles.block(kit, "steel", Vector3(-0.5, y, -0.25), Vector3(0.5, y + 0.03, 0.25))
			for x: float in [-0.48, 0.48]:
				for z: float in [-0.23, 0.23]:
					Vehicles.block(kit, "steel", Vector3(x - 0.015, 0.1, z - 0.015), Vector3(x + 0.015, 1.2, z + 0.015))
					Vehicles.drum(kit, "rubber", Vector3(x, 0.06, z), 0.06, 0.03)
			for i in 9:
				var x := -0.36 + (i % 3) * 0.36
				var y: float = [0.21, 0.63, 1.05][i / 3]
				Vehicles.block(kit, ["col:e8e6dc", "col:7fb0c4", "white"][i % 3], Vector3(x - 0.14, y, -0.2), Vector3(x + 0.14, y + 0.24, 0.2))
		"seat":
			Vehicles.block(kit, "col:4a4038", Vector3(-0.24, 0.42, -0.22), Vector3(0.24, 0.47, 0.24))
			Vehicles.block(kit, "col:4a4038", Vector3(-0.24, 0.62, 0.21), Vector3(0.24, 0.92, 0.24))
			for x: float in [-0.21, 0.21]:
				for z: float in [-0.19, 0.22]:
					Vehicles.block(kit, "steel", Vector3(x - 0.015, 0, z - 0.015), Vector3(x + 0.015, 0.92 if z > 0.0 else 0.42, z + 0.015))
	return Vehicles.commit(kit)
