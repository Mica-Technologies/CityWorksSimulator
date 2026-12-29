class_name ButtonArt
extends RefCounted
## The push buttons at crosswalks and the signs over them, as meshes. Each kind is one with its colours in it, made once
## and shared by all that look alike: one draw for the button and its sign together, and a plain one from farther away.
## In its own space: +Z out from the pole toward whoever presses, Y up, the button at the origin on the pole's face.

const NEAR := 13.0
const FAR := 85.0

## Colours as they look on a screen; alpha 0 for bare metal.
const WHITE := Color(0.93, 0.93, 0.91)
const INK := Color(0.03, 0.03, 0.03)
const ORANGE := Color(0.95, 0.40, 0.10)
const BLACK := Color(0.10, 0.10, 0.105)
const YELLOW := Color(0.90, 0.68, 0.08)
const GREEN := Color(0.09, 0.22, 0.17)
const CAST := Color(0.56, 0.57, 0.56, 0.5)
const RECESS := Color(0.36, 0.37, 0.37, 0.6)      # between raised letters, where the dirt stays
const WORN := Color(0.74, 0.75, 0.74, 0.5)        # and on top of them, where hands and rain do not let it
const STEEL := Color(0.80, 0.81, 0.81, 0.0)
const LAMP := Color(0.35, 0.04, 0.04)

static var _made := {}
static var _letters := {}
static var _mat: ShaderMaterial


static func material() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = load("res://shaders/push_button.gdshader")
	return _mat


static func mesh(b: Dictionary, right: bool, far := false) -> ArrayMesh:
	var key := "%s %s %s %s %s" % [b.kind, b.colour, b.touchless, right, far]
	if not _made.has(key):
		var m := Maker.new()
		m.far = far
		_unit(m, b, right)
		_made[key] = m.done()
	return _made[key]


## Hangs a button on a pole. Returns what is drawn near by, whose lamp can be lit.
static func hang(root: Node3D, b: Dictionary, right: bool, out: Vector3, r: float) -> MeshInstance3D:
	var near: MeshInstance3D
	for far: bool in [false, true]:
		var mi := MeshInstance3D.new()
		mi.mesh = mesh(b, right, far)
		mi.material_override = material()
		mi.transform = Transform3D(Basis.looking_at(-out, Vector3.UP), Vector3(0, b.up, 0) + out * r)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_begin = NEAR if far else 0.0
		mi.visibility_range_end = FAR if far else NEAR
		root.add_child(mi)
		if not far:
			near = mi
	return near


static func _unit(m: Maker, b: Dictionary, right: bool) -> void:
	var body: Color = YELLOW if b.colour == "yellow" else BLACK
	var above := 0.07            # where the sign begins
	var z := 0.012               # and how far out it is
	match b.kind:
		"cast":
			above = 0.058
			m.disc(Vector2(0, 0), 0.050, 0.044, -0.02, 0.018, CAST)
			m.disc(Vector2(0, 0), 0.030, 0.026, 0.018, 0.027, CAST)
			m.dome(Vector2(0, 0), 0.017, 0.013, 0.027, STEEL)
		"dome":
			m.disc(Vector2(0, 0), 0.050, 0.044, -0.02, 0.018, CAST)
			m.disc(Vector2(0, 0), 0.030, 0.026, 0.018, 0.027, CAST)
			m.dome(Vector2(0, 0), 0.017, 0.013, 0.027, STEEL)
		"flat":
			above = 0.082
			m.disc(Vector2(0, 0), 0.066, 0.060, -0.02, 0.026, GREEN)
			m.disc(Vector2(0, 0), 0.040, 0.039, 0.026, 0.033, STEEL)
			for a in 4:
				var q := Vector2.from_angle(PI / 4.0 + a * PI / 2.0) * 0.051
				m.disc(q, 0.0045, 0.004, 0.026, 0.0285, STEEL)
			m.disc(Vector2(0, 0.0505), 0.004, 0.003, 0.026, 0.030, LAMP, true)
		"large":
			above = 0.085
			m.slab(_rounded(Vector2.ZERO, Vector2(0.045, 0.055), 0.01), -0.02, 0.022, BLACK)
			m.disc(Vector2(0, 0), 0.068, 0.062, 0.022, 0.044, GREEN)
			m.dome(Vector2(0, 0), 0.044, 0.016, 0.044, YELLOW)
		"drop":
			above = 0.095
			z = 0.016
			m.slab(_drop(0.062, 0.036, 0.115), -0.02, 0.040, body)
			m.slab(_drop(0.056, 0.030, 0.115), 0.040, 0.048, body)
			m.disc(Vector2(0, 0), 0.041, 0.040, 0.048, 0.054, BLACK if b.colour == "yellow" else INK)
			m.arrow(Vector2.ZERO, 0.066, right, 0.0575, WHITE, 0.054)
			m.disc(Vector2(0, 0.050), 0.0045, 0.004, 0.048, 0.0505, LAMP, true)
			_speaker(m, Vector2(0, -0.108), 0.048)
			m.slab(_rounded(Vector2(0, 0.075), Vector2(0.03, 0.05), 0.004), -0.02, 0.012, BLACK)
		"slab":
			# One housing 5 in wide and 14 in tall: the sign is the face of its upper part.
			above = 0.078
			z = 0.044
			m.slab(_rounded(Vector2(0, 0.130), Vector2(0.0635, 0.215), 0.022), 0.0, 0.042, body)
			m.slab(_rounded(Vector2(0, 0.130), Vector2(0.025, 0.19), 0.004), -0.03, 0.0, BLACK)
			m.slab(PackedVector2Array([Vector2(-0.040, -0.072), Vector2(0.040, -0.072), Vector2(0.056, -0.050), Vector2(0.056, 0.048), Vector2(0.036, 0.070), Vector2(-0.036, 0.070), Vector2(-0.056, 0.048), Vector2(-0.056, -0.050)]), 0.042, 0.050, body)
			m.slab(_rounded(Vector2(0, -0.096), Vector2(0.0635, 0.013), 0.006), -0.002, 0.045, BLACK)
			m.disc(Vector2(0, 0.012), 0.039, 0.038, 0.050, 0.056, INK)
			m.arrow(Vector2(0, 0.012), 0.062, right, 0.0595, WHITE, 0.056)
			m.disc(Vector2(0, -0.044), 0.0045, 0.004, 0.050, 0.0525, LAMP, true)
			if not m.far:
				for s: float in [-1.0, 1.0]:
					for i in 5:
						m.box(Vector3(s * 0.0636, 0.055 + i * 0.011, 0.020), Vector3(0.0006, 0.003, 0.013), INK)
			if b.touchless:
				# Two small windows beside the lamp, and a hand with waves over it.
				for s: float in [-1.0, 1.0]:
					m.flat(_rounded(Vector2(s * 0.020, -0.044), Vector2(0.007, 0.004), 0.001), 0.0506, INK)
				m.symbol("hand", Vector2(0.0, -0.0605), 0.010, 0.0506, INK)
				for s: float in [-1.0, 1.0]:
					for i in 2:
						m.limb(Vector2(s * (0.011 + i * 0.006), -0.067), Vector2(s * (0.011 + i * 0.006), -0.054), 0.0011, 0.0011, 0.0506, INK)
	var size := size_of(PushButtons.sign_of(b))
	_sign(m, PushButtons.sign_of(b), Vector2(0, above + size.y / 2.0), z, right)
	if b.kind != "slab":
		# What holds the sign to the pole.
		for y: float in [0.06, size.y - 0.06]:
			m.box(Vector3(0, above + y, z / 2.0 - 0.012), Vector3(0.030, 0.012, z / 2.0 + 0.011), CAST)


## Width and height of a sign in metres.
static func size_of(sign_: String) -> Vector2:
	match sign_:
		"plaque": return Vector2(7.5, 12.0) * 0.0254
		"R10-3e": return Vector2(9.0, 15.0) * 0.0254
	return Vector2(9.0, 12.0) * 0.0254


static func _speaker(m: Maker, c: Vector2, z: float) -> void:
	if m.far:
		return
	for i in 7:
		var q := c if i == 0 else c + Vector2.from_angle(i * TAU / 6.0) * 0.011
		m.flat(_circle(q, 0.0028, 8), z + 0.0006, INK)


static func _sign(m: Maker, what: String, c: Vector2, z: float, right: bool) -> void:
	var h := size_of(what) / 2.0
	if what == "plaque":
		_plaque(m, c, h, z, right)
		return
	m.slab(_rounded(c, h, 0.018), z, z + 0.003, INK, 1.0)
	z += 0.0034
	m.flat(_rounded(c, h - Vector2(0.004, 0.004), 0.0145), z, WHITE, 1.0)
	z += 0.0005
	var row := func(t: String, cap: float, y: float, x := 0.0, wide := 0.0) -> void:
		m.text(t, cap, c + Vector2(x, y), z, INK, wide if wide > 0.0 else h.x * 1.82)
	var on := func(symbol: String, at_: Vector2, half: float, col: Color) -> void:
		m.flat(_rounded(c + at_, Vector2(half * 0.78, half), 0.003), z, INK, 1.0)
		m.symbol(symbol, c + at_, half * 0.92, z + 0.0005, col)
	if what == "wave":
		row.call("PUSH OR WAVE", 0.0205, 0.121)
		row.call("AT BUTTON FOR", 0.0205, 0.090)
		on.call("walk", Vector2(0, 0.006), 0.062, WHITE)
		m.arrow(c + Vector2(0, -0.104), 0.15, right, z, INK, -1.0, true)
		return
	if what == "R10-3":
		row.call("PUSH BUTTON", 0.0235, 0.118)
		row.call("FOR", 0.0235, 0.082)
		on.call("walk", Vector2(0, -0.004), 0.062, WHITE)
		m.arrow(c + Vector2(0, -0.108), 0.15, right, z, INK, -1.0, true)
		return
	# Four panels: what each of the three signs means, and what to do.
	for y: float in [0.104, -0.010, -0.074]:
		m.flat(PackedVector2Array([c + Vector2(-h.x + 0.006, y - 0.0009), c + Vector2(h.x - 0.006, y - 0.0009), c + Vector2(h.x - 0.006, y + 0.0009), c + Vector2(-h.x + 0.006, y + 0.0009)]), z, INK, 1.0)
	on.call("walk", Vector2(-0.077, 0.144), 0.033, WHITE)
	row.call("START CROSSING", 0.0135, 0.156, 0.030, 0.140)
	row.call("Watch For", 0.0105, 0.136, 0.030, 0.140)
	row.call("Vehicles", 0.0105, 0.120, 0.030, 0.140)
	on.call("hand", Vector2(-0.077, 0.074), 0.024, ORANGE)
	row.call("FLASHING", 0.0062, 0.0435, -0.077, 0.050)
	row.call("DON'T START", 0.0135, 0.091, 0.030, 0.140)
	row.call("Finish Crossing", 0.0095, 0.073, 0.030, 0.140)
	row.call("If Started", 0.0095, 0.058, 0.030, 0.140)
	m.flat(_rounded(c + Vector2(-0.077, 0.016), Vector2(0.022, 0.015), 0.003), z, INK, 1.0)
	m.text("12", 0.019, c + Vector2(-0.077, 0.016), z + 0.0005, ORANGE, 0.036)
	row.call("TIME REMAINING", 0.0105, 0.026, 0.030, 0.140)
	row.call("To Finish Crossing", 0.0085, 0.010, 0.030, 0.140)
	on.call("hand", Vector2(-0.077, -0.037), 0.022, ORANGE)
	row.call("STEADY", 0.0062, -0.0665, -0.077, 0.050)
	row.call("DON'T CROSS", 0.0135, -0.042, 0.030, 0.140)
	row.call("TO CROSS", 0.0165, -0.094)
	m.arrow(c + Vector2(0, -0.127), 0.125, right, z, INK, -1.0, true)
	row.call("PUSH BUTTON", 0.0165, -0.164)


## The plaque of an old signal: one bare casting with a rim, three panels, and an arrow across the street under them. The
## letters and symbols stand out of it and are worn bright.
static func _plaque(m: Maker, c: Vector2, h: Vector2, z: float, right: bool) -> void:
	m.slab(_rounded(c, h, 0.012), z - 0.006, z + 0.003, CAST)
	z += 0.0034
	var up := z + 0.0016
	for q: Array in [[0.103, 0.042], [0.013, 0.042], [-0.069, 0.034], [-0.127, 0.018]]:
		m.flat(_rounded(c + Vector2(0, q[0]), Vector2(h.x - 0.006, q[1]), 0.005), z, RECESS)
	var row := func(t: String, cap: float, y: float) -> void:
		m.text(t, cap, c + Vector2(0.028, y), up, WORN, 0.118)
	for q: Array in [["walk", 0.103, 0.034], ["hand", 0.013, 0.034], ["hand", -0.069, 0.027]]:
		m.symbol(q[0], c + Vector2(-0.062, q[1]), q[2], up, WORN)
	row.call("CROSS", 0.017, 0.117)
	row.call("WITH CAUTION", 0.0125, 0.090)
	row.call("DO NOT START", 0.0125, 0.034)
	row.call("CONTINUE IF", 0.0095, 0.011)
	row.call("IN CROSSWALK", 0.0095, -0.006)
	row.call("DO NOT CROSS", 0.0125, -0.069)
	m.arrow(c + Vector2(0, -0.127), 0.12, right, up, WORN, z, true)


static func _circle(c: Vector2, r: float, n: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in n:
		out.append(c + Vector2.from_angle(TAU * i / n) * r)
	return out


## A plate with round corners, its middle at c.
static func _rounded(c: Vector2, h: Vector2, r: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for k in 4:
		var s: Vector2 = [Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1), Vector2(1, -1)][k]
		for i in 5:
			out.append(c + s * (h - Vector2(r, r)) + Vector2.from_angle((k + i / 4.0) * PI / 2.0) * r)
	return out


## Round and wide at the button, round and narrow `deep` below it.
static func _drop(r: float, foot: float, deep: float) -> PackedVector2Array:
	var a := asin((r - foot) / deep)
	var out := PackedVector2Array()
	for i in 15:
		out.append(Vector2.from_angle(lerpf(-a, PI + a, i / 14.0)) * r)
	for i in 9:
		out.append(Vector2(0, -deep) + Vector2.from_angle(lerpf(PI + a, TAU - a, i / 8.0)) * foot)
	return out


## Puts a mesh together: corners with their own normals and colours. UV.x is 1 on the lamp, UV.y on what throws light back.
class Maker:
	var far := false                 # the plain one: no letters, only where they stand
	var _p := PackedVector3Array()
	var _n := PackedVector3Array()
	var _c := PackedColorArray()
	var _u := PackedVector2Array()

	func tri(a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3, col: Color, uv := Vector2.ZERO) -> void:
		var x := (c - a).cross(b - a)
		if x.length_squared() < 1.0e-18:
			return
		# Seen from outside, the corners go clockwise.
		var turned := x.dot(na + nb + nc) < 0.0
		for q: Array in ([[a, na], [c, nc], [b, nb]] if turned else [[a, na], [b, nb], [c, nc]]):
			_p.append(q[0])
			_n.append(q[1])
			_c.append(col)
			_u.append(uv)

	func flat(o: PackedVector2Array, z: float, col: Color, back := 0.0, lamp := false) -> void:
		var n := Vector3(0, 0, 1)
		for i in range(1, o.size() - 1):
			tri(Vector3(o[0].x, o[0].y, z), Vector3(o[i].x, o[i].y, z), Vector3(o[i + 1].x, o[i + 1].y, z), n, n, n, col, Vector2(1.0 if lamp else 0.0, back))

	## Sides from one outline to another with as many corners.
	func _sides(a: PackedVector2Array, b: PackedVector2Array, z0: float, z1: float, col: Color, round_: bool, uv := Vector2.ZERO) -> void:
		var mid := Vector2.ZERO
		for q in a:
			mid += q / a.size()
		for i in a.size():
			var j := (i + 1) % a.size()
			var e := (a[j] - a[i]).orthogonal().normalized()
			if e.dot(a[i] - mid) < 0.0:
				e = -e
			var n0 := Vector3(e.x, e.y, 0)
			var n1 := n0
			if round_:
				var p := (a[i] - mid).normalized()
				var q := (a[j] - mid).normalized()
				n0 = Vector3(p.x, p.y, 0)
				n1 = Vector3(q.x, q.y, 0)
			var v := [Vector3(a[i].x, a[i].y, z0), Vector3(a[j].x, a[j].y, z0), Vector3(b[j].x, b[j].y, z1), Vector3(b[i].x, b[i].y, z1)]
			tri(v[0], v[1], v[2], n0, n1, n1, col, uv)
			tri(v[0], v[2], v[3], n0, n1, n0, col, uv)

	func slab(o: PackedVector2Array, z0: float, z1: float, col: Color, back := 0.0) -> void:
		_sides(o, o, z0, z1, col, false, Vector2(0, back))
		flat(o, z1, col, back)

	func disc(c: Vector2, r0: float, r1: float, z0: float, z1: float, col: Color, lamp := false) -> void:
		if far and r0 < 0.01:
			return
		var n := 10 if far or r0 < 0.01 else 28
		_sides(ButtonArt._circle(c, r0, n), ButtonArt._circle(c, r1, n), z0, z1, col, true, Vector2(1.0 if lamp else 0.0, 0.0))
		flat(ButtonArt._circle(c, r1, n), z1, col, 0.0, lamp)

	func dome(c: Vector2, r: float, h: float, z: float, col: Color) -> void:
		var n := 10 if far else 24
		var rows := 2 if far else 6
		var at_ := func(i: int, k: int) -> Array:
			var a := TAU * i / n
			var b := PI / 2.0 * k / rows
			var d := Vector3(cos(a) * cos(b), sin(a) * cos(b), sin(b))
			return [Vector3(c.x, c.y, z) + d * Vector3(r, r, h), (d / Vector3(r, r, h)).normalized()]
		for k in rows:
			for i in n:
				var a: Array = at_.call(i, k)
				var b: Array = at_.call(i + 1, k)
				var e: Array = at_.call(i + 1, k + 1)
				var f: Array = at_.call(i, k + 1)
				tri(a[0], b[0], e[0], a[1], b[1], e[1], col)
				tri(a[0], e[0], f[0], a[1], e[1], f[1], col)

	func box(c: Vector3, h: Vector3, col: Color) -> void:
		for k in 3:
			for s: float in [1.0, -1.0]:
				var n := Vector3.ZERO
				n[k] = s
				var u := Vector3.ZERO
				u[(k + 1) % 3] = h[(k + 1) % 3]
				var v := Vector3.ZERO
				v[(k + 2) % 3] = h[(k + 2) % 3]
				var m := c + n * h[k]
				tri(m - u - v, m + u - v, m + u + v, n, n, n, col)
				tri(m - u - v, m + u + v, m - u + v, n, n, n, col)

	## A stroke that narrows from ra to rb, with round ends.
	func limb(a: Vector2, b: Vector2, ra: float, rb: float, z: float, col: Color) -> void:
		var way := (b - a).angle() if a.distance_squared_to(b) > 1.0e-12 else 0.0
		var o := PackedVector2Array()
		var n := 3 if far else 7
		for i in n:
			o.append(a + Vector2.from_angle(way + lerpf(PI * 0.5, PI * 1.5, float(i) / (n - 1))) * ra)
		for i in n:
			o.append(b + Vector2.from_angle(way + lerpf(-PI * 0.5, PI * 0.5, float(i) / (n - 1))) * rb)
		flat(o, z, col, 1.0)

	## The hand or the walking person, `half` as tall. From farther away every other corner of its curves will do.
	func symbol(name_: String, c: Vector2, half: float, z: float, col: Color) -> void:
		var n := Vector3(0, 0, 1)
		for whole in WalkSymbols.outlines(name_):
			var o := PackedVector2Array()
			for i in whole.size():
				var before := (whole[i] - whole[i - 1]).normalized()
				var after := (whole[(i + 1) % whole.size()] - whole[i]).normalized()
				if not far or i % 2 == 0 or before.dot(after) < 0.8:
					o.append(c + whole[i] * half)
			var ix := Geometry2D.triangulate_polygon(o)
			for i in range(0, ix.size(), 3):
				tri(Vector3(o[ix[i]].x, o[ix[i]].y, z), Vector3(o[ix[i + 1]].x, o[ix[i + 1]].y, z), Vector3(o[ix[i + 2]].x, o[ix[i + 2]].y, z), n, n, n, col, Vector2(0, 1))

	## An arrow to the right or the left; raised from `foot` where that is given.
	func arrow(c: Vector2, length: float, right: bool, z: float, col: Color, foot := -1.0, slim := false) -> void:
		var s := 1.0 if right else -1.0
		var l := length / 2.0
		var shaft := PackedVector2Array([c + Vector2(-l * s, -l * 0.17), c + Vector2(l * 0.25 * s, -l * 0.17), c + Vector2(l * 0.25 * s, l * 0.17), c + Vector2(-l * s, l * 0.17)])
		var head := PackedVector2Array([c + Vector2(l * 0.2 * s, -l * 0.52), c + Vector2(l * s, 0), c + Vector2(l * 0.2 * s, l * 0.52)])
		if slim:
			# The arrow of the signs, which is the same on all of them.
			shaft = PackedVector2Array([c + Vector2(-l * s, -l * 0.097), c + Vector2(l * 0.65 * s, -l * 0.097), c + Vector2(l * 0.65 * s, l * 0.097), c + Vector2(-l * s, l * 0.097)])
			head = PackedVector2Array([c + Vector2(l * 0.58 * s, -l * 0.26), c + Vector2(l * s, 0), c + Vector2(l * 0.58 * s, l * 0.26)])
		for o: PackedVector2Array in [shaft, head]:
			if foot >= 0.0:
				slab(o, foot, z, col)
			else:
				flat(o, z, col, 1.0)

	func text(t: String, cap: float, c: Vector2, z: float, col: Color, wide: float) -> void:
		var a := ButtonArt._letters_of(t)
		var w := 0.0
		for q: Vector3 in a[0]:
			w = maxf(w, absf(q.x) * 2.0)
		var k := minf(cap, wide / maxf(w, 0.001))
		if far:
			# From here the words are grey bars.
			var h := Vector2(w * k / 2.0, cap * 0.32)
			flat(PackedVector2Array([c - h, c + Vector2(h.x, -h.y), c + h, c + Vector2(-h.x, h.y)]), z, col.lerp(ButtonArt.RECESS if col == ButtonArt.WORN else ButtonArt.WHITE, 0.45), 1.0)
			return
		var v: PackedVector3Array = a[0]
		var n := Vector3(0, 0, 1)
		for i in range(0, v.size(), 3):
			var p := []
			for j in 3:
				p.append(Vector3(c.x + v[i + j].x * k, c.y + v[i + j].y * cap, z))
			tri(p[0], p[1], p[2], n, n, n, col, Vector2(0, 1))

	func done() -> ArrayMesh:
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = _p
		a[Mesh.ARRAY_NORMAL] = _n
		a[Mesh.ARRAY_COLOR] = _c
		a[Mesh.ARRAY_TEX_UV] = _u
		var st := SurfaceTool.new()
		st.create_from_arrays(a)
		st.index()
		return st.commit()


## The corners of a line of letters whose capitals are one high, about its middle.
static func _letters_of(t: String) -> Array:
	if not _letters.has(t):
		var tm := TextMesh.new()
		tm.font = load("res://fonts/MicaOpenHighway-SeriesC.ttf")
		tm.font_size = 48
		tm.pixel_size = 1.0 / (0.70 * 48.0)
		tm.depth = 0.0
		tm.curve_step = 3.0
		tm.text = t
		var a := tm.get_mesh_arrays()
		var out := PackedVector3Array()
		if not a.is_empty() and a[Mesh.ARRAY_VERTEX] != null:
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(v.size()))
			for i in ix:
				out.append(v[i])
		_letters[t] = [out]
	return _letters[t]
