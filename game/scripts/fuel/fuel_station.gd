class_name FuelStation
extends RefCounted
## Where fuel comes from: the forecourt of a fuel station with its canopy, pumps and price sign, and the one pump at
## each crew's own yard, where it is free. Everything that stands still is one mesh.

const PLAN := "fuel_station"
## The brands are made up. The first word of a station's name: [paint, trim, what the letters are made of].
const BRANDS := {"Duskmere": ["#23314f", "#e2a33c", "#f4e9cf"], "Quillgate": ["#1f5b4c", "#e9e4d2", "#f5f2e6"], "Fernhollow": ["#8c2f27", "#f0c95a", "#fbf1d8"]}
const ISLANDS := [24.0, 33.0]       # z of each
const PUMPS := [17.5, 28.5]         # x of each pump on it
const DECK := 4.95                  # clear height: a fire engine and a garbage truck go under
const CHARGER := Vector3(43.9, 0.0, 20.0)
## The yard pump, for the plans that are not laid out as the crews' shops are: [x, z, the way it faces in degrees].
const YARDS := {"life_shop": [38.9, 28.0, 90.0], "fire_station": [55.2, 37.0, 90.0], "public_safety": [0.9, 31.0, -90.0]}


## One side of one pump: somebody stands in front of it.
class Pump:
	var at := Vector3.ZERO          # in the world, the middle of its face
	var out := Vector3.FORWARD      # the way it faces
	var kinds: Array = []
	var home := false               # the company's own
	var place: Premises.Place
	var show: Label3D
	var uses := {}                  # kind: Usable
	var hung := {}                  # kind: the nozzle in its boot with its hose, there while nobody has taken it
	var from := {}                  # kind: where in the world its hose comes out of the pump


static func at_plan(p: Premises.Place) -> bool:
	return p.d.plan == PLAN or YARDS.has(p.d.plan) or str(p.d.plan).begins_with("base_")


static func brand(name: String) -> Array:
	return BRANDS.get(name.get_slice(" ", 0), BRANDS.Duskmere)


static func pumps(p: Premises.Place) -> Array:
	return p.root.get_meta("pumps", []) if is_instance_valid(p.root) else []


func fit(s: Stage) -> void:
	if s.place.d.plan == PLAN:
		_forecourt(s)
		if not await s.breathe():
			return


## The company's own pump, in a corner of the yard that trucks drive past.
static func yard(s: Stage) -> void:
	var p := s.place
	var q: Array = YARDS.get(p.d.plan, [])
	if q.is_empty():
		if not p.map.has("base") or not p.map.base.has("lane"):
			return
		q = [float(p.d.size[0]) - 1.15, float(p.map.base.building[3]) - 5.0, 90.0]
	s.zone("fuel", false, 160.0)
	s.put(q[0], q[1], q[2])
	s.k.box("concrete", Vector3(-1.5, 0, -0.42), Vector3(1.5, 0.14, 0.42), 0.02)
	_pump(s.k, "#d8d6cc", "#4a4f54", false, true)
	var size := Vector3(1.1, 1.75, 0.6)
	s.block(q[0], q[1], q[2], size)
	s.stood.append(["pump", Transform3D(Basis(Vector3.UP, deg_to_rad(q[2])), Vector3(q[0], 0, q[1])), size])
	for e: float in [-1.0, 1.0]:
		var o := Vector3(e * 1.35, 0, -0.1).rotated(Vector3.UP, deg_to_rad(q[2]))
		s.stand("bollard", float(q[0]) + o.x, float(q[1]) + o.z, 0.0, Vector3(0.2, 1.05, 0.2))
	_face(s, Vector3(q[0], 0.14, q[1]), q[2], ["gas", "diesel", "electric"], true)


static func _forecourt(s: Stage) -> void:
	var c := brand(s.place.d.name)
	s.zone("fuel", false, 320.0)
	for z: float in ISLANDS:
		s.put(23.0, z)
		s.k.box("concrete", Vector3(-9.2, 0, -0.6), Vector3(9.2, 0.15, 0.6), 0.04)
		s.solid(13.8, z - 0.55, 32.2, z + 0.55, 0.14)
		for x: float in [15.2, 30.8]:
			s.put(x, z)
			s.k.box("sheet_white", Vector3(-0.17, 0.15, -0.17), Vector3(0.17, DECK, 0.17), 0.02)
			s.k.box(c[0], Vector3(-0.19, 0.15, -0.19), Vector3(0.19, 1.0, 0.19), 0.02)
			s.block(x, z, 0.0, Vector3(0.4, DECK, 0.4))
		for x: float in [14.1, 31.9]:
			s.stand("bollard", x, z, 0.0, Vector3(0.2, 1.2, 0.2))
		for x: float in PUMPS:
			s.put(x, z)
			_pump(s.k, c[0], c[1], true)
			s.block(x, z, 0.0, Vector3(1.1, 1.85, 0.55))
			for yaw: float in [0.0, 180.0]:
				_face(s, Vector3(x, 0.15, z), yaw, ["gas", "diesel"], false)
		# A bin with a squeegee, between the pumps.
		s.put(23.0, z)
		s.k.box("dark", Vector3(-0.24, 0.15, -0.24), Vector3(0.24, 1.0, 0.24), 0.03)
		s.k.rod("dark", Vector3(0.36, 0.15, 0), Vector3(0.36, 1.15, 0), 0.02)
		s.k.box("pvc_blue", Vector3(0.28, 0.55, -0.1), Vector3(0.44, 0.8, 0.1), 0.02)
	_canopy(s, c)
	_charger(s, c)
	_sign(s, c)


static func _canopy(s: Stage, c: Array) -> void:
	var k := s.k
	s.put(23.0, 28.5)
	k.box("inner", Vector3(-12.0, DECK, -8.6), Vector3(12.0, DECK + 0.12, 8.6), 0.0)
	k.box(c[0], Vector3(-12.1, DECK, -8.7), Vector3(12.1, DECK + 0.78, -8.58), 0.01)
	k.box(c[0], Vector3(-12.1, DECK, 8.58), Vector3(12.1, DECK + 0.78, 8.7), 0.01)
	k.box(c[0], Vector3(-12.1, DECK, -8.6), Vector3(-11.98, DECK + 0.78, 8.6), 0.01)
	k.box(c[0], Vector3(11.98, DECK, -8.6), Vector3(12.1, DECK + 0.78, 8.6), 0.01)
	k.box("yard_grey", Vector3(-12.0, DECK + 0.5, -8.6), Vector3(12.0, DECK + 0.56, 8.6), 0.0)
	for z: float in [-8.72, 8.72]:
		k.box(c[1], Vector3(-12.12, DECK + 0.10, z - 0.012), Vector3(12.12, DECK + 0.18, z + 0.012), 0.0)
	var words := str(s.place.d.name).to_upper()
	for yaw: float in [0.0, 180.0]:
		s.put(23.0, 28.5, yaw)
		k.text(c[2], words, 0.34, Vector3(0, DECK + 0.47, -8.73), 11.0)
	# Lamps sunk into the underside. Two of them throw light, and none a shadow.
	s.put(23.0, 28.5)
	for x: float in [-8.0, 0.0, 8.0]:
		for z: float in [-6.6, 0.0, 6.6]:
			k.box("lens", Vector3(x - 0.3, DECK - 0.03, z - 0.3), Vector3(x + 0.3, DECK, z + 0.3), 0.0)
	var holder := Node3D.new()
	holder.add_to_group("street_light")
	holder.visible = GameState.night > 0.05
	for x: float in [17.0, 29.0]:
		var l := SpotLight3D.new()
		l.position = s.place.at(x, DECK - 0.1, 28.5)
		l.rotation.x = -PI / 2.0
		l.spot_range = 13.0
		l.spot_angle = 72.0
		l.light_energy = 11.0
		l.light_color = Color(1.0, 0.98, 0.94)
		l.distance_fade_enabled = true
		l.distance_fade_begin = 110.0
		l.distance_fade_length = 40.0
		holder.add_child(l)
	s.root.add_child(holder)


## A pump, its front to -Z, and its back the same when `both`.
static func _pump(k: StockKit, paint: String, trim: String, both: bool, post := false) -> void:
	k.box(paint, Vector3(-0.5, 0.15, -0.24), Vector3(0.5, 0.95, 0.24), 0.02)
	k.box("sheet_white", Vector3(-0.5, 0.95, -0.24), Vector3(0.5, 1.72, 0.24), 0.02)
	k.box(trim, Vector3(-0.52, 1.72, -0.26), Vector3(0.52, 1.84, 0.26), 0.02)
	for turn: float in ([0.0, PI] if both else [0.0]):
		var keep := k.at
		k.at = k.at * Transform3D(Basis(Vector3.UP, turn), Vector3.ZERO)
		k.box("gloss_black", Vector3(-0.22, 1.30, -0.252), Vector3(0.22, 1.60, -0.238), 0.004)
		k.box("dark", Vector3(-0.10, 1.06, -0.250), Vector3(0.10, 1.22, -0.238), 0.003)
		for q: Array in [[0.38, "ink", "GAS"], [-0.38, "sheet_green", "DIESEL"]]:
			# The boot. Its nozzle and hose are a node of their own, so that they can be taken: see `_hang`.
			var x: float = q[0]
			k.box("dark", Vector3(x - 0.075, 1.02, -0.262), Vector3(x + 0.075, 1.42, -0.238), 0.008)
			k.text(q[1], q[2], 0.05, Vector3(x, 1.50, -0.246), 0.17)
		k.at = keep
	if post:
		# What the plug for the electric van hangs on, at the side.
		k.box("dark", Vector3(-0.53, 0.95, 0.02), Vector3(-0.50, 1.30, 0.20), 0.006)


static func _charger(s: Stage, c: Array) -> void:
	s.put(CHARGER.x, CHARGER.z, 90.0)
	s.k.box("concrete", Vector3(-0.7, 0, -0.4), Vector3(0.7, 0.14, 0.4), 0.02)
	s.k.box("sheet_white", Vector3(-0.36, 0.14, -0.22), Vector3(0.36, 1.95, 0.22), 0.03)
	s.k.box(c[0], Vector3(-0.37, 1.70, -0.23), Vector3(0.37, 1.97, 0.23), 0.03)
	s.k.box("gloss_black", Vector3(-0.2, 1.3, -0.236), Vector3(0.2, 1.6, -0.22), 0.004)
	s.k.box("dark", Vector3(-0.07, 0.96, -0.235), Vector3(0.07, 1.20, -0.218), 0.004)
	s.k.text(c[2], "CHARGE", 0.09, Vector3(0, 1.80, -0.236), 0.6)
	s.block(CHARGER.x, CHARGER.z, 90.0, Vector3(0.8, 1.95, 0.5))
	_face(s, Vector3(CHARGER.x, 0.14, CHARGER.z), 90.0, ["electric"], false)


## By the street, to be read from both ways along it.
static func _sign(s: Stage, c: Array) -> void:
	var z := float(s.place.d.size[1]) - 2.2
	var id: String = s.place.id
	for yaw: float in [90.0, -90.0]:
		s.put(1.9, z, yaw)
		var k := s.k
		if yaw > 0.0:
			for x: float in [-0.95, 0.95]:
				k.box("yard_grey", Vector3(x - 0.09, 0, -0.09), Vector3(x + 0.09, 6.0, 0.09), 0.01)
			k.box(c[0], Vector3(-1.35, 4.7, -0.16), Vector3(1.35, 6.1, 0.16), 0.03)
			k.box("sheet_white", Vector3(-1.35, 2.7, -0.14), Vector3(1.35, 4.62, 0.14), 0.03)
			s.block(1.9, z, 90.0, Vector3(2.2, 4.0, 0.3))
		k.text(c[2], str(s.place.d.name).get_slice(" ", 0).to_upper(), 0.42, Vector3(0, 5.55, -0.17), 2.4)
		k.text(c[1], "FUEL", 0.30, Vector3(0, 5.02, -0.17), 2.0)
		for i in 2:
			var kind: String = ["gas", "diesel"][i]
			var y := 4.16 - i * 0.92
			k.text("ink", ["REGULAR", "DIESEL"][i], 0.17, Vector3(0.74, y, -0.15), 0.95)
			k.box("gloss_black", Vector3(-1.2, y - 0.33, -0.15), Vector3(0.16, y + 0.33, -0.142), 0.0)
			k.text(["led_red", "led_green"][i], "%.2f" % Fuel.price(kind, id), 0.42, Vector3(-0.52, y, -0.156), 1.2)


## Notes one side of a pump down for whoever comes to use it. `foot` is the middle of the pump in the plan.
static func _face(s: Stage, foot: Vector3, yaw: float, kinds: Array, home: bool) -> void:
	var p := Pump.new()
	p.out = Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(yaw))
	p.at = s.place.at(foot.x, foot.y + 1.2, foot.z) + p.out * 0.26
	p.kinds = kinds
	p.home = home
	p.place = s.place
	var base := Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), s.place.at(foot.x, 0.0, foot.z))
	for kind: String in kinds:
		var where := kind if kind != "electric" else ("post" if home else "charger")
		var h := _hang(where)
		var mi := MeshInstance3D.new()
		mi.mesh = h[0]
		mi.transform = base
		mi.visibility_range_end = 70.0
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		s.root.add_child(mi)
		p.hung[kind] = mi
		p.from[kind] = base * (h[1] as Vector3)
	var l: Array = s.root.get_meta("pumps", [])
	l.append(p)
	s.root.set_meta("pumps", l)


static var _hung := {}


## A nozzle in its boot and the hose it hangs on, seen from the foot of its pump, and where that hose begins. One mesh
## of each for every pump there is.
static func _hang(where: String) -> Array:
	if _hung.has(where):
		return _hung[where]
	var kit := {}
	var hose := []
	match where:
		"gas", "diesel":
			var x := 0.38 if where == "gas" else -0.38
			var e := signf(x)
			Hardware.box(kit, "black" if where == "gas" else "w_green", Transform3D(Basis.IDENTITY, Vector3(x, 1.25, -0.302)), Vector3(0.024, 0.11, 0.034))
			Hardware.tube(kit, "bare", [Vector3(x, 1.15, -0.30), Vector3(x, 1.02, -0.285)], [0.012, 0.012], 10)
			hose = [Vector3(x, 1.34, -0.325), Vector3(x + e * 0.04, 0.95, -0.37), Vector3(x + e * 0.10, 0.60, -0.37), Vector3(x + e * 0.15, 0.44, -0.32), Vector3(x + e * 0.17, 0.52, -0.24), Vector3(x + e * 0.17, 1.0, -0.12), Vector3(x + e * 0.15, 1.74, -0.05)]
		"post":
			Hardware.box(kit, "blue", Transform3D(Basis.IDENTITY, Vector3(-0.565, 1.13, 0.11)), Vector3(0.035, 0.13, 0.05))
			hose = [Vector3(-0.57, 1.01, 0.11), Vector3(-0.63, 0.55, 0.06), Vector3(-0.62, 0.42, 0.10), Vector3(-0.58, 0.50, 0.19), Vector3(-0.505, 0.90, 0.215)]
		"charger":
			Hardware.box(kit, "blue", Transform3D(Basis.IDENTITY, Vector3(0, 1.08, -0.27)), Vector3(0.045, 0.10, 0.04))
			hose = [Vector3(0, 0.99, -0.28), Vector3(0.10, 0.50, -0.34), Vector3(0.17, 0.40, -0.34), Vector3(0.24, 0.48, -0.30), Vector3(0.28, 1.0, -0.225)]
	var rs := []
	rs.resize(hose.size())
	rs.fill(0.016)
	Hardware.tube(kit, "black", hose, rs, 8)
	_hung[where] = [Hardware.commit(kit), hose[-1]]
	return _hung[where]
