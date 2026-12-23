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
		"flagger", "merge", "shiftl", "shiftr":
			var n := WorkZone.sign_("")
			var f := _node("face_" + k, 0.2)
			f.scale = Vector3(0.75, 0.75, 1.0)       # drawn for a 48 in sign, shown on a 36 in one
			f.position.y = 1.30 * 0.25
			n.add_child(f)
			return n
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
	match k:
		"drum":
			# A base of old tire, and a barrel with four bands.
			s.turned(Vector3.ZERO, Vector3.UP, [Vector2(0.0, 0.07), Vector2(0.36, 0.07), Vector2(0.36, 0.0)], "rubber", 24, true)
			var y := 0.05
			for q: Array in [[0.20, "#e8500a:0.5:0:0.6", 0.290], [0.15, "#e9e9e6:0.35:0:0.5", 0.278], [0.13, "#e8500a:0.5:0:0.6", 0.268], [0.15, "#e9e9e6:0.35:0:0.5", 0.258], [0.13, "#e8500a:0.5:0:0.6", 0.248], [0.15, "#e9e9e6:0.35:0:0.5", 0.238]]:
				s.turned(Vector3.ZERO, Vector3.UP, [Vector2(q[2], y), Vector2(float(q[2]) - 0.006, y + float(q[0]))], q[1], 26, true)
				y += q[0]
			s.turned(Vector3.ZERO, Vector3.UP, [Vector2(0.232, y), Vector2(0.20, y + 0.03), Vector2(0.0, y + 0.03)], "#e8500a:0.5:0:0.6", 26, true)
			s.box(Vector3(0, y + 0.075, 0), Vector3(0.12, 0.045, 0.02), "#e8500a:0.5:0:0.6", 0.01)
		"gate":
			# As wide as a sidewalk, with a rail for a cane to find at the bottom and one for a hand on top.
			for y: float in [0.10, 0.62, 0.93]:
				s.box(Vector3(0, y, 0), Vector3(0.86, 0.10 if y < 0.9 else 0.07, 0.014), "decal", 0.006)
				for i in 7:
					var x := -0.78 + i * 0.26
					var h := 0.10 if y < 0.9 else 0.07
					var l := PackedVector2Array([Vector2(x - 0.10, y - h), Vector2(x + 0.02, y - h), Vector2(x + 0.12, y + h), Vector2(x, y + h)])
					s.wall(l, -0.0165, -0.0150, "#e8500a:0.4:0:0.5")
			for e: float in [-1.0, 1.0]:
				s.box(Vector3(e * 0.80, 0.50, 0.03), Vector3(0.022, 0.50, 0.022), "steel", 0.006)
				s.box(Vector3(e * 0.80, 0.02, 0.0), Vector3(0.03, 0.02, 0.34), "steel", 0.006)
		"paddle":
			# Its staff is held; STOP looks along -Z and SLOW along +Z.
			var o := PackedVector2Array()
			var i := PackedVector2Array()
			for a in 8:
				var t := TAU * (a + 0.5) / 8.0
				o.append(Vector2(cos(t), sin(t)) * 0.248)
				i.append(Vector2(cos(t), sin(t)) * 0.232)
			s.wall(o, -0.004, 0.004, "decal")
			s.wall(i, -0.0050, -0.0045, "#b01016:0.4:0:0.3")
			s.wall(o, 0.0042, 0.0046, "black")
			s.wall(PackedVector2Array([Vector2(0, -0.225), Vector2(0.225, 0), Vector2(0, 0.225), Vector2(-0.225, 0)]), 0.0050, 0.0055, "#ef6a0c:0.42:0:0.3")
			s.rod(Vector3(0, -0.22, 0), Vector3(0, -1.05, 0), 0.014, "decal", 10)
			s.rod(Vector3(0, -0.62, 0), Vector3(0, -0.92, 0), 0.018, "rubber", 10)
		"face_flagger":
			_front(s)
			s.turned(Vector3(0, 1.60, -0.027), Vector3.FORWARD, [Vector2(0.055, 0.0), Vector2(0.055, 0.002), Vector2(0.0, 0.002)], "black", 18, true)
			_bar(s, Vector2(0, 1.51), Vector2(0, 1.25), 0.085)
			_bar(s, Vector2(0.03, 1.27), Vector2(0.07, 1.00), 0.036)
			_bar(s, Vector2(-0.03, 1.27), Vector2(-0.07, 1.00), 0.036)
			_bar(s, Vector2(0.06, 1.49), Vector2(0.23, 1.42), 0.026)
			_bar(s, Vector2(-0.06, 1.49), Vector2(-0.17, 1.36), 0.026)
			_bar(s, Vector2(0.23, 1.20), Vector2(0.23, 1.56), 0.014)
			_bar(s, Vector2(0.23, 1.46), Vector2(0.23, 1.58), 0.075)
		"face_merge":
			# The lane on the right runs out. Who reads it looks along +Z, so their right is -X.
			_front(s)
			_bar(s, Vector2(0.13, 1.02), Vector2(0.13, 1.60), 0.026)
			_bar(s, Vector2(-0.18, 1.02), Vector2(-0.18, 1.18), 0.026)
			_bar(s, Vector2(-0.18, 1.18), Vector2(-0.02, 1.42), 0.026)
			_bar(s, Vector2(-0.02, 1.42), Vector2(-0.02, 1.60), 0.026)
			_bar(s, Vector2(0.055, 1.04), Vector2(0.055, 1.14), 0.012)
			_bar(s, Vector2(0.055, 1.22), Vector2(0.055, 1.32), 0.012)
		"face_shiftl", "face_shiftr":
			var e := 1.0 if k == "face_shiftl" else -1.0
			_front(s)
			_bar(s, Vector2(-0.10 * e, 1.00), Vector2(-0.10 * e, 1.20), 0.045)
			_bar(s, Vector2(-0.10 * e, 1.19), Vector2(0.10 * e, 1.36), 0.045)
			_bar(s, Vector2(0.10 * e, 1.34), Vector2(0.10 * e, 1.50), 0.045)
			var head := PackedVector2Array([Vector2(0.10 * e - 0.10, 1.48), Vector2(0.10 * e + 0.10, 1.48), Vector2(0.10 * e, 1.63)])
			s.wall(head, -0.0275, -0.0265, "black")
		"bed": _bed(s)
		"tma": _cushion(s)
		"roll", "roll_white":
			s.tube([Vector3(0, -0.42, 0), Vector3(0, 0.42, 0)], 0.055, "#ef6a0c:0.5" if k == "roll" else "decal", 12)
			s.rod(Vector3(0, -0.46, 0.03), Vector3(0, 0.46, 0.03), 0.012, "steel", 6)
	_c[k] = s.mesh()
	return _c[k]


static func _front(s: Solid) -> void:
	s.at = Transform3D.IDENTITY


## A black stroke on the face of a sign.
static func _bar(s: Solid, a: Vector2, b: Vector2, half: float) -> void:
	var d := (b - a).normalized()
	var o := Vector2(-d.y, d.x) * half
	var l := PackedVector2Array([a - o, b - o, b + o, a + o])
	if not Solid.ccw(l):
		l.reverse()
	s.wall(l, -0.0275, -0.0265, "black")


## The barricade over a sidewalk, with its sign.
static func _gate() -> Node3D:
	var n := Node3D.new()
	n.add_child(_node("gate", 0.35))
	_white(n, ["SIDEWALK", "CLOSED"], 1.24)
	return n


## The sign for the corner, on the same stand as the others.
static func _notice() -> Node3D:
	var n := Node3D.new()
	WorkZone.sign_("").free()      # makes the stand, the first time
	var mi := MeshInstance3D.new()
	mi.mesh = WorkZone._meshes.stand
	mi.set_instance_shader_parameter("dirt", 0.3)
	n.add_child(mi)
	_white(n, ["SIDEWALK CLOSED", "AHEAD", "CROSS HERE"], 1.35)
	return n


static func _white(n: Node3D, words: Array, y: float) -> void:
	var h := 0.11 * words.size() + 0.10
	var root := Node3D.new()
	root.position = Vector3(0, y, -0.03)
	root.rotation.y = PI
	n.add_child(root)
	SignArt.plate(root, 0.76, h, Color(0.93, 0.93, 0.91), Color(0.03, 0.03, 0.03))
	for i in words.size():
		SignArt.text(root, words[i], 0.075, Color(0.03, 0.03, 0.03), Vector3(0, ((words.size() - 1) / 2.0 - i) * 0.11, 0.005), 0.68)


## The paddle with its two words.
static func paddle() -> Node3D:
	var n := Node3D.new()
	n.add_child(_node("paddle", 0.15))
	SignArt.text(n, "STOP", 0.155, Color(0.95, 0.95, 0.94), Vector3(0, 0, -0.0062), 0.40, true)
	SignArt.text(n, "SLOW", 0.105, Color(0.03, 0.03, 0.03), Vector3(0, 0, 0.0067), 0.32)
	return n


# ---------------------------------------------------------------- the truck

static func _bed(s: Solid) -> void:
	var p: Dictionary = RoadModels.P
	TrashModels._chassis(s, p, 3.05)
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
