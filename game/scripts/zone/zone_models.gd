class_name ZoneModels
extends RefCounted
## What the work zone crew sets out, and its truck: signs on folding stands, drums, barricades, the STOP/SLOW paddle and the
## bed that carries them, with an attenuator behind. All built in code at real sizes, and each only once.

## What each is called: [in full, in a word].
const WORDS := {
	"end": ["END ROAD WORK", "END ROAD WORK"], "ahead": ["ROAD WORK AHEAD", "ROAD WORK AHEAD"], "right": ["RIGHT LANE CLOSED AHEAD", "RIGHT LANE CLOSED"], "shoulder": ["SHOULDER WORK", "SHOULDER WORK"],
	"onelane": ["ONE LANE ROAD AHEAD", "ONE LANE ROAD"], "flagger": ["Flagger symbol", "Flagger"], "merge": ["Lane ends symbol", "Lane ends"],
	"shiftl": ["Curve arrow, left", "Curve left"], "shiftr": ["Curve arrow, right", "Curve right"], "cross": ["SIDEWALK CLOSED AHEAD, CROSS HERE", "CROSS HERE"],
	"walk": ["SIDEWALK CLOSED barricade", "Barricade"], "cone": ["Cone", "Cone"], "drum": ["Drum", "Drum"], "paddle": ["STOP/SLOW paddle", "Paddle"],
}
static var _c := {}


static func word(k: String) -> String:
	return WORDS[k][0]


static func short(k: String) -> String:
	return WORDS[k][1]


## One of a kind, standing up.
static func thing(k: String) -> Node3D:
	match k:
		"cone": return WorkZone.cone()
		"drum": return _node("drum", 0.4)
		"walk": return _gate()
		"cross": return _notice()
	return WorkZone.sign_(k)


static func _node(k: String, dirt: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh(k)
	mi.set_instance_shader_parameter("dirt", dirt)
	return mi


static func mesh(k: String) -> ArrayMesh:
	if _c.has(k):
		return _c[k]
	var s := Solid.new()
	var bands := Solid.new()         # what throws headlights back
	match k:
		"drum":
			# A base of old tire, and a barrel with four bands.
			s.turned(Vector3.ZERO, Vector3.UP, [Vector2(0.0, 0.07), Vector2(0.36, 0.07), Vector2(0.36, 0.0)], "rubber", 24, true)
			var y := 0.05
			for q: Array in [[0.20, "#e8500a:0.5:0:0.6", 0.290], [0.15, "#e9e9e6:0.35:0:0.5", 0.278], [0.13, "#e8500a:0.5:0:0.6", 0.268], [0.15, "#e9e9e6:0.35:0:0.5", 0.258], [0.13, "#e8500a:0.5:0:0.6", 0.248], [0.15, "#e9e9e6:0.35:0:0.5", 0.238]]:
				bands.turned(Vector3.ZERO, Vector3.UP, [Vector2(q[2], y), Vector2(float(q[2]) - 0.006, y + float(q[0]))], q[1], 26, true)
				y += q[0]
			s.turned(Vector3.ZERO, Vector3.UP, [Vector2(0.232, y), Vector2(0.20, y + 0.03), Vector2(0.0, y + 0.03)], "#e8500a:0.5:0:0.6", 26, true)
			s.box(Vector3(0, y + 0.075, 0), Vector3(0.12, 0.045, 0.02), "#e8500a:0.5:0:0.6", 0.01)
		"gate":
			# As wide as a sidewalk, with a rail for a cane to find at the bottom and one for a hand on top.
			for y: float in [0.10, 0.62, 0.93]:
				bands.box(Vector3(0, y, 0), Vector3(0.86, 0.10 if y < 0.9 else 0.07, 0.014), "decal", 0.006)
				for i in 7:
					var x := -0.78 + i * 0.26
					var h := 0.10 if y < 0.9 else 0.07
					var l := PackedVector2Array([Vector2(x - 0.10, y - h), Vector2(x + 0.02, y - h), Vector2(x + 0.12, y + h), Vector2(x, y + h)])
					bands.wall(l, -0.0165, -0.0150, "#e8500a:0.4:0:0.5")
			for e: float in [-1.0, 1.0]:
				s.box(Vector3(e * 0.80, 0.50, 0.03), Vector3(0.022, 0.50, 0.022), "steel", 0.006)
				s.box(Vector3(e * 0.80, 0.02, 0.0), Vector3(0.03, 0.02, 0.34), "steel", 0.006)
		"paddle":
			# Its staff, which is held.
			s.rod(Vector3(0, -0.22, 0), Vector3(0, -1.05, 0), 0.014, "decal", 10)
			s.rod(Vector3(0, -0.62, 0), Vector3(0, -0.92, 0), 0.018, "rubber", 10)
		"bed": _bed(s)
		"tma": _cushion(s)
		"roll", "roll_white":
			s.tube([Vector3(0, -0.42, 0), Vector3(0, 0.42, 0)], 0.055, "#ef6a0c:0.5" if k == "roll" else "decal", 12)
			s.rod(Vector3(0, -0.46, 0.03), Vector3(0, 0.46, 0.03), 0.012, "steel", 6)
	_c[k] = s.banded(bands) if bands.v else s.mesh()
	return _c[k]


## The barricade over a sidewalk, with its sign.
static func _gate() -> Node3D:
	var n := Node3D.new()
	n.add_child(_node("gate", 0.35))
	n.add_child(_read("R9-9", 1.24, 0.0))
	return n


## The sign for the corner, on the same stand as the others. Its arrow points across the street: see `across`.
static func _notice() -> Node3D:
	var n := WorkZone.stand()
	var f := _read("R9-11:L", 1.67, -0.024)
	f.name = "face"
	n.add_child(f)
	return n


## Which of the two it has to be, by where the street is for whoever reads it.
static func across(n: Node3D, right: bool) -> void:
	(n.get_node("face") as MeshInstance3D).mesh = SignBoard.sign_mesh("R9-11:R" if right else "R9-11:L", Vector2.ZERO, 0.2)


## A sign that is read from -Z.
static func _read(code: String, y: float, z: float) -> MeshInstance3D:
	var f := SignBoard.sign_(code, Vector2.ZERO, 0.2)
	f.position = Vector3(0, y, z - 0.004)
	f.rotation.y = PI
	return f


## The paddle, 18 in wide on a staff: STOP looks along -Z and SLOW along +Z.
static func paddle() -> Node3D:
	var n := Node3D.new()
	n.add_child(_node("paddle", 0.15))
	n.add_child(SignBoard.node("paddle", func(b: SignBoard) -> void: b.paddle(0.4572, 0.15)))
	return n


# ---------------------------------------------------------------- the truck

static func _bed(s: Solid) -> void:
	RoadModels.under(s, RoadModels.P.axles[1], 3.05, -0.20)
	var w := 1.16
	s.span(Vector3(-w, 1.02, -0.98), Vector3(w, 1.09, 3.08), "worn", 0.01)
	for e: float in [-1.0, 1.0]:
		s.span(Vector3(minf(e * w, e * (w - 0.05)), 0.94, -0.98), Vector3(maxf(e * w, e * (w - 0.05)), 1.09, 3.08), "orange", 0.01)
		var arc := []
		for i in 11:
			var a := lerpf(0.25, PI - 0.25, i / 10.0)
			arc.append(Vector2(1.45 + cos(a) * 0.63, 0.40 + sin(a) * 0.60))
		s.sheet(arc, minf(e * 0.62, e * 1.13), maxf(e * 0.62, e * 1.13), 0.012, "black")
	# Headboard, with its rail.
	s.span(Vector3(-w, 1.09, -1.02), Vector3(w, 2.05, -0.96), "orange", 0.012)
	for i in 5:
		s.span(Vector3(-0.95 + i * 0.44, 1.18, -0.97), Vector3(-0.83 + i * 0.44, 1.98, -0.945), "orange", 0.01)
	s.tube([Vector3(-w + 0.04, 2.0, -0.99), Vector3(-w + 0.04, 2.40, -0.99), Vector3(w - 0.04, 2.40, -0.99), Vector3(w - 0.04, 2.0, -0.99)], 0.024, "steel", 10)
	# The rack for the signs, down the curb side: a slot for each.
	for y: float in [1.16, 1.78]:
		s.rod(Vector3(0.62, y, -0.90), Vector3(0.62, y, 2.60), 0.018, "steel", 8)
		s.rod(Vector3(1.02, y, -0.90), Vector3(1.02, y, 2.60), 0.018, "steel", 8)
	for i in 10:
		var z := -0.90 + i * 0.389
		for y: float in [1.16, 1.78]:
			s.rod(Vector3(0.62, y, z), Vector3(1.02, y, z), 0.012, "steel", 6)
		s.rod(Vector3(0.62, 1.09, z), Vector3(0.62, 1.78, z), 0.014, "steel", 6)
	# The well for cones and the pen for drums, on the other side.
	for z: float in [-0.60, 0.05, 0.70, 2.02]:
		s.rod(Vector3(-1.08, 1.45, z), Vector3(-0.52, 1.45, z), 0.016, "steel", 8)
	for x: float in [-1.08, -0.52]:
		s.rod(Vector3(x, 1.45, -0.60), Vector3(x, 1.45, 2.02), 0.016, "steel", 8)
		for z: float in [-0.60, 0.70, 2.02]:
			s.rod(Vector3(x, 1.09, z), Vector3(x, 1.45, z), 0.016, "steel", 8)
	for x: float in [-0.75, 0.75]:
		s.rod(Vector3(x, 1.09, 2.93), Vector3(x, 1.70, 2.93), 0.028, "steel", 8)
	# The hinge the attenuator hangs on, bumper, and tape.
	s.span(Vector3(-0.9, 0.46, 3.04), Vector3(0.9, 0.70, 3.16), "frame", 0.012)
	s.span(Vector3(-w, 0.72, 3.04), Vector3(w, 0.92, 3.10), "black", 0.015)
	for i in 10:
		s.span(Vector3(-1.10 + i * 0.22, 0.86, 3.102), Vector3(-0.99 + i * 0.22, 0.91, 3.105), "red", 0.0)
		s.span(Vector3(-0.99 + i * 0.22, 0.86, 3.102), Vector3(-0.88 + i * 0.22, 0.91, 3.105), "decal", 0.0)


## One half of the cushion behind it, lying flat: from its hinge back along +Z.
static func _cushion(s: Solid) -> void:
	s.span(Vector3(-1.10, -0.18, 0.04), Vector3(1.10, 0.36, 1.33), "yellow", 0.05)
	for z: float in [0.45, 0.88]:
		s.span(Vector3(-1.115, -0.19, z), Vector3(1.115, 0.37, z + 0.03), "black", 0.004)
	for q: Array in [[1.331, 1.335], [0.036, 0.032]]:
		for i in 5:
			var x := -0.98 + i * 0.40
			s.wall(PackedVector2Array([Vector2(x, -0.14), Vector2(x + 0.20, -0.14), Vector2(x + 0.36, 0.32), Vector2(x + 0.16, 0.32)]), q[0], q[1], "black")
	for e: float in [-1.0, 1.0]:
		s.span(Vector3(minf(e * 0.5, e * 0.6), -0.10, -0.06), Vector3(maxf(e * 0.5, e * 0.6), 0.10, 0.08), "steel", 0.01)
