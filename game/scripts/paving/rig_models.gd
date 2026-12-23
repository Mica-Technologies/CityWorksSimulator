class_name RigModels
## The paving train, drawn from boxes and drums the way the cars are.

const BODY := "col:d9a514"
const DARK := "col:26282b"
const GREY := "col:8b8f91"
static var _done := {}


static func mesh(kind: String) -> ArrayMesh:
	if not _done.has(kind):
		var k := {}
		match kind:
			"mill": _mill(k)
			"broom": _broom(k)
			"tack": _tack(k)
			"paver": _paver(k)
			"roller": _roller(k)
			"dump": _dump(k)
			"dump_up": _dump(k, 0.55)
			"kettle": _kettle(k)
			"plate": _plate(k)
		_done[kind] = Vehicles.commit(k)
	return _done[kind]


## The drums that turn: [mesh, where].
static func rolls(kind: String) -> Array:
	if kind != "roller":
		return []
	var k := {}
	Vehicles.drum(k, "steel", Vector3.ZERO, 0.62, 1.7, false, -1.0, 36)
	Vehicles.drum(k, DARK, Vector3.ZERO, 0.52, 1.71)
	for i in 6:
		var a := i * TAU / 6.0
		Vehicles.drum(k, "steel", Vector3(0, sin(a) * 0.38, cos(a) * 0.38), 0.05, 1.73, false, -1.0, 8)
	var m := Vehicles.commit(k)
	return [[m, Vector3(0, 0.62, -1.62)], [m, Vector3(0, 0.62, 1.62)]]


static func _b(k: Dictionary, key: String, x: float, y: float, z: float, w: float, h: float, l: float, front := 0.0, back := 0.0, side := 0.0) -> void:
	Vehicles.block(k, key, Vector3(x - w / 2.0, y, z - l / 2.0), Vector3(x + w / 2.0, y + h, z + l / 2.0), front, back, side)


static func _track(k: Dictionary, x: float, z: float, l: float, r := 0.32, w := 0.32) -> void:
	_b(k, "rubber", x, 0.0, z, w, r * 2.0, l - r * 2.0)
	for q: float in [-1.0, 1.0]:
		Vehicles.drum(k, "rubber", Vector3(x, r, z + q * (l / 2.0 - r)), r, w)
		Vehicles.drum(k, GREY, Vector3(x, r, z + q * (l / 2.0 - r)), r * 0.6, w + 0.03)
	for i in 3:
		Vehicles.drum(k, GREY, Vector3(x, r * 0.55, z + (i - 1) * l * 0.2), r * 0.34, w + 0.02, false, -1.0, 12)
	var n := int(l / 0.14)
	for i in n:
		_b(k, DARK, x, -0.008, z - l / 2.0 + r + (l - r * 2.0) * i / n, w + 0.01, 0.02, 0.05)
		_b(k, DARK, x, r * 2.0 - 0.01, z - l / 2.0 + r + (l - r * 2.0) * i / n, w + 0.01, 0.025, 0.05)


static func _rail(k: Dictionary, a: Vector3, b: Vector3) -> void:
	# A handrail between two posts.
	for p: Vector3 in [a, b]:
		Vehicles.drum(k, "yellow", p + Vector3(0, 0.5, 0), 0.02, 1.0, true, -1.0, 6)
	var d := b - a
	for y: float in [0.5, 1.0]:
		if absf(d.x) > absf(d.z):
			_b(k, "yellow", (a.x + b.x) / 2.0, a.y + y - 0.02, a.z, absf(d.x), 0.04, 0.04)
		else:
			_b(k, "yellow", a.x, a.y + y - 0.02, (a.z + b.z) / 2.0, 0.04, 0.04, absf(d.z))


static func _canopy(k: Dictionary, z: float, l: float, w: float, floor_: float, h := 2.1) -> void:
	for x: float in [-1.0, 1.0]:
		for q: float in [-1.0, 1.0]:
			_b(k, DARK, x * (w / 2.0 - 0.06), floor_, z + q * (l / 2.0 - 0.06), 0.06, h, 0.06)
	_b(k, BODY, 0, floor_ + h, z, w + 0.1, 0.09, l + 0.2, 0.05, 0.05, 0.05)
	Vehicles.drum(k, "amber", Vector3(0, floor_ + h + 0.17, z), 0.07, 0.16, true)


static func _seat(k: Dictionary, x: float, y: float, z: float) -> void:
	_b(k, "cloth", x, y, z, 0.46, 0.14, 0.46)
	_b(k, "cloth", x, y + 0.12, z + 0.2, 0.46, 0.56, 0.1, 0.04)
	_b(k, DARK, x, y - 0.35, z, 0.2, 0.36, 0.2)


static func _console(k: Dictionary, x: float, y: float, z: float) -> void:
	_b(k, DARK, x, y, z, 0.62, 0.85, 0.24, 0.1)
	for i in 6:
		Vehicles.drum(k, ["amber", "white", "col:b3261e"][i % 3], Vector3(x - 0.22 + 0.088 * i, y + 0.87, z + 0.06), 0.016, 0.05, true, -1.0, 8)
	Vehicles.drum(k, "steel", Vector3(x + 0.18, y + 0.95, z + 0.05), 0.012, 0.18, true, -1.0, 6)


static func _mill(k: Dictionary) -> void:
	for x: float in [-0.92, 0.92]:
		for z: float in [-2.7, 2.7]:
			_track(k, x, z, 1.5, 0.3, 0.28)
			Vehicles.drum(k, "steel", Vector3(x, 0.95, z), 0.09, 0.8, true)
			_b(k, BODY, x, 1.0, z, 0.36, 0.45, 0.46)
	_b(k, BODY, 0, 1.1, -0.2, 2.3, 1.05, 6.4, 0.5, 0.1, 0.06)
	_b(k, DARK, 0, 2.15, 2.0, 1.9, 0.5, 2.0, 0.15, 0.15, 0.12)
	for i in 7:
		_b(k, GREY, 0, 2.25, 1.35 + i * 0.2, 1.72, 0.32, 0.05)
	# The drum's housing, right across the lane, and its teeth at the bottom.
	_b(k, BODY, 0, 0.14, 0.3, 3.36, 1.0, 1.25, 0.12, 0.12)
	Vehicles.drum(k, "steel", Vector3(0, 0.36, 0.3), 0.36, 3.2, false, -1.0, 16)
	for i in 44:
		var a := i * 1.7
		_b(k, GREY, -1.55 + i * 0.072, 0.36 + sin(a) * 0.36 - 0.03, 0.3 + cos(a) * 0.36, 0.05, 0.07, 0.07)
	# The belt that carries the millings up and out ahead.
	for i in 16:
		var t := i / 15.0
		_b(k, DARK, 0, 0.75 + t * 2.5, -2.3 - t * 4.4, 0.86, 0.36, 0.34)
	_b(k, BODY, 0, 3.05, -6.75, 0.98, 0.5, 0.6)
	_b(k, GREY, 0, 2.18, 0.6, 2.2, 0.05, 1.1)
	_console(k, 0.55, 2.2, 0.15)
	_canopy(k, 0.6, 1.3, 2.1, 2.2)
	_rail(k, Vector3(-1.05, 2.2, 0.1), Vector3(-1.05, 2.2, 1.1))
	_rail(k, Vector3(1.05, 2.2, 0.1), Vector3(1.05, 2.2, 1.1))
	for x: float in [-0.7, 0.7]:
		Vehicles.drum(k, "head", Vector3(x, 1.95, -3.42), 0.09, 0.05)


static func _broom(k: Dictionary) -> void:
	for x: float in [-0.78, 0.78]:
		Vehicles.wheel(k, Vector3(x, 0.44, 1.15), 0.44, 0.3)
		Vehicles.wheel(k, Vector3(x, 0.44, -0.95), 0.44, 0.3)
	_b(k, BODY, 0, 0.5, 1.2, 1.45, 0.85, 1.5, 0.2, 0.1, 0.08)
	_b(k, DARK, 0, 0.42, 0, 0.9, 0.28, 3.4)
	_seat(k, 0, 0.95, 0.35)
	_console(k, 0, 0.7, -0.45)
	_canopy(k, 0.2, 1.5, 1.4, 0.75, 1.75)
	# The broom, straight across.
	Vehicles.drum(k, "col:2f3b22", Vector3(0, 0.40, -2.2), 0.38, 3.4, false, -1.0, 28)
	for i in 34:
		Vehicles.drum(k, "col:171c12", Vector3(-1.65 + i * 0.1, 0.40, -2.2), 0.40, 0.025, false, -1.0, 28)
	_b(k, BODY, 0, 0.66, -2.12, 3.46, 0.2, 0.7, 0.2)
	for x: float in [-0.5, 0.5]:
		_b(k, DARK, x, 0.46, -1.5, 0.1, 0.12, 1.2)


static func _tack(k: Dictionary) -> void:
	_b(k, "trim", 0, 0.55, 0.2, 0.9, 0.3, 6.4)
	_b(k, "white", 0, 0.55, -2.6, 2.1, 0.95, 1.8, 0.12, 0.0, 0.03)
	_b(k, "glass", 0, 1.5, -2.5, 2.0, 0.8, 1.55, 0.35, 0.0, 0.1)
	_b(k, "white", 0, 2.28, -2.36, 1.8, 0.12, 1.15, 0.1, 0.05, 0.05)
	for x: float in [-0.95, 0.95]:
		Vehicles.wheel(k, Vector3(x, 0.46, -2.6), 0.46, 0.28)
		Vehicles.wheel(k, Vector3(x, 0.46, 1.9), 0.46, 0.34)
		Vehicles.drum(k, "head", Vector3(x * 0.8, 0.98, -3.51), 0.1, 0.04)
		_b(k, "tail", x * 0.9, 0.75, 3.36, 0.16, 0.12, 0.04)
	_tank(k, 1.6, -1.4, 3.0, 0.76)
	_b(k, DARK, 0, 2.32, 0.8, 0.5, 0.12, 0.5)
	# The spray bar behind, with its nozzles.
	_b(k, "steel", 0, 0.34, 3.4, 3.4, 0.08, 0.08)
	for i in 14:
		_b(k, DARK, -1.6 + i * 0.246, 0.24, 3.4, 0.04, 0.1, 0.04)
	_b(k, DARK, 0, 0.42, 3.2, 0.3, 0.5, 0.3)


## A tank lying along the truck.
static func _tank(k: Dictionary, y: float, z0: float, z1: float, r: float) -> void:
	var n := 28
	for i in n:
		var a := TAU * i / n
		var b := TAU * (i + 1) / n
		var p := func(q: float, z: float, e: float) -> Vector3: return Vector3(cos(q) * r * e, y + sin(q) * r * e, z)
		Vehicles.quad(k, "steel", p.call(a, z1, 1.0), p.call(b, z1, 1.0), p.call(b, z0, 1.0), p.call(a, z0, 1.0), 1)
		Vehicles.quad(k, "steel", p.call(a, z1 + 0.14, 0.7), p.call(b, z1 + 0.14, 0.7), p.call(b, z1, 1.0), p.call(a, z1, 1.0), 1)
		Vehicles.quad(k, "steel", p.call(a, z0, 1.0), p.call(b, z0, 1.0), p.call(b, z0 - 0.14, 0.7), p.call(a, z0 - 0.14, 0.7), 1)
		Vehicles.quad(k, "steel", p.call(a, z1 + 0.14, 0.0), p.call(b, z1 + 0.14, 0.0), p.call(b, z1 + 0.14, 0.7), p.call(a, z1 + 0.14, 0.7))
		Vehicles.quad(k, "steel", p.call(a, z0 - 0.14, 0.7), p.call(b, z0 - 0.14, 0.7), p.call(b, z0 - 0.14, 0.0), p.call(a, z0 - 0.14, 0.0))


static func _paver(k: Dictionary) -> void:
	for x: float in [-0.95, 0.95]:
		_track(k, x, 0.2, 3.3, 0.36, 0.36)
	_b(k, BODY, 0, 0.7, 0.35, 2.3, 1.0, 2.9, 0.1, 0.05, 0.05)
	_b(k, DARK, 0, 1.7, -0.25, 1.9, 0.18, 1.5)
	for i in 6:
		_b(k, GREY, -0.6 + i * 0.24, 1.88, -0.3, 0.1, 0.02, 1.2)
	# The hopper ahead, its wings folded out, and what is in it.
	_b(k, DARK, 0, 0.45, -2.1, 2.2, 0.2, 1.9)
	for x: float in [-1.0, 1.0]:
		for i in 6:
			_b(k, BODY, x * (1.05 + i * 0.09), 0.62 + i * 0.13, -2.1, 0.1, 0.15, 1.9)
	_b(k, BODY, 0, 0.62, -1.1, 3.0, 0.7, 0.08)
	_b(k, "col:131313", 0, 0.62, -2.05, 2.1, 0.5, 1.6, 0.5, 0.3, 0.5)
	for x: float in [-0.7, 0.7]:
		Vehicles.drum(k, "steel", Vector3(x, 0.5, -3.12), 0.12, 0.6)
	# Tow arms, the auger, the screed and the walk behind it.
	for x: float in [-1.28, 1.28]:
		_b(k, BODY, x, 0.72, 1.0, 0.12, 0.2, 3.4)
	Vehicles.drum(k, "steel", Vector3(0, 0.42, 2.05), 0.06, 3.2, false, -1.0, 10)
	for i in 26:
		Vehicles.drum(k, "steel", Vector3(-1.55 + i * 0.124, 0.42 + sin(i * 0.9) * 0.02, 2.05 + cos(i * 0.9) * 0.03), 0.19, 0.02, false, -1.0, 14)
	_b(k, BODY, 0, 0.05, 2.7, 3.38, 0.36, 0.62, 0.05, 0.05)
	_b(k, "steel", 0, 0.02, 2.7, 3.36, 0.05, 0.66)
	_b(k, GREY, 0, 0.36, 3.2, 3.3, 0.05, 0.4)
	for x: float in [-1.4, 1.4]:
		_console(k, x, 0.42, 2.9)
	Vehicles.drum(k, "col:b3261e", Vector3(-0.6, 0.65, 2.75), 0.13, 0.5, true)
	_b(k, GREY, 0, 1.7, 0.95, 2.3, 0.05, 1.2)
	_seat(k, 0.75, 2.02, 1.2)
	_seat(k, -0.75, 2.02, 1.2)
	_console(k, 0, 1.72, 0.45)
	_canopy(k, 0.95, 1.5, 2.3, 1.75)


static func _roller(k: Dictionary) -> void:
	for q: float in [-1.0, 1.0]:
		for x: float in [-0.93, 0.93]:
			_b(k, BODY, x, 0.45, q * 1.35, 0.1, 0.65, 1.2)
		_b(k, BODY, 0, 1.0, q * 1.55, 1.9, 0.42, 1.3, 0.18 if q < 0 else 0.05, 0.05 if q < 0 else 0.18, 0.05)
		_b(k, "steel", 0, 1.22, q * 2.3, 1.6, 0.04, 0.04)
		for i in 8:
			_b(k, DARK, -0.7 + i * 0.2, 1.15, q * 2.3, 0.03, 0.08, 0.03)
		for x: float in [-0.6, 0.6]:
			Vehicles.drum(k, "head" if q < 0 else "tail", Vector3(x, 1.2, q * 2.2), 0.075, 0.05)
	_b(k, DARK, 0, 0.6, 0, 1.3, 0.7, 1.7)
	_b(k, GREY, 0, 1.28, 0.1, 1.7, 0.05, 1.7)
	_seat(k, 0, 1.62, 0.55)
	_console(k, 0, 1.3, -0.4)
	Vehicles.drum(k, DARK, Vector3(0, 2.2, -0.22), 0.2, 0.03, true)
	_canopy(k, 0.1, 1.7, 1.7, 1.3, 1.95)
	_rail(k, Vector3(-0.85, 1.3, -0.6), Vector3(-0.85, 1.3, 0.8))
	_rail(k, Vector3(0.85, 1.3, -0.6), Vector3(0.85, 1.3, 0.8))


static func _dump(k: Dictionary, tip := 0.0) -> void:
	_b(k, "trim", 0, 0.6, 0.3, 0.9, 0.3, 7.6)
	_b(k, "col:7a1f1c", 0, 0.6, -3.35, 2.1, 0.9, 1.5, 0.15, 0.0, 0.1)
	_b(k, "col:7a1f1c", 0, 0.6, -2.0, 2.3, 1.05, 1.3)
	_b(k, "glass", 0, 1.65, -2.0, 2.2, 0.8, 1.25, 0.25, 0.0, 0.08)
	_b(k, "col:7a1f1c", 0, 2.42, -1.95, 2.0, 0.1, 1.1, 0.05, 0.05, 0.05)
	_b(k, "steel", 0, 0.75, -4.12, 1.5, 0.7, 0.06)
	for x: float in [-1.0, 1.0]:
		Vehicles.wheel(k, Vector3(x, 0.5, -3.0), 0.5, 0.3)
		for z: float in [1.6, 2.75]:
			Vehicles.wheel(k, Vector3(x, 0.5, z), 0.5, 0.42)
		Vehicles.drum(k, "head", Vector3(x * 0.85, 1.05, -4.1), 0.1, 0.05)
		_b(k, "tail", x * 0.95, 0.68, 4.08, 0.2, 0.12, 0.05)
		Vehicles.drum(k, "steel", Vector3(x * 1.05, 2.0, -1.2), 0.06, 2.0, true)
	# The body, tipped about its tail when it is feeding the paver.
	var c := {}
	_b(c, GREY, 0, 0.0, 0, 2.3, 0.12, 4.9)
	for x: float in [-1.12, 1.12]:
		_b(c, GREY, x, 0.1, 0, 0.08, 1.15, 4.9)
		for i in 6:
			_b(c, "col:6f7375", x * 1.05, 0.1, -2.2 + i * 0.88, 0.07, 1.1, 0.12)
	_b(c, GREY, 0, 0.1, -2.42, 2.3, 1.5, 0.08)
	_b(c, GREY, 0, 1.5, -2.9, 2.2, 0.08, 1.0)
	if tip <= 0.0:
		_b(c, GREY, 0, 0.1, 2.42, 2.3, 1.1, 0.07)
	_b(c, "col:141414", 0, 0.12, 0, 2.15, 1.05, 4.7, 0.5, 0.6, 0.45)
	var turn := Transform3D(Basis(Vector3.RIGHT, tip), Vector3.ZERO)
	var hinge := Vector3(0, 0, 2.4)
	for key: String in c:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var a: Array = (c[key] as SurfaceTool).commit_to_arrays()
		for i in (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size():
			var p: Vector3 = a[Mesh.ARRAY_VERTEX][i]
			Vehicles._st(k, key).set_smooth_group(-1)
			Vehicles._st(k, key).set_color(Color.WHITE)
			Vehicles._st(k, key).add_vertex(turn * (p - hinge) + hinge + Vector3(0, 1.0, 1.55))


static func _kettle(k: Dictionary) -> void:
	for x: float in [-0.7, 0.7]:
		Vehicles.wheel(k, Vector3(x, 0.34, 0.3), 0.34, 0.2)
	_b(k, DARK, 0, 0.4, 0, 1.1, 0.12, 2.6)
	_b(k, DARK, 0, 0.42, -1.7, 0.1, 0.08, 1.1)
	_b(k, "col:b3261e", 0, 0.52, 0.2, 1.15, 0.95, 1.7, 0.08, 0.08, 0.08)
	_b(k, DARK, 0, 1.47, 0.2, 0.5, 0.06, 0.5)
	Vehicles.drum(k, "steel", Vector3(0.4, 1.8, 0.8), 0.06, 0.8, true)
	_b(k, "steel", 0.3, 0.52, -0.95, 0.4, 0.6, 0.45)
	Vehicles.drum(k, "white", Vector3(-0.3, 1.0, -0.67), 0.09, 0.04)


static func _plate(k: Dictionary) -> void:
	_b(k, "steel", 0, 0.0, 0, 0.5, 0.06, 0.6, 0.08, 0.08)
	_b(k, BODY, 0, 0.08, -0.05, 0.36, 0.3, 0.36, 0.05, 0.05, 0.03)
	_b(k, DARK, 0, 0.36, -0.05, 0.28, 0.12, 0.26)
	for x: float in [-0.18, 0.18]:
		for i in 40:
			_b(k, DARK, x, 0.15 + i * 0.021, 0.2 + i * 0.0145, 0.03, 0.03, 0.03)
	_b(k, "rubber", 0, 0.98, 0.78, 0.42, 0.04, 0.04)
