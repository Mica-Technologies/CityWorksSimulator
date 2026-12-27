class_name RigModels
## The paving train by name, each thing made once. The machines themselves are in RigBodies, their seats in RigStation; the
## tank of the tack truck and the small tools are drawn here from boxes and drums, the way the cars are.

const BODY := "col:d9a514"
const DARK := "col:26282b"
## All that Show may ask for by name; "at_" is where somebody sits on it.
const KINDS := ["mill", "broom", "tack", "paver", "roller", "dump", "dump_bed", "dump_load", "dump_gate", "heap", "roll_drum", "roll_wheel", "roll_brush", "kettle", "plate", "at_mill", "at_broom", "at_tack", "at_paver", "at_roller"]
static var _done := {}


static func mesh(kind: String) -> ArrayMesh:
	if not _done.has(kind) and kind.begins_with("at_"):
		_done[kind] = RigStation.mesh(kind.trim_prefix("at_"))
	if not _done.has(kind) and kind.begins_with("roll_"):
		_done[kind] = RigBodies.roll(kind)
	if not _done.has(kind) and kind not in ["tack", "kettle", "plate"]:
		_done[kind] = RigBodies.mesh(kind)
	if not _done.has(kind):
		var k := {}
		match kind:
			"tack": _tack(k)
			"kettle": _kettle(k)
			"plate": _plate(k)
		_done[kind] = Vehicles.commit(k)
	return _done[kind]


## What turns on a machine, about its own middle: [mesh, where, whether it is the tool and not a wheel].
static func rolls(kind: String) -> Array:
	match kind:
		"roller":
			return [[mesh("roll_drum"), Vector3(0, 0.62, -1.62), false], [mesh("roll_drum"), Vector3(0, 0.62, 1.62), false]]
		"broom":
			var out := [[mesh("roll_brush"), Vector3(0, 0.40, -2.2), true]]
			for x: float in [-0.78, 0.78]:
				for z: float in [-0.95, 1.15]:
					out.append([mesh("roll_wheel"), Vector3(x, 0.44, z), false])
			return out
	return []


static func _b(k: Dictionary, key: String, x: float, y: float, z: float, w: float, h: float, l: float, front := 0.0, back := 0.0, side := 0.0) -> void:
	Vehicles.block(k, key, Vector3(x - w / 2.0, y, z - l / 2.0), Vector3(x + w / 2.0, y + h, z + l / 2.0), front, back, side)


static func _tack(k: Dictionary) -> void:
	# The cab, the frame and the wheels are the road trucks': see RigStation.
	for x: float in [-0.95, 0.95]:
		_b(k, "tail", x * 0.9, 0.75, 3.20, 0.16, 0.12, 0.04)
	_tank(k, 1.72, -0.15, 2.75, 0.72)
	_b(k, DARK, 0, 2.40, 1.2, 0.5, 0.12, 0.5)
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
