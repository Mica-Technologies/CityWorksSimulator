class_name Props
## Furniture, equipment and decor built in code, to fill the box a map gives them. A map prop
## with a "model" is drawn by the function of that name here; its box still blocks the way.
##
## Every model's frame: metres, the middle of the box's floor side at the origin, y up, the front
## facing -Z (to the viewer's left is +x). `s` is the size of the box as seen from the front.

const MODELS := ["table_set", "booth_table", "booth_bench", "bar", "back_bar", "stool", "host_stand", "pos_station",
	"plant", "picture", "pendant", "panelling", "mat", "awning", "shop_sign", "curtain", "range", "fryer", "griddle",
	"oven", "hood", "prep_table", "sink_unit", "dish_shelf", "fridge", "desk", "file_cabinet", "wire_rack",
	"cartons", "panelboard", "toilet_stall", "urinal", "vanity", "drinking_fountain", "notice_board",
	"towel_dispenser", "dumpster"]

static var _mats := {}


# ---------------------------------------------------------------- materials

## name: [colour, roughness, metallic]
const FINISHES := {
	"alu": [Color(0.13, 0.135, 0.145), 0.4, 0.5], "door_paint": [Color(0.42, 0.44, 0.45), 0.5, 0.0], "frame_paint": [Color(0.36, 0.35, 0.33), 0.55, 0.0],
	"sign": [Color(0.10, 0.14, 0.20), 0.55, 0.0], "sign_edge": [Color(0.55, 0.56, 0.58), 0.35, 0.7], "sign_text": [Color(0.93, 0.93, 0.90), 0.6, 0.0],
	"anodized": [Color(0.16, 0.135, 0.115), 0.36, 0.65], "satin": [Color(0.74, 0.74, 0.73), 0.30, 0.85],
	"stringer": [Color(0.17, 0.20, 0.23), 0.55, 0.0], "rail": [Color(0.72, 0.53, 0.14), 0.45, 0.0],
	"steel": [Color(0.66, 0.67, 0.69), 0.34, 0.75], "steel_dark": [Color(0.36, 0.37, 0.39), 0.42, 0.7],
	"chrome": [Color(0.85, 0.86, 0.88), 0.12, 0.95], "brass": [Color(0.78, 0.58, 0.28), 0.28, 0.9],
	"iron": [Color(0.06, 0.06, 0.065), 0.7, 0.0], "black": [Color(0.03, 0.03, 0.035), 0.5, 0.0],
	"rubber": [Color(0.05, 0.05, 0.05), 0.95, 0.0], "white": [Color(0.88, 0.88, 0.86), 0.5, 0.0],
	"porcelain": [Color(0.93, 0.93, 0.91), 0.12, 0.0], "linen": [Color(0.90, 0.89, 0.85), 0.95, 0.0],
	"napkin": [Color(0.42, 0.07, 0.09), 0.95, 0.0], "leather": [Color(0.33, 0.06, 0.06), 0.45, 0.0],
	"plastic_blue": [Color(0.17, 0.22, 0.30), 0.6, 0.0], "terracotta": [Color(0.62, 0.30, 0.19), 0.85, 0.0],
	"planter": [Color(0.20, 0.20, 0.21), 0.55, 0.0], "soil": [Color(0.10, 0.07, 0.05), 1.0, 0.0],
	"leaf": [Color(0.10, 0.25, 0.07), 0.55, 0.0], "leaf_light": [Color(0.20, 0.36, 0.11), 0.55, 0.0],
	"stem": [Color(0.24, 0.17, 0.10), 0.9, 0.0], "paper": [Color(0.90, 0.89, 0.84), 0.9, 0.0],
	"card": [Color(0.60, 0.45, 0.29), 0.9, 0.0], "card_dark": [Color(0.50, 0.36, 0.22), 0.9, 0.0],
	"tape": [Color(0.74, 0.62, 0.42), 0.4, 0.0], "red": [Color(0.55, 0.06, 0.05), 0.5, 0.0],
	"green": [Color(0.10, 0.30, 0.16), 0.5, 0.0], "blue": [Color(0.12, 0.24, 0.45), 0.5, 0.0],
	"yellow": [Color(0.82, 0.62, 0.12), 0.5, 0.0], "cream": [Color(0.86, 0.79, 0.62), 0.6, 0.0],
	"grey": [Color(0.50, 0.52, 0.53), 0.55, 0.0], "stall": [Color(0.30, 0.36, 0.38), 0.5, 0.0],
	"stone": [Color(0.13, 0.13, 0.14), 0.25, 0.0], "cork": [Color(0.55, 0.39, 0.23), 1.0, 0.0],
	"curtain": [Color(0.40, 0.09, 0.09), 0.95, 0.0], "dumpster": [Color(0.09, 0.24, 0.16), 0.6, 0.0],
	"oil": [Color(0.55, 0.33, 0.05), 0.08, 0.0], "sky": [Color(0.55, 0.68, 0.76), 0.8, 0.0],
	"sun": [Color(0.90, 0.62, 0.28), 0.8, 0.0], "hill": [Color(0.24, 0.35, 0.26), 0.8, 0.0],
	"hill_far": [Color(0.38, 0.49, 0.50), 0.8, 0.0], "field": [Color(0.66, 0.55, 0.27), 0.8, 0.0],
	"bottle_green": [Color(0.04, 0.16, 0.06), 0.06, 0.0], "bottle_amber": [Color(0.32, 0.13, 0.02), 0.06, 0.0],
	"bottle_clear": [Color(0.62, 0.70, 0.70), 0.05, 0.0], "trim": [Color(0.90, 0.90, 0.89), 0.55, 0.0],
}

## Things that shine while the power is on: [face colour, light colour, strength].
const GLOWS := {
	"lamp": [Color(1.0, 0.93, 0.8), Color(1.0, 0.78, 0.48), 2.2],
	"lens": [Color(0.93, 0.93, 0.92), Color(1.0, 0.985, 0.95), 1.5],
	"lens_warm": [Color(0.93, 0.92, 0.89), Color(1.0, 0.91, 0.78), 1.7],
	"screen": [Color(0.05, 0.08, 0.12), Color(0.10, 0.22, 0.38), 0.8],
	"ui_white": [Color(0.2, 0.2, 0.2), Color(0.82, 0.86, 0.90), 0.8],
	"ui_amber": [Color(0.2, 0.15, 0.08), Color(0.95, 0.58, 0.16), 0.9],
	"ui_green": [Color(0.08, 0.2, 0.1), Color(0.22, 0.72, 0.38), 0.8],
	"ui_red": [Color(0.2, 0.07, 0.06), Color(0.85, 0.24, 0.18), 0.9],
}


static func material(name: String, builder: MapBuilder) -> Material:
	if name in ["oak", "walnut"]:
		return builder.surface(name)
	if name == "window":
		return builder._glass
	if _mats.has(name):
		return _mats[name]
	var m := StandardMaterial3D.new()
	if name in GLOWS:
		m.albedo_color = GLOWS[name][0]
		m.emission_enabled = true
		m.emission = GLOWS[name][1]
		m.emission_energy_multiplier = GLOWS[name][2]
		m.roughness = 0.3
		_mats[name] = m
		return m
	match name:
		"glass":
			m.albedo_color = Color(0.85, 0.92, 0.93, 0.20)
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.roughness = 0.04
			m.metallic_specular = 0.8
		"mirror":
			m.albedo_color = Color(0.86, 0.90, 0.91)
			m.metallic = 1.0
			m.roughness = 0.04
		"flame":
			m.albedo_color = Color(1.0, 0.7, 0.3)
			m.emission_enabled = true
			m.emission = Color(1.0, 0.55, 0.16)
			m.emission_energy_multiplier = 2.0
		_:
			var f: Array = FINISHES[name] if FINISHES.has(name) else (Furniture.FINISHES[name] if Furniture.FINISHES.has(name) else Equipment.FINISHES[name])
			m.albedo_color = f[0]
			m.roughness = f[1]
			m.metallic = f[2]
	if name in ["leaf", "leaf_light"]:
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mats[name] = m
	return m


## Lamps and screens go out with the building's power.
static func set_power(on: bool) -> void:
	for n in GLOWS:
		if _mats.has(n):
			(_mats[n] as StandardMaterial3D).emission_enabled = on


# ---------------------------------------------------------------- the geometry kit

## Collects shapes by material into one mesh.
## The corners of one material, three to a triangle.
class Faces:
	var v := PackedVector3Array()
	var n := PackedVector3Array()

	func arrays() -> Array:
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = v
		a[Mesh.ARRAY_NORMAL] = n
		return a


class Parts:
	const SIDES: Array[float] = [-1.0, 1.0]
	var surfaces := {}
	var rng := RandomNumberGenerator.new()
	## Moves everything added after it (to turn or repeat a part).
	var at := Transform3D.IDENTITY
	var _words := []      # lettering: [arrays, material]

	## Every shape of the kit comes down to this: a triangle, wound so it is seen from the side its normals point to.
	func face(mat: String, a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3) -> void:
		var f: Faces = surfaces.get(mat)
		if f == null:
			f = Faces.new()
			surfaces[mat] = f
		var flip := (b - a).cross(c - a).dot(na + nb + nc) > 0.0
		f.v.append(at * a)
		f.n.append((at.basis * na).normalized())
		f.v.append(at * (c if flip else b))
		f.n.append((at.basis * (nc if flip else nb)).normalized())
		f.v.append(at * (b if flip else c))
		f.n.append((at.basis * (nb if flip else nc)).normalized())

	func tri(mat: String, p: Array, n: Array) -> void:
		face(mat, p[0], p[1], p[2], n[0], n[1], n[2])

	func quad(mat: String, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3) -> void:
		face(mat, a, b, c, n, n, n)
		face(mat, a, c, d, n, n, n)

	## A box with its edges eased by `e` metres, so they catch the light.
	func box(mat: String, lo: Vector3, hi: Vector3, e := 0.004) -> void:
		var c := (lo + hi) / 2.0
		var h := ((hi - lo) / 2.0).abs()
		e = minf(e, minf(h.x, minf(h.y, h.z)) * 0.6)
		var i := h - Vector3.ONE * e
		for ax in 3:
			var u := (ax + 1) % 3
			var v := (ax + 2) % 3
			for s: float in SIDES:
				var n := Vector3.ZERO
				n[ax] = s
				var p0 := Vector3.ZERO
				p0[ax] = s * h[ax]
				p0[u] = -i[u]
				p0[v] = -i[v]
				var p1 := p0
				p1[u] = i[u]
				var p2 := p1
				p2[v] = i[v]
				var p3 := p0
				p3[v] = i[v]
				quad(mat, c + p0, c + p1, c + p2, c + p3, n)
				if e < 0.001:
					continue
				# The eased edges between this face and the next axis's.
				for t: float in SIDES:
					var m := Vector3.ZERO
					m[u] = t
					var a := Vector3.ZERO
					var b := Vector3.ZERO
					a[ax] = s * h[ax]
					a[u] = t * i[u]
					b[ax] = s * i[ax]
					b[u] = t * h[u]
					var w := Vector3.ZERO
					w[v] = i[v]
					quad(mat, c + a - w, c + a + w, c + b + w, c + b - w, (n + m).normalized())
		if e >= 0.001:
			for sx: float in SIDES:
				for sy: float in SIDES:
					for sz: float in SIDES:
						var g := Vector3(sx, sy, sz)
						var n := g.normalized()
						face(mat, c + g * Vector3(h.x, i.y, i.z), c + g * Vector3(i.x, h.y, i.z), c + g * Vector3(i.x, i.y, h.z), n, n, n)

	## A shape turned about the y axis at `foot`: `line` is [radius, height] pairs, bottom to top.
	func turn(mat: String, foot: Vector3, line: Array, segs := 16) -> void:
		var round := PackedVector2Array()
		for i in segs + 1:
			round.append(Vector2.from_angle(TAU * i / segs))
		for j in line.size() - 1:
			var r0: float = line[j][0]
			var y0: float = line[j][1]
			var r1: float = line[j + 1][0]
			var y1: float = line[j + 1][1]
			var slope := Vector2(y1 - y0, r0 - r1).normalized()
			for i in segs:
				var a := round[i]
				var b := round[i + 1]
				var na := Vector3(a.x * slope.x, slope.y, a.y * slope.x)
				var nb := Vector3(b.x * slope.x, slope.y, b.y * slope.x)
				var p0 := foot + Vector3(a.x * r0, y0, a.y * r0)
				var p2 := foot + Vector3(b.x * r1, y1, b.y * r1)
				if r0 > 0.0:
					face(mat, p0, foot + Vector3(b.x * r0, y0, b.y * r0), p2, na, nb, nb)
				if r1 > 0.0:
					face(mat, p0, p2, foot + Vector3(a.x * r1, y1, a.y * r1), na, nb, na)

	## A closed upright cylinder.
	func cyl(mat: String, foot: Vector3, r: float, h: float, segs := 16) -> void:
		turn(mat, foot, [[0.0, 0.0], [r, 0.0], [r, h], [0.0, h]], segs)

	## A round bar from a to b.
	func rod(mat: String, a: Vector3, b: Vector3, r: float, segs := 8) -> void:
		var y := (b - a).normalized()
		var x := y.cross(Vector3.RIGHT if absf(y.x) < 0.9 else Vector3.FORWARD).normalized()
		var keep := at
		at = at * Transform3D(Basis(x, y, x.cross(y)), a)
		cyl(mat, Vector3.ZERO, r, a.distance_to(b), segs)
		at = keep

	func ball(mat: String, c: Vector3, r: float, squash := 1.0, segs := 12) -> void:
		var line := []
		for i in 7:
			var t := -PI / 2.0 + PI * i / 6.0
			line.append([cos(t) * r, sin(t) * r * squash])
		turn(mat, c, line, segs)

	## A flat outline (x, y pairs seen from the front) at depth z, facing -Z.
	func flat(mat: String, outline: PackedVector2Array, z: float) -> void:
		var idx := Geometry2D.triangulate_polygon(outline)
		var n := Vector3(0, 0, -1)
		for i in range(0, idx.size(), 3):
			var p := []
			for k in 3:
				p.append(Vector3(outline[idx[i + k]].x, outline[idx[i + k]].y, z))
			tri(mat, p, [n, n, n])

	## Raised lettering, as Remodel._text.
	func letter(mat: String, words: String, cap: float, where: Vector3, depth := 0.0006, turn := Basis.IDENTITY) -> void:
		var arrays := Remodel.letters(words, cap, depth)
		if arrays.is_empty():
			return
		# It reads from +Z: turned to face -Z, then set in place.
		var to := Transform3D(turn * Basis(Vector3.UP, PI), where)
		arrays[Mesh.ARRAY_VERTEX] = to * (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array)
		arrays[Mesh.ARRAY_NORMAL] = Transform3D(to.basis, Vector3.ZERO) * (arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array)
		arrays[Mesh.ARRAY_TANGENT] = null
		_words.append([arrays, mat])

	func mesh(builder: MapBuilder) -> ArrayMesh:
		var parts := []
		for m in surfaces:
			parts.append([(surfaces[m] as Faces).arrays(), Props.material(m, builder), m])
		for w: Array in _words:
			parts.append([w[0], Props.material(w[1], builder), w[1]])
		return Plain.mesh(parts, true)


static func build(model: String, s: Vector3, o: Dictionary, builder: MapBuilder) -> ArrayMesh:
	var k := Parts.new()
	k.rng.seed = hash(model) + int(o.get("seed", 0))
	if Furniture.has(model):
		Furniture.make(model, k, s, o)
	elif Equipment.has(model):
		Equipment.make(model, k, s, o)
	else:
		Callable(Props, "_" + model).call(k, s, o)
	if model == "shop_sign":
		var text := String(o.get("text", ""))
		k.letter("cream", text, minf(s.y * 0.6, s.x * 0.88 / maxf(text.length(), 1.0)), Vector3(0, s.y / 2.0, -s.z / 2.0 - 0.01), 0.03)
	return k.mesh(builder)


# ---------------------------------------------------------------- chairs

## A chair as people sit on it: +Z faces the table, the seat's top at 0.45 m.
static func chair(style: String, builder: MapBuilder) -> ArrayMesh:
	var k := Parts.new()
	if style == "dining":
		# Turned-out wooden legs, a padded seat and a slatted back that leans a little.
		for x in [-1.0, 1.0]:
			k.rod("walnut", Vector3(0.19 * x, 0, 0.19), Vector3(0.18 * x, 0.42, 0.17), 0.017)
			k.rod("walnut", Vector3(0.19 * x, 0, -0.23), Vector3(0.18 * x, 0.43, -0.18), 0.018)
			k.rod("walnut", Vector3(0.18 * x, 0.43, -0.18), Vector3(0.18 * x, 0.90, -0.25), 0.016)
			k.rod("walnut", Vector3(0.185 * x, 0.18, 0.18), Vector3(0.185 * x, 0.18, -0.21), 0.009)
		k.box("walnut", Vector3(-0.21, 0.395, -0.20), Vector3(0.21, 0.425, 0.20), 0.008)
		k.box("leather", Vector3(-0.20, 0.42, -0.185), Vector3(0.20, 0.465, 0.195), 0.018)
		k.box("walnut", Vector3(-0.20, 0.83, -0.262), Vector3(0.20, 0.91, -0.235), 0.010)
		k.box("walnut", Vector3(-0.18, 0.56, -0.218), Vector3(0.18, 0.60, -0.198), 0.006)
		for i in 5:
			k.rod("walnut", Vector3(-0.12 + 0.06 * i, 0.59, -0.208), Vector3(-0.12 + 0.06 * i, 0.84, -0.246), 0.008, 6)
	else:
		# A moulded shell on a bent steel frame, the stacking kind.
		for x in [-1.0, 1.0]:
			k.rod("chrome", Vector3(0.21 * x, 0, 0.20), Vector3(0.18 * x, 0.42, 0.15), 0.011)
			k.rod("chrome", Vector3(0.21 * x, 0, -0.22), Vector3(0.18 * x, 0.42, -0.15), 0.011)
			k.rod("chrome", Vector3(0.18 * x, 0.42, 0.15), Vector3(0.18 * x, 0.42, -0.17), 0.011)
			k.rod("chrome", Vector3(0.18 * x, 0.42, -0.17), Vector3(0.18 * x, 0.62, -0.225), 0.011)
		k.box("plastic_blue", Vector3(-0.22, 0.425, -0.20), Vector3(0.22, 0.452, 0.21), 0.012)
		k.at = Transform3D(Basis(Vector3.RIGHT, -0.16), Vector3(0, 0.56, -0.205))
		k.box("plastic_blue", Vector3(-0.21, 0, -0.012), Vector3(0.21, 0.31, 0.012), 0.010)
	return k.mesh(builder)


# ---------------------------------------------------------------- the dining room

## One place laid at a table: plate, bowl, napkin, cutlery and a glass. The diner sits at -Z.
static func _place(k: Parts, y: float) -> void:
	k.turn("porcelain", Vector3(0, y, 0), [[0.0, 0.004], [0.075, 0.004], [0.125, 0.016], [0.127, 0.019], [0.076, 0.010], [0.0, 0.009]], 24)
	k.box("napkin", Vector3(-0.035, y + 0.010, -0.06), Vector3(0.035, y + 0.022, 0.06), 0.005)
	k.box("chrome", Vector3(0.150, y, -0.09), Vector3(0.158, y + 0.003, 0.09), 0.0)      # fork, on their left
	k.box("chrome", Vector3(0.143, y, 0.045), Vector3(0.165, y + 0.003, 0.10), 0.0)
	k.box("chrome", Vector3(-0.166, y, -0.09), Vector3(-0.150, y + 0.003, 0.10), 0.0)    # knife
	_wine_glass(k, Vector3(-0.17, y, 0.17))


static func _wine_glass(k: Parts, p: Vector3) -> void:
	k.turn("glass", p, [[0.032, 0.0], [0.030, 0.003], [0.004, 0.008], [0.004, 0.075], [0.030, 0.105], [0.036, 0.135], [0.030, 0.175]], 14)


## A table laid for two under a white cloth that hangs in folds over a pedestal.
static func _table_set(k: Parts, s: Vector3, _o: Dictionary) -> void:
	k.turn("iron", Vector3.ZERO, [[0.0, 0.0], [0.26, 0.0], [0.26, 0.012], [0.05, 0.04], [0.035, 0.07], [0.035, s.y - 0.05], [0.0, s.y - 0.05]], 20)
	var hx := s.x / 2.0
	var hz := s.z / 2.0
	k.box("linen", Vector3(-hx, s.y - 0.012, -hz), Vector3(hx, s.y, hz), 0.008)
	# The cloth's skirt: a strip round the edge that waves in and out, deeper at the corners.
	var ring := []
	const STEP := 0.05
	for side in [[Vector2(-hx, -hz), Vector2(hx, -hz)], [Vector2(hx, -hz), Vector2(hx, hz)], [Vector2(hx, hz), Vector2(-hx, hz)], [Vector2(-hx, hz), Vector2(-hx, -hz)]]:
		var n := int(side[0].distance_to(side[1]) / STEP)
		var out: Vector2 = (side[1] - side[0]).normalized().rotated(-PI / 2.0)
		for i in n:
			var t := float(i) / n
			var corner := pow(absf(t - 0.5) * 2.0, 6.0)
			var wave := 0.012 * sin(t * n * 1.15) + 0.014 + 0.03 * corner
			var p: Vector2 = side[0].lerp(side[1], t)
			ring.append([p, p + out * wave, 0.24 + 0.09 * corner])
	for i in ring.size():
		var a: Array = ring[i]
		var b: Array = ring[(i + 1) % ring.size()]
		var a0 := Vector3(a[0].x, s.y - 0.006, a[0].y)
		var b0 := Vector3(b[0].x, s.y - 0.006, b[0].y)
		var a1 := Vector3(a[1].x, s.y - a[2], a[1].y)
		var b1 := Vector3(b[1].x, s.y - b[2], b[1].y)
		var n := (b1 - a1).cross(a0 - a1).normalized()
		if n.dot(Vector3(a[0].x, 0, a[0].y)) < 0.0:
			n = -n
		k.quad("linen", a0, b0, b1, a1, n)
		k.quad("linen", a0, b0, b1, a1, -n)
	for turn_by in [0.0, PI]:
		k.at = Transform3D(Basis(Vector3.UP, turn_by), Basis(Vector3.UP, turn_by) * Vector3(0, 0, -hz + 0.19))
		_place(k, s.y)
	k.at = Transform3D.IDENTITY
	_centrepiece(k, s.y)


## A candle in a glass, salt and pepper, and a stem in a small vase.
static func _centrepiece(k: Parts, y: float) -> void:
	k.cyl("cream", Vector3(0.06, y + 0.004, 0), 0.022, 0.045, 12)
	k.turn("glass", Vector3(0.06, y, 0), [[0.0, 0.002], [0.034, 0.002], [0.036, 0.085]], 14)
	k.ball("flame", Vector3(0.06, y + 0.063, 0), 0.006, 2.0, 8)
	k.turn("porcelain", Vector3(-0.07, y, 0), [[0.0, 0.0], [0.022, 0.0], [0.030, 0.03], [0.012, 0.09], [0.015, 0.105]], 12)
	k.rod("leaf", Vector3(-0.07, y + 0.06, 0), Vector3(-0.055, y + 0.21, 0.01), 0.002, 5)
	for i in 6:
		k.ball("napkin", Vector3(-0.055, y + 0.215, 0.01) + Vector3(cos(i * 1.05) * 0.016, 0, sin(i * 1.05) * 0.016), 0.012, 0.7, 6)
	k.ball("yellow", Vector3(-0.055, y + 0.219, 0.01), 0.009, 0.8, 6)
	for x in [["white", -0.005], ["iron", 0.02]]:
		k.turn(x[0], Vector3(x[1], y, 0.075), [[0.0, 0.0], [0.013, 0.0], [0.010, 0.045]], 8)
		k.ball("chrome", Vector3(x[1], y + 0.045, 0.075), 0.011, 0.8, 8)


## A bare wooden table for a booth, one end at the wall, with places down both long sides.
static func _booth_table(k: Parts, s: Vector3, _o: Dictionary) -> void:
	k.box("walnut", Vector3(-s.x / 2, s.y - 0.04, -s.z / 2), Vector3(s.x / 2, s.y, s.z / 2), 0.010)
	for x in [-0.3, 0.3]:
		k.box("iron", Vector3(s.x * x - 0.05, 0.0, -0.24), Vector3(s.x * x + 0.05, 0.02, 0.24), 0.006)
		k.box("iron", Vector3(s.x * x - 0.03, 0.02, -0.03), Vector3(s.x * x + 0.03, s.y - 0.04, 0.03), 0.004)
	for turn_by in [0.0, PI]:
		k.at = Transform3D(Basis(Vector3.UP, turn_by), Basis(Vector3.UP, turn_by) * Vector3(0, 0, -s.z / 2 + 0.17))
		_place(k, s.y)
	k.at = Transform3D(Basis.IDENTITY, Vector3(s.x * 0.33, 0, 0))
	_centrepiece(k, s.y)
	k.at = Transform3D.IDENTITY


## A booth bench, facing -Z: a wooden plinth, a deep padded seat and a buttoned, channelled back.
static func _booth_bench(k: Parts, s: Vector3, o: Dictionary) -> void:
	var hx := s.x / 2.0
	var hz := s.z / 2.0
	var both: bool = o.get("double", false)      # one back shared by benches facing both ways
	k.box("walnut", Vector3(-hx, 0, -hz + 0.05), Vector3(hx, 0.10, hz - (0.05 if both else 0.0)), 0.004)
	for turn_by in ([0.0, PI] if both else [0.0]):
		k.at = Transform3D(Basis(Vector3.UP, turn_by), Vector3.ZERO)
		var back := 0.0 if both else hz - 0.02   # where this side's back cushion ends
		k.box("walnut", Vector3(-hx, 0.10, -hz + 0.03), Vector3(hx, 0.33, back), 0.004)
		k.box("leather", Vector3(-hx, 0.33, -hz), Vector3(hx, 0.46, back - 0.06), 0.030)
		var n := int(round(s.x / 0.16))
		for i in n:
			var x0 := -hx + s.x * i / n
			k.box("leather", Vector3(x0, 0.46, back - 0.13), Vector3(x0 + s.x / n, s.y - 0.05, back - 0.01), 0.028)
	k.at = Transform3D.IDENTITY
	var mid := 0.0 if both else hz - 0.03
	k.box("walnut", Vector3(-hx - 0.012, s.y - 0.06, mid - (0.12 if both else 0.11)), Vector3(hx + 0.012, s.y, mid + (0.12 if both else 0.03)), 0.010)
	k.box("walnut", Vector3(-hx - 0.012, 0, mid - (0.03 if both else 0.02)), Vector3(-hx, s.y - 0.05, mid + 0.03), 0.004)
	k.box("walnut", Vector3(hx, 0, mid - (0.03 if both else 0.02)), Vector3(hx + 0.012, s.y - 0.05, mid + 0.03), 0.004)


## A bar: a stone top with a rounded nose over a panelled wooden front, and a brass foot rail.
static func _bar(k: Parts, s: Vector3, _o: Dictionary) -> void:
	var hx := s.x / 2.0
	var hz := s.z / 2.0
	k.box("stone", Vector3(-hx, s.y - 0.045, -hz), Vector3(hx, s.y, hz), 0.014)
	k.box("walnut", Vector3(-hx + 0.04, 0.10, -hz + 0.20), Vector3(hx - 0.04, s.y - 0.045, hz - 0.03), 0.003)
	k.box("black", Vector3(-hx + 0.07, 0.0, -hz + 0.25), Vector3(hx - 0.07, 0.10, hz - 0.08), 0.0)
	var n := maxi(1, int(round(s.x / 0.75)))
	for i in n:
		var x0 := -hx + 0.08 + (s.x - 0.16) * i / n
		var x1 := -hx + 0.08 + (s.x - 0.16) * (i + 1) / n
		_raised_panel(k, "walnut", x0 + 0.03, x1 - 0.03, 0.17, s.y - 0.12, -hz + 0.20)
	k.rod("brass", Vector3(-hx + 0.05, 0.19, -hz + 0.07), Vector3(hx - 0.05, 0.19, -hz + 0.07), 0.019, 12)
	for i in n + 1:
		var x := lerpf(-hx + 0.12, hx - 0.12, float(i) / n)
		k.rod("brass", Vector3(x, 0.19, -hz + 0.07), Vector3(x, 0.19, -hz + 0.21), 0.010)
	# A beer tap tower, a till, menus and a few glasses.
	k.rod("chrome", Vector3(0.1, s.y, 0.05), Vector3(0.1, s.y + 0.28, 0.05), 0.030, 14)
	k.rod("chrome", Vector3(-0.12, s.y + 0.27, 0.05), Vector3(0.32, s.y + 0.27, 0.05), 0.030, 14)
	for i in 3:
		var x := -0.05 + 0.15 * i
		k.rod("chrome", Vector3(x, s.y + 0.25, 0.09), Vector3(x, s.y + 0.18, 0.12), 0.008)
		k.turn(["red", "yellow", "green"][i], Vector3(x, s.y + 0.30, 0.05), [[0.0, 0.0], [0.010, 0.0], [0.019, 0.13], [0.0, 0.15]], 10)
	_till(k, Vector3(-hx + 0.5, s.y, 0.06))
	for i in 4:
		_wine_glass(k, Vector3(hx - 0.35 - 0.09 * i, s.y, 0.12))


## A till: the staff's touch screen on their side (+Z), and a small total display for the guests.
static func _till(k: Parts, p: Vector3, yaw := 0.0) -> void:
	var base := Transform3D(Basis(Vector3.UP, yaw), p)
	p = Vector3.ZERO
	k.at = base
	k.box("black", p + Vector3(-0.15, 0.0, -0.10), p + Vector3(0.15, 0.05, 0.14), 0.006)
	k.rod("black", p + Vector3(0, 0.05, 0.0), p + Vector3(0, 0.17, 0.0), 0.018, 10)
	# The screen leans back from the staff.
	k.at = base * Transform3D(Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, 0.30), p + Vector3(0, 0.07, 0.07))
	k.box("black", Vector3(-0.17, 0, 0.0), Vector3(0.17, 0.25, 0.022), 0.005)
	k.quad("screen", Vector3(-0.157, 0.013, -0.001), Vector3(0.157, 0.013, -0.001), Vector3(0.157, 0.237, -0.001), Vector3(-0.157, 0.237, -0.001), Vector3.FORWARD)
	for i in 4:
		for j in 3:
			_patch(k, ["ui_amber", "ui_green", "ui_white", "ui_red"][(i + j * 3) % 4], -0.045 + i * 0.048, 0.055 + j * 0.055, 0.042, 0.048, -0.002)
	for i in 6:
		_patch(k, "ui_white", -0.148, 0.200 - i * 0.026, 0.05 + 0.02 * ((i * 7) % 3), 0.007, -0.002)
	# The guests' side: a small display on the back.
	k.at = base * Transform3D(Basis(Vector3.RIGHT, 0.12), p + Vector3(0, 0.15, -0.055))
	k.box("black", Vector3(-0.115, 0, 0.0), Vector3(0.115, 0.115, 0.016), 0.005)
	k.quad("screen", Vector3(-0.106, 0.009, -0.001), Vector3(0.106, 0.009, -0.001), Vector3(0.106, 0.106, -0.001), Vector3(-0.106, 0.106, -0.001), Vector3.FORWARD)
	_patch(k, "ui_amber", -0.03, 0.078, 0.06, 0.014, -0.002)
	for i in 2:
		_patch(k, "ui_white", 0.02, 0.054 - i * 0.017, 0.07, 0.006, -0.002)
		_patch(k, "ui_white", -0.09, 0.054 - i * 0.017, 0.03, 0.006, -0.002)
	_patch(k, "ui_green", -0.09, 0.016, 0.18, 0.012, -0.002)
	k.at = Transform3D.IDENTITY


## The wait staff's station: a slim cabinet with a till on it facing whoever stands at its front,
## menus standing in a rack and folded napkins on the shelf.
static func _pos_station(k: Parts, s: Vector3, _o: Dictionary) -> void:
	var hx := s.x / 2.0
	var hz := s.z / 2.0
	var y := s.y
	k.box("walnut", Vector3(-hx, y - 0.035, -hz), Vector3(hx, y, hz), 0.008)
	k.box("walnut", Vector3(-hx + 0.03, 0.08, -hz + 0.04), Vector3(-hx + 0.06, y - 0.035, hz), 0.003)
	k.box("walnut", Vector3(hx - 0.06, 0.08, -hz + 0.04), Vector3(hx - 0.03, y - 0.035, hz), 0.003)
	k.box("walnut", Vector3(-hx + 0.03, 0.08, hz - 0.02), Vector3(hx - 0.03, y - 0.035, hz), 0.003)
	k.box("black", Vector3(-hx + 0.05, 0.0, -hz + 0.08), Vector3(hx - 0.05, 0.08, hz - 0.03), 0.0)
	k.box("walnut", Vector3(-hx + 0.06, 0.08, -hz + 0.05), Vector3(hx - 0.06, 0.60, hz - 0.02), 0.003)
	for i in 2:
		var x0 := (-hx + 0.07) if i == 0 else 0.01
		var x1 := -0.01 if i == 0 else (hx - 0.07)
		_raised_panel(k, "walnut", x0, x1, 0.11, 0.58, -hz + 0.05)
		k.ball("brass", Vector3(-0.05 + 0.10 * i, 0.38, -hz + 0.03), 0.011)
	# The open shelf: napkins, side plates and a pot of cutlery.
	for i in 3:
		k.box("napkin", Vector3(-hx + 0.10, 0.60 + i * 0.032, -hz + 0.12), Vector3(-hx + 0.28, 0.630 + i * 0.032, -hz + 0.30), 0.008)
	for i in 8:
		k.turn("porcelain", Vector3(0.02, 0.60 + i * 0.013, -hz + 0.22), [[0.0, 0.0], [0.05, 0.0], [0.085, 0.012], [0.0, 0.010]], 20)
	k.turn("steel", Vector3(hx - 0.18, 0.60, -hz + 0.20), [[0.0, 0.0], [0.045, 0.0], [0.050, 0.12], [0.045, 0.12], [0.0, 0.02]], 14)
	for i in 6:
		var a := Vector2.from_angle(TAU * i / 6.0) * 0.025
		k.rod("chrome", Vector3(hx - 0.18 + a.x, 0.62, -hz + 0.20 + a.y), Vector3(hx - 0.18 + a.x * 1.5, 0.79, -hz + 0.20 + a.y * 1.5), 0.004, 5)
	# On top: the till, a receipt printer and the menus.
	var keep := k.at
	_till(k, Vector3(0.10, y, 0.02), PI)
	k.at = keep
	k.box("black", Vector3(-hx + 0.09, y, -0.06), Vector3(-hx + 0.21, y + 0.12, 0.10), 0.008)
	k.box("paper", Vector3(-hx + 0.115, y + 0.10, -0.066), Vector3(-hx + 0.185, y + 0.17, -0.064), 0.0)
	for i in 6:
		k.box("leather", Vector3(hx - 0.17 + i * 0.016, y, -0.08), Vector3(hx - 0.158 + i * 0.016, y + 0.27, 0.12), 0.002)


## A flat coloured patch on a screen that faces -Z.
static func _patch(k: Parts, mat: String, x: float, y: float, w: float, h: float, z: float) -> void:
	k.quad(mat, Vector3(x, y, z), Vector3(x + w, y, z), Vector3(x + w, y + h, z), Vector3(x, y + h, z), Vector3.FORWARD)


## A flat field set in a frame of mouldings on a front at depth z.
static func _raised_panel(k: Parts, mat: String, x0: float, x1: float, y0: float, y1: float, z: float) -> void:
	const W := 0.035
	k.box(mat, Vector3(x0, y0, z - 0.012), Vector3(x1, y0 + W, z), 0.005)
	k.box(mat, Vector3(x0, y1 - W, z - 0.012), Vector3(x1, y1, z), 0.005)
	k.box(mat, Vector3(x0, y0, z - 0.012), Vector3(x0 + W, y1, z), 0.005)
	k.box(mat, Vector3(x1 - W, y0, z - 0.012), Vector3(x1, y1, z), 0.005)
	k.box(mat, Vector3(x0 + W + 0.03, y0 + W + 0.03, z - 0.008), Vector3(x1 - W - 0.03, y1 - W - 0.03, z), 0.006)


static func _bottle(k: Parts, p: Vector3) -> void:
	var glass: String = ["bottle_green", "bottle_amber", "bottle_clear"][k.rng.randi() % 3]
	var h := k.rng.randf_range(0.24, 0.31)
	var r := k.rng.randf_range(0.032, 0.040)
	k.turn(glass, p, [[0.0, 0.0], [r, 0.0], [r, h * 0.58], [r * 0.38, h * 0.76], [r * 0.36, h], [0.0, h]], 12)
	k.turn(["paper", "cream", "red", "blue", "black"][k.rng.randi() % 5], p, [[r + 0.0008, h * 0.14], [r + 0.0008, h * 0.46]], 12)
	k.turn(["iron", "brass", "red"][k.rng.randi() % 3], p, [[r * 0.40, h * 0.90], [r * 0.40, h + 0.004], [0.0, h + 0.004]], 8)


## The wall behind a bar: cupboards below, a mirror and lit shelves of bottles above.
static func _back_bar(k: Parts, s: Vector3, _o: Dictionary) -> void:
	var hx := s.x / 2.0
	var hz := s.z / 2.0
	k.box("walnut", Vector3(-hx, 0.08, -hz + 0.02), Vector3(hx, 0.88, hz), 0.003)
	k.box("stone", Vector3(-hx, 0.88, -hz), Vector3(hx, 0.92, hz), 0.008)
	var n := maxi(1, int(round(s.x / 0.6)))
	for i in n:
		var x0 := -hx + s.x * i / n
		var x1 := x0 + s.x / n
		_raised_panel(k, "walnut", x0 + 0.02, x1 - 0.02, 0.12, 0.85, -hz + 0.02)
		k.ball("brass", Vector3(x1 - 0.045 if i % 2 == 0 else x0 + 0.045, 0.60, -hz - 0.004), 0.012)
	k.box("walnut", Vector3(-hx, 0.92, hz - 0.03), Vector3(hx, s.y, hz), 0.003)
	k.quad("mirror", Vector3(-hx + 0.06, 0.98, hz - 0.032), Vector3(hx - 0.06, 0.98, hz - 0.032), Vector3(hx - 0.06, s.y - 0.12, hz - 0.032), Vector3(-hx + 0.06, s.y - 0.12, hz - 0.032), Vector3(0, 0, -1))
	for i in [0.0, 0.5, 1.0]:
		var x := lerpf(-hx + 0.03, hx - 0.03, i)
		k.box("walnut", Vector3(x - 0.03, 0.92, hz - 0.26), Vector3(x + 0.03, s.y - 0.06, hz - 0.03), 0.004)
	k.box("walnut", Vector3(-hx - 0.02, s.y - 0.08, hz - 0.30), Vector3(hx + 0.02, s.y, hz), 0.012)
	k.box("lamp", Vector3(-hx + 0.08, s.y - 0.092, hz - 0.24), Vector3(hx - 0.08, s.y - 0.08, hz - 0.20), 0.0)
	for y in [0.92, 1.27, 1.62]:
		if y > 1.0:
			k.box("walnut", Vector3(-hx + 0.03, y - 0.025, hz - 0.24), Vector3(hx - 0.03, y, hz - 0.03), 0.004)
		var x := -hx + 0.13
		while x < hx - 0.12:
			if absf(x) > 0.07:
				_bottle(k, Vector3(x, y, hz - 0.13 + k.rng.randf_range(-0.02, 0.02)))
			x += k.rng.randf_range(0.095, 0.15)


static func _stool(k: Parts, s: Vector3, _o: Dictionary) -> void:
	k.turn("chrome", Vector3.ZERO, [[0.0, 0.0], [0.20, 0.0], [0.20, 0.012], [0.05, 0.035], [0.026, 0.06], [0.026, s.y - 0.09], [0.0, s.y - 0.09]], 20)
	var r := s.x / 2.0
	for i in 18:
		var a := Vector2.from_angle(TAU * i / 18.0) * 0.15
		var b := Vector2.from_angle(TAU * (i + 1) / 18.0) * 0.15
		k.rod("chrome", Vector3(a.x, 0.27, a.y), Vector3(b.x, 0.27, b.y), 0.009, 6)
	for x in [-1.0, 1.0]:
		k.rod("chrome", Vector3(0.02 * x, 0.27, 0), Vector3(0.15 * x, 0.27, 0), 0.008, 6)
	k.turn("chrome", Vector3(0, s.y - 0.10, 0), [[0.0, 0.0], [r * 0.9, 0.012], [r, 0.02], [r, 0.035]], 22)
	k.turn("leather", Vector3(0, s.y - 0.065, 0), [[r, 0.0], [r + 0.006, 0.02], [r, 0.045], [r * 0.8, 0.062], [0.0, 0.066]], 22)


## The host's stand: a panelled lectern with a sloping top, the bookings book and menus.
static func _host_stand(k: Parts, s: Vector3, _o: Dictionary) -> void:
	var hx := s.x / 2.0
	var hz := s.z / 2.0
	k.box("walnut", Vector3(-hx + 0.03, 0.0, -hz + 0.03), Vector3(hx - 0.03, 0.09, hz - 0.03), 0.006)
	k.box("walnut", Vector3(-hx + 0.05, 0.09, -hz + 0.05), Vector3(hx - 0.05, s.y - 0.14, hz - 0.05), 0.004)
	_raised_panel(k, "walnut", -hx + 0.09, hx - 0.09, 0.15, s.y - 0.22, -hz + 0.05)
	k.at = Transform3D(Basis(Vector3.RIGHT, 0.20), Vector3(0, s.y - 0.09, 0))
	k.box("walnut", Vector3(-hx, -0.03, -hz), Vector3(hx, 0.0, hz), 0.008)
	k.box("leather", Vector3(-0.22, 0.0, -0.16), Vector3(0.22, 0.008, 0.16), 0.002)
	k.box("paper", Vector3(-0.205, 0.008, -0.15), Vector3(-0.003, 0.018, 0.15), 0.003)
	k.box("paper", Vector3(0.003, 0.008, -0.15), Vector3(0.205, 0.018, 0.15), 0.003)
	k.at = Transform3D.IDENTITY
	k.rod("brass", Vector3(hx - 0.09, s.y - 0.12, -hz + 0.10), Vector3(hx - 0.09, s.y + 0.18, -hz + 0.10), 0.008)
	k.turn("green", Vector3(hx - 0.09, s.y + 0.15, -hz + 0.10), [[0.085, 0.0], [0.035, 0.09], [0.0, 0.095]], 16)
	k.ball("lamp", Vector3(hx - 0.09, s.y + 0.165, -hz + 0.10), 0.022)


## A potted plant: "palm" (arching fronds), "ficus" (a small tree) or "snake" (upright blades).
static func _plant(k: Parts, s: Vector3, o: Dictionary) -> void:
	var r := minf(s.x, s.z) / 2.0
	var kind: String = o.get("kind", "palm")
	var pot_h := 0.34 if s.y > 0.8 else s.y * 0.35
	var pot_r := r * 0.62
	var pot: String = o.get("pot", "planter")
	k.turn(pot, Vector3.ZERO, [[0.0, 0.0], [pot_r * 0.74, 0.0], [pot_r, pot_h - 0.03], [pot_r + 0.012, pot_h - 0.03], [pot_r + 0.012, pot_h], [pot_r - 0.02, pot_h], [pot_r - 0.025, pot_h - 0.04]], 20)
	k.turn("soil", Vector3(0, pot_h - 0.035, 0), [[pot_r - 0.02, 0.0], [0.0, 0.012]], 14)
	var top := Vector3(0, pot_h - 0.03, 0)
	match kind:
		"snake":
			for i in 16:
				var a := k.rng.randf() * TAU
				var foot := top + Vector3(cos(a), 0, sin(a)) * pot_r * k.rng.randf_range(0.1, 0.55)
				var tip := foot + Vector3(cos(a) * 0.07, (s.y - pot_h) * k.rng.randf_range(0.6, 1.0), sin(a) * 0.07)
				_leaf(k, "leaf" if i % 3 else "leaf_light", foot, foot.lerp(tip, 0.5), tip, 0.028, a)
		"ficus":
			var crown := s.y - (s.y - pot_h) * 0.36
			for i in 3:
				var a := TAU * i / 3.0
				k.rod("stem", top, Vector3(cos(a) * 0.03, crown * 0.72, sin(a) * 0.03), 0.012, 6)
				k.rod("stem", Vector3(cos(a) * 0.03, crown * 0.72, sin(a) * 0.03), Vector3(cos(a) * r * 0.45, crown, sin(a) * r * 0.45), 0.008, 5)
			for i in 230:
				# Leaves through a round crown, hanging outward.
				var d := Vector3(k.rng.randfn(), k.rng.randfn(), k.rng.randfn()).normalized()
				var p := Vector3(0, crown, 0) + d * Vector3(r * 0.86, (s.y - pot_h) * 0.36, r * 0.86) * pow(k.rng.randf(), 0.4)
				var out := Vector3(d.x, -0.35, d.z).normalized() * k.rng.randf_range(0.08, 0.12)
				_leaf(k, "leaf" if i % 3 else "leaf_light", p - out * 0.5, p + Vector3(0, 0.012, 0), p + out * 0.5, 0.026, atan2(d.z, d.x))
		_:
			for i in 15:
				var a := TAU * i / 15.0 * 2.4 + k.rng.randf() * 0.4
				var rise := (s.y - pot_h) * k.rng.randf_range(0.62, 1.0)
				var reach := r * k.rng.randf_range(0.55, 0.98)
				var dir := Vector3(cos(a), 0, sin(a))
				var prev := top
				var side := Vector3(-sin(a), 0, cos(a))
				for j in range(1, 11):
					var t := j / 10.0
					var p := top + dir * reach * pow(t, 1.4) + Vector3.UP * rise * (1.0 - pow(1.0 - t, 2.0) - 0.28 * pow(t, 4.0))
					k.rod("leaf_light", prev, p, 0.004 * (1.15 - t), 5)
					if t > 0.22:
						# Leaflets either side, longest in the middle of the frond.
						var len_ := 0.22 * sin(PI * clampf(t * 0.95, 0.0, 1.0)) + 0.04
						for sgn in [-1.0, 1.0]:
							for h in [0.0, 0.5]:
								var q := prev.lerp(p, h)
								var tip: Vector3 = q + (side * sgn * 0.85 + (p - prev).normalized() * 0.6).normalized() * len_ - Vector3.UP * len_ * 0.28
								_leaf(k, "leaf", q, q.lerp(tip, 0.5) + Vector3.UP * 0.012, tip, 0.012, a + sgn * 0.9)
					prev = p


## A pointed leaf from `a` through `m` to `b`, `w` half wide, creased along its middle.
static func _leaf(k: Parts, mat: String, a: Vector3, m: Vector3, b: Vector3, w: float, _yaw: float) -> void:
	var along := (b - a).normalized()
	var side := along.cross(Vector3.UP)
	side = (side if side.length() > 0.1 else Vector3.RIGHT).normalized() * w
	var up := side.cross(along).normalized()
	if up.y < 0.0:
		up = -up
	for s in [-1.0, 1.0]:
		var e: Vector3 = m + side * s + up * w * 0.35
		var n: Vector3 = (up - side.normalized() * s * 0.35).normalized()
		k.tri(mat, [a, e, m], [n, n, n])
		k.tri(mat, [m, e, b], [n, n, n])


## A framed picture: a landscape (0), a still life (1) or an abstract (2), under a mount.
static func _picture(k: Parts, s: Vector3, o: Dictionary) -> void:
	var hx := s.x / 2.0
	var hz := s.z / 2.0
	const F := 0.045
	var frame: String = o.get("frame", "walnut")
	k.box(frame, Vector3(-hx, 0, -hz), Vector3(hx, F, hz), 0.010)
	k.box(frame, Vector3(-hx, s.y - F, -hz), Vector3(hx, s.y, hz), 0.010)
	k.box(frame, Vector3(-hx, 0, -hz), Vector3(-hx + F, s.y, hz), 0.010)
	k.box(frame, Vector3(hx - F, 0, -hz), Vector3(hx, s.y, hz), 0.010)
	k.box("paper", Vector3(-hx + F, F, hz - 0.012), Vector3(hx - F, s.y - F, hz), 0.0)
	var m := F + 0.05
	var lo := Vector2(-hx + m, m)
	var hi := Vector2(hx - m, s.y - m)
	var z := hz - 0.0125
	var at := func(u: float, v: float) -> Vector2: return Vector2(lerpf(hi.x, lo.x, u), lerpf(lo.y, hi.y, v))
	match int(o.get("art", 0)):
		0:
			k.flat("sky", PackedVector2Array([at.call(0, 0), at.call(1, 0), at.call(1, 1), at.call(0, 1)]), z)
			_blob(k, "sun", at.call(0.72, 0.66), (hi.y - lo.y) * 0.11, z - 0.0004)
			var far := PackedVector2Array([at.call(1, 0), at.call(0, 0)])
			var near := PackedVector2Array([at.call(1, 0), at.call(0, 0)])
			var field := PackedVector2Array([at.call(1, 0), at.call(0, 0)])
			for i in 13:
				var u := i / 12.0
				far.append(at.call(u, 0.52 + 0.10 * sin(u * 7.0) + 0.04 * sin(u * 17.0)))
				near.append(at.call(u, 0.36 + 0.09 * sin(u * 4.0 + 2.0)))
				field.append(at.call(u, 0.20 - 0.07 * sin(u * 3.0)))
			k.flat("hill_far", far, z - 0.0008)
			k.flat("hill", near, z - 0.0012)
			k.flat("field", field, z - 0.0016)
		1:
			k.flat("cream", PackedVector2Array([at.call(0, 0), at.call(1, 0), at.call(1, 1), at.call(0, 1)]), z)
			k.flat("terracotta", PackedVector2Array([at.call(0, 0), at.call(1, 0), at.call(1, 0.3), at.call(0, 0.3)]), z - 0.0004)
			var u := (hi.y - lo.y)
			k.flat("bottle_green", PackedVector2Array([at.call(0.2, 0.18), at.call(0.36, 0.18), at.call(0.36, 0.55), at.call(0.31, 0.66), at.call(0.31, 0.86), at.call(0.25, 0.86), at.call(0.25, 0.66), at.call(0.2, 0.55)]), z - 0.0008)
			_blob(k, "red", at.call(0.52, 0.29), u * 0.13, z - 0.0012)
			_blob(k, "yellow", at.call(0.68, 0.27), u * 0.115, z - 0.0016)
			_blob(k, "green", at.call(0.81, 0.30), u * 0.125, z - 0.0020)
		_:
			k.flat("blue", PackedVector2Array([at.call(0, 0), at.call(1, 0), at.call(1, 1), at.call(0, 1)]), z)
			k.flat("cream", PackedVector2Array([at.call(0, 0.1), at.call(0.62, 0), at.call(0.45, 1), at.call(0.12, 1)]), z - 0.0004)
			k.flat("terracotta", PackedVector2Array([at.call(0.3, 0), at.call(1, 0), at.call(1, 0.42), at.call(0.55, 0.62)]), z - 0.0008)
			_blob(k, "yellow", at.call(0.66, 0.68), (hi.y - lo.y) * 0.17, z - 0.0012)


static func _blob(k: Parts, mat: String, c: Vector2, r: float, z: float) -> void:
	var line := PackedVector2Array()
	for i in 24:
		line.append(c + Vector2.from_angle(TAU * i / 24.0) * r)
	k.flat(mat, line, z)


## A pendant lamp: a ceiling rose, a cord and an enamel shade over a warm bulb.
static func _pendant(k: Parts, s: Vector3, o: Dictionary) -> void:
	var r := s.x / 2.0
	k.turn("iron", Vector3(0, s.y - 0.03, 0), [[0.055, 0.03], [0.055, 0.012], [0.0, 0.0]], 16)
	k.rod("black", Vector3(0, 0.2, 0), Vector3(0, s.y - 0.02, 0), 0.004, 6)
	k.turn("brass", Vector3(0, 0.15, 0), [[0.0, 0.0], [0.03, 0.0], [0.026, 0.05], [0.0, 0.06]], 14)
	var shade: String = o.get("shade", "iron")
	k.turn(shade, Vector3.ZERO, [[r, 0.0], [r * 0.93, 0.045], [r * 0.6, 0.11], [0.03, 0.155]], 24)
	# The inside of the shade, white, and seen from below.
	for i in 24:
		var a := Vector2.from_angle(TAU * i / 24.0)
		var b := Vector2.from_angle(TAU * (i + 1) / 24.0)
		var n := Vector3(-a.x * 0.5, -0.85, -a.y * 0.5)
		k.quad("cream", Vector3(a.x * r, 0.001, a.y * r), Vector3(b.x * r, 0.001, b.y * r), Vector3(b.x * 0.03, 0.150, b.y * 0.03), Vector3(a.x * 0.03, 0.150, a.y * 0.03), n)
	k.ball("lamp", Vector3(0, 0.075, 0), 0.036)


## Wall panelling up to a chair rail: a skirting board, framed panels and a moulded cap.
static func _panelling(k: Parts, s: Vector3, o: Dictionary) -> void:
	var hx := s.x / 2.0
	var hz := s.z / 2.0
	var mat: String = o.get("finish", "walnut")
	k.box(mat, Vector3(-hx, 0, -hz + 0.012), Vector3(hx, s.y - 0.03, hz), 0.0)
	k.box(mat, Vector3(-hx, 0, -hz), Vector3(hx, 0.11, hz), 0.005)
	k.box(mat, Vector3(-hx, s.y - 0.04, -hz - 0.012), Vector3(hx, s.y, hz), 0.009)
	var n := maxi(1, int(round(s.x / 0.7)))
	for i in n:
		var x0 := -hx + s.x * i / n
		if s.x / n > 0.25:
			_raised_panel(k, mat, x0 + 0.05, x0 + s.x / n - 0.05, 0.17, s.y - 0.10, -hz + 0.012)


static func _mat(k: Parts, s: Vector3, _o: Dictionary) -> void:
	k.box("rubber", Vector3(-s.x / 2, 0, -s.z / 2), Vector3(s.x / 2, s.y * 0.7, s.z / 2), 0.003)
	k.box("planter", Vector3(-s.x / 2 + 0.05, 0, -s.z / 2 + 0.05), Vector3(s.x / 2 - 0.05, s.y, s.z / 2 - 0.05), 0.003)


## A striped shop awning on a wall behind it (+Z), sloping down to a scalloped valance.
static func _awning(k: Parts, s: Vector3, o: Dictionary) -> void:
	var n := maxi(3, int(round(s.x / 0.22)))
	if n % 2 == 0:
		n += 1
	var hz := s.z / 2.0
	var slope := Vector3(0, s.z, -(s.y - 0.2)).normalized()
	for i in n:
		var x0 := -s.x / 2 + s.x * i / n
		var x1 := x0 + s.x / n
		var mat: String = o.get("cloth", "napkin") if i % 2 == 0 else "linen"
		var a := Vector3(x0, 0.2, -hz)
		var b := Vector3(x1, 0.2, -hz)
		var c := Vector3(x1, s.y, hz)
		var d := Vector3(x0, s.y, hz)
		k.quad(mat, a, b, c, d, slope)
		k.quad(mat, a, b, c, d, -slope)
		var line := PackedVector2Array([Vector2(x1, 0.2), Vector2(x0, 0.2)])
		for j in 9:
			line.append(Vector2(lerpf(x0, x1, j / 8.0), 0.07 - 0.07 * sin(PI * j / 8.0)))
		k.flat(mat, line, -hz)
	for x in [-1.0, 1.0]:
		k.rod("iron", Vector3(x * (s.x / 2 - 0.02), 0.2, -hz + 0.02), Vector3(x * (s.x / 2 - 0.02), 0.25, hz), 0.012)


## A dark fascia board with raised lettering (added by `build`).
static func _shop_sign(k: Parts, s: Vector3, _o: Dictionary) -> void:
	k.box("walnut", Vector3(-s.x / 2, 0, -s.z / 2), Vector3(s.x / 2, s.y, s.z / 2), 0.008)
	for y in [0.02, s.y - 0.035]:
		k.box("brass", Vector3(-s.x / 2 + 0.03, y, -s.z / 2 - 0.004), Vector3(s.x / 2 - 0.03, y + 0.012, -s.z / 2), 0.0)


## A pair of curtains drawn back to the ends of a rail.
static func _curtain(k: Parts, s: Vector3, _o: Dictionary) -> void:
	k.rod("brass", Vector3(-s.x / 2, s.y - 0.03, 0), Vector3(s.x / 2, s.y - 0.03, 0), 0.012, 10)
	for x in [-1.0, 1.0]:
		k.ball("brass", Vector3(x * s.x / 2, s.y - 0.03, 0), 0.024)
		var w := 0.34
		var x0: float = x * (s.x / 2 - 0.03) - (w if x > 0.0 else 0.0)
		const N := 28
		for i in N:
			var p := []
			for t in [i / float(N), (i + 1) / float(N)]:
				p.append(Vector3(x0 + w * t, 0, sin(t * TAU * 5.0) * s.z * 0.34))
			var n: Vector3 = Vector3(p[1].z - p[0].z, 0, -(p[1].x - p[0].x)).normalized()
			var up := Vector3(0, s.y - 0.02, 0)
			k.quad("curtain", p[0], p[1], p[1] + up, p[0] + up, n)
			k.quad("curtain", p[0], p[1], p[1] + up, p[0] + up, -n)


# ---------------------------------------------------------------- the kitchen

## A row of stainless legs with bullet feet under a box of half size (hx, hz), up to height y.
static func _legs(k: Parts, hx: float, hz: float, y: float) -> void:
	for x in [-1.0, 1.0]:
		for z in [-1.0, 1.0]:
			k.rod("steel", Vector3(x * (hx - 0.05), 0.03, z * (hz - 0.05)), Vector3(x * (hx - 0.05), y, z * (hz - 0.05)), 0.019, 10)
			k.turn("steel_dark", Vector3(x * (hx - 0.05), 0, z * (hz - 0.05)), [[0.012, 0.0], [0.022, 0.03]], 10)


static func _knob(k: Parts, p: Vector3, mat := "black") -> void:
	k.rod("chrome", p, p + Vector3(0, 0, -0.006), 0.028, 14)
	k.rod(mat, p, p + Vector3(0, 0, -0.032), 0.020, 12)
	k.box(mat, p + Vector3(-0.005, -0.020, -0.042), p + Vector3(0.005, 0.020, -0.03), 0.002)


## A gas range: open burners with iron grates and pots over an oven, a riser at the back.
static func _range(k: Parts, s: Vector3, _o: Dictionary) -> void:
	var hx := s.x / 2.0
	var hz := s.z / 2.0
	_legs(k, hx, hz, 0.15)
	k.box("steel", Vector3(-hx, 0.14, -hz + 0.04), Vector3(hx, s.y - 0.04, hz), 0.006)
	k.box("steel_dark", Vector3(-hx + 0.02, s.y - 0.04, -hz + 0.06), Vector3(hx - 0.02, s.y - 0.03, hz - 0.04), 0.0)
	k.box("steel", Vector3(-hx, s.y - 0.16, -hz), Vector3(hx, s.y - 0.02, -hz + 0.06), 0.010)
	k.box("steel", Vector3(-hx, s.y - 0.04, hz - 0.05), Vector3(hx, s.y + 0.28, hz), 0.006)
	var doors := maxi(1, int(round(s.x / 0.9)))
	for i in doors:
		var x0 := -hx + s.x * i / doors + 0.06
		var x1 := -hx + s.x * (i + 1) / doors - 0.06
		k.box("steel", Vector3(x0, 0.20, -hz + 0.015), Vector3(x1, s.y - 0.20, -hz + 0.045), 0.008)
		k.box("black", Vector3(x0 + 0.12, 0.32, -hz + 0.010), Vector3(x1 - 0.12, s.y - 0.34, -hz + 0.02), 0.003)
		_handle(k, x0 + 0.05, x1 - 0.05, s.y - 0.25, -hz + 0.015)
	var cols := maxi(2, int(round(s.x / 0.42)))
	for i in cols:
		var x := -hx + s.x * (i + 0.5) / cols
		_knob(k, Vector3(x - 0.06, s.y - 0.09, -hz), "red")
		_knob(k, Vector3(x + 0.06, s.y - 0.09, -hz), "red")
		for z in [-0.17, 0.15]:
			k.turn("iron", Vector3(x, s.y - 0.03, z), [[0.0, 0.0], [0.05, 0.0], [0.045, 0.014], [0.0, 0.016]], 16)
			for a in 4:
				var d := Vector2.from_angle(PI / 2.0 * a + PI / 4.0)
				k.box("iron", Vector3(x, 0, z) + Vector3(minf(d.x * 0.03, d.x * 0.19), s.y - 0.012, -0.007 + d.y * 0.11), Vector3(x, 0, z) + Vector3(maxf(d.x * 0.03, d.x * 0.19), s.y, 0.007 + d.y * 0.11), 0.0)
			k.box("iron", Vector3(x - 0.19, s.y - 0.014, z - 0.15), Vector3(x - 0.176, s.y, z + 0.15), 0.0)
			k.box("iron", Vector3(x + 0.176, s.y - 0.014, z - 0.15), Vector3(x + 0.19, s.y, z + 0.15), 0.0)
			k.box("iron", Vector3(x - 0.007, s.y - 0.014, z - 0.15), Vector3(x + 0.007, s.y, z + 0.15), 0.0)
		if i % 2 == 0:
			_pot(k, Vector3(x, s.y, 0.15), 0.13, 0.20)
		elif i % 4 == 1:
			_pan(k, Vector3(x, s.y, -0.17))


static func _handle(k: Parts, x0: float, x1: float, y: float, z: float) -> void:
	k.rod("chrome", Vector3(x0, y, z - 0.045), Vector3(x1, y, z - 0.045), 0.011, 10)
	for x in [x0 + 0.03, x1 - 0.03]:
		k.rod("chrome", Vector3(x, y, z), Vector3(x, y, z - 0.045), 0.008)


static func _pot(k: Parts, p: Vector3, r: float, h: float) -> void:
	k.turn("steel", p, [[0.0, 0.0], [r, 0.0], [r, h], [r + 0.005, h], [r + 0.005, h + 0.008], [r * 0.2, h + 0.03], [0.0, h + 0.03]], 22)
	k.turn("black", p + Vector3(0, h + 0.03, 0), [[0.008, 0.0], [0.018, 0.02], [0.0, 0.028]], 10)
	for x in [-1.0, 1.0]:
		k.rod("steel", p + Vector3(x * (r + 0.03), h * 0.72, -0.035), p + Vector3(x * (r + 0.03), h * 0.72, 0.035), 0.005, 6)
		for z in [-1.0, 1.0]:
			k.rod("steel", p + Vector3(x * r, h * 0.72, z * 0.035), p + Vector3(x * (r + 0.03), h * 0.72, z * 0.035), 0.005, 6)


static func _pan(k: Parts, p: Vector3) -> void:
	k.turn("iron", p, [[0.0, 0.0], [0.11, 0.0], [0.14, 0.045], [0.134, 0.045], [0.107, 0.005], [0.0, 0.005]], 20)
	k.rod("iron", p + Vector3(0.09, 0.04, -0.10), p + Vector3(0.21, 0.065, -0.24), 0.009)


## Deep fryers side by side: oil wells with wire baskets hung over them, a flue at the back.
static func _fryer(k: Parts, s: Vector3, _o: Dictionary) -> void:
	var hx := s.x / 2.0
	var hz := s.z / 2.0
	_legs(k, hx, hz, 0.15)
	k.box("steel", Vector3(-hx, 0.14, -hz + 0.02), Vector3(hx, s.y - 0.12, hz), 0.006)
	k.box("steel", Vector3(-hx, s.y - 0.12, hz - 0.10), Vector3(hx, s.y + 0.22, hz), 0.006)
	var n := maxi(1, int(round(s.x / 0.42)))
	for i in n:
		var x0 := -hx + s.x * i / n
		var x1 := x0 + s.x / n
		k.box("steel", Vector3(x0 + 0.03, 0.18, -hz), Vector3(x1 - 0.03, s.y - 0.27, -hz + 0.03), 0.008)
		k.box("chrome", Vector3((x0 + x1) / 2 - 0.05, s.y - 0.33, -hz - 0.015), Vector3((x0 + x1) / 2 + 0.05, s.y - 0.315, -hz), 0.003)
		_knob(k, Vector3((x0 + x1) / 2, s.y - 0.19, -hz + 0.02), "red")
		# The well: a rim round the oil.
		k.box("steel", Vector3(x0, s.y - 0.12, -hz), Vector3(x1, s.y, -hz + 0.07), 0.010)
		k.box("steel", Vector3(x0, s.y - 0.12, hz - 0.14), Vector3(x1, s.y, hz - 0.10), 0.006)
		k.box("steel", Vector3(x0, s.y - 0.12, -hz + 0.05), Vector3(x0 + 0.04, s.y, hz - 0.10), 0.006)
		k.box("steel", Vector3(x1 - 0.04, s.y - 0.12, -hz + 0.05), Vector3(x1, s.y, hz - 0.10), 0.006)
		k.box("oil", Vector3(x0 + 0.03, s.y - 0.11, -hz + 0.06), Vector3(x1 - 0.03, s.y - 0.055, hz - 0.12), 0.0)
		var c := (x0 + x1) / 2.0
		var bw := s.x / n * 0.30
		for z in 6:
			k.rod("chrome", Vector3(c - bw, s.y + 0.03, -0.17 + z * 0.07), Vector3(c + bw, s.y + 0.03, -0.17 + z * 0.07), 0.002, 4)
			k.rod("chrome", Vector3(c - bw, s.y + 0.14, -0.17 + z * 0.07), Vector3(c - bw, s.y + 0.03, -0.17 + z * 0.07), 0.002, 4)
			k.rod("chrome", Vector3(c + bw, s.y + 0.14, -0.17 + z * 0.07), Vector3(c + bw, s.y + 0.03, -0.17 + z * 0.07), 0.002, 4)
		for y in [0.03, 0.085, 0.14]:
			for x in [-1.0, 1.0]:
				k.rod("chrome", Vector3(c + bw * x, s.y + y, -0.17), Vector3(c + bw * x, s.y + y, 0.18), 0.003, 5)
			for z in [-0.17, 0.18]:
				k.rod("chrome", Vector3(c - bw, s.y + y, z), Vector3(c + bw, s.y + y, z), 0.003, 5)
		k.rod("chrome", Vector3(c, s.y + 0.14, -0.17), Vector3(c, s.y + 0.20, -0.30), 0.005, 6)
		k.rod("blue", Vector3(c, s.y + 0.19, -0.28), Vector3(c, s.y + 0.25, -0.42), 0.012, 8)


## A flat griddle on a cabinet, with a splash guard and a grease gutter.
static func _griddle(k: Parts, s: Vector3, _o: Dictionary) -> void:
	var hx := s.x / 2.0
	var hz := s.z / 2.0
	_legs(k, hx, hz, 0.15)
	k.box("steel", Vector3(-hx, 0.14, -hz + 0.04), Vector3(hx, s.y - 0.22, hz), 0.006)
	k.box("steel", Vector3(-hx, s.y - 0.22, -hz), Vector3(hx, s.y - 0.04, hz), 0.008)
	k.box("steel_dark", Vector3(-hx + 0.03, s.y - 0.04, -hz + 0.09), Vector3(hx - 0.03, s.y - 0.015, hz - 0.03), 0.004)
	k.box("steel", Vector3(-hx, s.y - 0.05, hz - 0.03), Vector3(hx, s.y + 0.14, hz), 0.004)
	for x in [-1.0, 1.0]:
		k.box("steel", Vector3(minf(x * hx, x * (hx - 0.03)), s.y - 0.05, -hz + 0.10), Vector3(maxf(x * hx, x * (hx - 0.03)), s.y + 0.09, hz), 0.004)
	for i in 3:
		_knob(k, Vector3(-hx + s.x * (i + 0.5) / 3.0, s.y - 0.13, -hz), "black")
	for i in 2:
		var x0 := -hx + s.x * i / 2.0 + 0.03
		k.box("steel", Vector3(x0, 0.18, -hz + 0.015), Vector3(x0 + s.x / 2.0 - 0.06, s.y - 0.26, -hz + 0.045), 0.006)
		_handle(k, x0 + 0.06, x0 + s.x / 2.0 - 0.12, s.y - 0.31, -hz + 0.015)
	for i in 4:
		k.turn("stem", Vector3(-0.2 + 0.14 * i, s.y - 0.015, 0.04 * (i % 2)), [[0.05, 0.0], [0.052, 0.014], [0.0, 0.018]], 14)
	k.box("chrome", Vector3(0.24, s.y - 0.014, -0.22), Vector3(0.32, s.y - 0.011, -0.10), 0.0)
	k.rod("black", Vector3(0.28, s.y - 0.008, -0.22), Vector3(0.28, s.y + 0.01, -0.34), 0.011)


## Two convection ovens, one on the other, with glass doors.
static func _oven(k: Parts, s: Vector3, _o: Dictionary) -> void:
	var hx := s.x / 2.0
	var hz := s.z / 2.0
	_legs(k, hx, hz, 0.15)
	var h := (s.y - 0.15) / 2.0
	for i in 2:
		var y := 0.15 + h * i
		k.box("steel", Vector3(-hx, y, -hz + 0.03), Vector3(hx, y + h - 0.01, hz), 0.008)
		k.box("steel_dark", Vector3(-hx + 0.02, y + 0.03, -hz), Vector3(hx - 0.20, y + h - 0.05, -hz + 0.035), 0.006)
		k.box("black", Vector3(-hx + 0.09, y + 0.10, -hz - 0.003), Vector3(hx - 0.28, y + h - 0.14, -hz + 0.01), 0.002)
		_handle(k, -hx + 0.06, hx - 0.24, y + h - 0.09, -hz)
		k.box("black", Vector3(hx - 0.17, y + h - 0.16, -hz + 0.024), Vector3(hx - 0.04, y + h - 0.08, -hz + 0.032), 0.0)
		for j in 2:
			_knob(k, Vector3(hx - 0.105, y + 0.14 + 0.13 * j, -hz + 0.03))


## An exhaust hood: a stainless canopy with a sloped front, rows of grease filters and lamps
## inside it, wet chemical nozzles over the cook line and a filler panel up to the ceiling.
static func _hood(k: Parts, s: Vector3, o: Dictionary) -> void:
	var hx := s.x / 2.0
	var hz := s.z / 2.0
	var lip: float = o.get("canopy", 0.6)
	for x in [-1.0, 1.0]:
		var line := [Vector2(-hz, 0), Vector2(-hz, 0.16), Vector2(-hz + 0.22, lip), Vector2(hz, lip), Vector2(hz, 0)]
		for f in [0.0, 0.02]:
			var px: float = x * (hx - f)
			var n := Vector3(x if f == 0.0 else -x, 0, 0)
			for i in range(1, 4):
				k.tri("steel", [Vector3(px, line[0].y, line[0].x), Vector3(px, line[i].y, line[i].x), Vector3(px, line[i + 1].y, line[i + 1].x)], [n, n, n])
	k.box("steel", Vector3(-hx, 0, -hz), Vector3(hx, 0.16, -hz + 0.02), 0.004)
	k.quad("steel", Vector3(-hx, 0.16, -hz), Vector3(hx, 0.16, -hz), Vector3(hx, lip, -hz + 0.22), Vector3(-hx, lip, -hz + 0.22), Vector3(0, 0.22, -0.44).normalized())
	k.box("steel", Vector3(-hx, lip - 0.02, -hz + 0.22), Vector3(hx, lip, hz), 0.0)
	k.box("steel", Vector3(-hx, 0, hz - 0.02), Vector3(hx, lip, hz), 0.0)
	k.box("steel", Vector3(-hx + 0.05, lip, -hz + 0.24), Vector3(hx - 0.05, s.y, hz), 0.004)
	for i in int(s.x / 1.4):
		var x := -hx + s.x * (i + 0.5) / int(s.x / 1.4)
		k.box("steel_dark", Vector3(x - 0.004 + 0.7, lip, -hz + 0.236), Vector3(x + 0.004 + 0.7, s.y, -hz + 0.242), 0.0)
	k.rod("steel_dark", Vector3(-hx + 0.02, 0.012, -hz + 0.05), Vector3(hx - 0.02, 0.012, -hz + 0.05), 0.014)
	# Baffle filters in a slope at the back.
	var n_f := int(s.x / 0.5)
	for i in n_f:
		var x0 := -hx + 0.05 + (s.x - 0.1) * i / n_f
		k.at = Transform3D(Basis(Vector3.RIGHT, -0.75), Vector3(x0, 0.08, hz - 0.08))
		k.box("steel_dark", Vector3(0.005, 0, -0.03), Vector3((s.x - 0.1) / n_f - 0.005, 0.50, 0.0), 0.003)
		for j in 7:
			var x := 0.04 + j * ((s.x - 0.1) / n_f - 0.08) / 6.0
			k.box("steel", Vector3(x - 0.014, 0.02, -0.045), Vector3(x + 0.014, 0.48, -0.028), 0.004)
	k.at = Transform3D.IDENTITY
	for i in int(s.x / 1.6):
		var x := -hx + s.x * (i + 0.5) / int(s.x / 1.6)
		k.box("lamp", Vector3(x - 0.11, lip - 0.09, -hz + 0.28), Vector3(x + 0.11, lip - 0.02, -hz + 0.42), 0.02)
	k.rod("chrome", Vector3(-hx + 0.05, lip - 0.12, -0.02), Vector3(hx - 0.05, lip - 0.12, -0.02), 0.009, 8)
	for i in int(s.x / 0.8):
		var x := -hx + s.x * (i + 0.5) / int(s.x / 0.8)
		k.rod("chrome", Vector3(x, lip - 0.12, -0.02), Vector3(x, 0.20, -0.02), 0.007, 8)
		k.turn("brass", Vector3(x, 0.15, -0.02), [[0.0, 0.0], [0.016, 0.0], [0.012, 0.05]], 10)


## A stainless work table with an undershelf, laid out for cooking.
static func _prep_table(k: Parts, s: Vector3, o: Dictionary) -> void:
	var hx := s.x / 2.0
	var hz := s.z / 2.0
	k.box("steel", Vector3(-hx, s.y - 0.04, -hz), Vector3(hx, s.y, hz), 0.008)
	var bays := maxi(1, int(round(s.x / 1.8)))
	for i in bays + 1:
		for z in [-1.0, 1.0]:
			var x := clampf(-hx + s.x * i / bays, -hx + 0.06, hx - 0.06)
			k.rod("steel", Vector3(x, 0, z * (hz - 0.06)), Vector3(x, s.y - 0.04, z * (hz - 0.06)), 0.020, 10)
	k.box("steel", Vector3(-hx + 0.05, 0.24, -hz + 0.05), Vector3(hx - 0.05, 0.265, hz - 0.05), 0.004)
	var x := -hx + 0.35
	while x < hx - 0.3:
		match k.rng.randi() % 4:
			0: _pot(k, Vector3(x, 0.265, 0.0), 0.15, 0.24)
			1:
				for j in 5:
					k.box("chrome", Vector3(x - 0.2, 0.267 + j * 0.022, -0.15), Vector3(x + 0.2, 0.28 + j * 0.022, 0.15), 0.004)
			2:
				k.box("white", Vector3(x - 0.2, 0.267, -0.17), Vector3(x + 0.2, 0.46, 0.17), 0.012)
				k.box("blue", Vector3(x - 0.21, 0.46, -0.18), Vector3(x + 0.21, 0.485, 0.18), 0.008)
			_:
				for j in 3:
					k.turn("steel", Vector3(x, 0.267 + j * 0.03, 0), [[0.08, 0.0], [0.16, 0.10], [0.165, 0.10]], 18)
		x += k.rng.randf_range(0.5, 0.75)
	if o.get("bare", false):
		return
	# A cutting board with vegetables and a knife, steam pans, bottles and a mixing bowl.
	k.box("cream", Vector3(-hx + 0.4, s.y, -0.20), Vector3(-hx + 0.95, s.y + 0.02, 0.16), 0.006)
	k.box("chrome", Vector3(-hx + 0.50, s.y + 0.021, -0.14), Vector3(-hx + 0.70, s.y + 0.024, -0.10), 0.0)
	k.box("black", Vector3(-hx + 0.70, s.y + 0.020, -0.135), Vector3(-hx + 0.82, s.y + 0.036, -0.112), 0.005)
	for i in 4:
		k.ball("red", Vector3(-hx + 0.55 + 0.075 * i, s.y + 0.05, 0.05 + 0.03 * (i % 2)), 0.032, 0.85)
		k.ball("leaf_light", Vector3(-hx + 0.55 + 0.075 * i, s.y + 0.077, 0.05 + 0.03 * (i % 2)), 0.008, 0.6, 6)
	k.ball("leaf_light", Vector3(-hx + 0.87, s.y + 0.08, 0.02), 0.075, 0.85)
	for i in 4:
		var c := 0.0 + 0.21 * i
		k.box("chrome", Vector3(c, s.y, 0.0), Vector3(c + 0.19, s.y + 0.09, 0.32), 0.008)
		k.box(["leaf_light", "red", "cream", "yellow"][i], Vector3(c + 0.015, s.y + 0.085, 0.015), Vector3(c + 0.175, s.y + 0.096, 0.305), 0.004)
	k.turn("steel", Vector3(hx - 0.5, s.y, 0.0), [[0.0, 0.0], [0.07, 0.0], [0.16, 0.12], [0.166, 0.12], [0.158, 0.115], [0.07, 0.01], [0.0, 0.01]], 22)
	for i in 3:
		k.turn(["red", "yellow", "cream"][i], Vector3(hx - 0.9 - 0.08 * i, s.y, 0.22), [[0.0, 0.0], [0.028, 0.0], [0.028, 0.15], [0.008, 0.18], [0.004, 0.22], [0.0, 0.22]], 12)


## A three-bowl sink with drainboards, a splashback, taps and a spray hose on a spring.
static func _sink_unit(k: Parts, s: Vector3, _o: Dictionary) -> void:
	var hx := s.x / 2.0
	var hz := s.z / 2.0
	_legs(k, hx, hz, s.y - 0.05)
	var b0 := -0.75
	var b1 := 0.75
	for side in [[-hx, b0], [b1, hx]]:
		k.box("steel", Vector3(side[0], s.y - 0.05, -hz), Vector3(side[1], s.y, hz), 0.008)
	k.box("steel", Vector3(-hx, s.y - 0.05, hz - 0.05), Vector3(hx, s.y + 0.25, hz), 0.006)
	k.box("steel", Vector3(b0, s.y - 0.05, -hz), Vector3(b1, s.y, -hz + 0.06), 0.006)
	k.box("steel", Vector3(b0, s.y - 0.05, hz - 0.12), Vector3(b1, s.y, hz - 0.04), 0.004)
	for i in 3:
		var x0 := b0 + 0.5 * i
		for wall in [[Vector3(x0, 0.5, -hz + 0.04), Vector3(x0 + 0.02, s.y, hz - 0.10)], [Vector3(x0 + 0.48, 0.5, -hz + 0.04), Vector3(x0 + 0.5, s.y, hz - 0.10)],
				[Vector3(x0, 0.5, -hz + 0.04), Vector3(x0 + 0.5, s.y, -hz + 0.06)], [Vector3(x0, 0.5, hz - 0.12), Vector3(x0 + 0.5, s.y, hz - 0.10)],
				[Vector3(x0, 0.5, -hz + 0.04), Vector3(x0 + 0.5, 0.52, hz - 0.10)]]:
			k.box("steel", wall[0], wall[1], 0.0)
		k.rod("steel_dark", Vector3(x0 + 0.25, 0.30, 0), Vector3(x0 + 0.25, 0.5, 0), 0.022)
	k.rod("steel_dark", Vector3(b0 + 0.25, 0.30, 0), Vector3(b1 - 0.25, 0.30, 0), 0.022)
	for x in [-0.25, 0.25]:
		k.rod("chrome", Vector3(x, s.y + 0.14, hz - 0.05), Vector3(x, s.y + 0.14, hz - 0.10), 0.014)
		k.rod("chrome", Vector3(x, s.y + 0.14, hz - 0.10), Vector3(x, s.y + 0.28, hz - 0.10), 0.010)
		k.rod("chrome", Vector3(x, s.y + 0.28, hz - 0.10), Vector3(x, s.y + 0.26, hz - 0.34), 0.010)
		k.rod("chrome", Vector3(x, s.y + 0.265, hz - 0.33), Vector3(x, s.y + 0.21, hz - 0.33), 0.011)
	k.rod("chrome", Vector3(0.62, s.y + 0.14, hz - 0.08), Vector3(0.62, s.y + 0.50, hz - 0.08), 0.012)
	k.rod("rubber", Vector3(0.62, s.y + 0.49, hz - 0.08), Vector3(0.62, s.y + 0.53, hz - 0.24), 0.013)
	k.rod("rubber", Vector3(0.62, s.y + 0.53, hz - 0.24), Vector3(0.62, s.y + 0.30, hz - 0.30), 0.013)
	k.rod("chrome", Vector3(0.62, s.y + 0.30, hz - 0.30), Vector3(0.62, s.y + 0.20, hz - 0.33), 0.020)
	# Dishes: a rack of plates one side, clean towels the other.
	k.box("grey", Vector3(-hx + 0.12, s.y, -0.22), Vector3(-hx + 0.62, s.y + 0.05, 0.22), 0.006)
	for i in 9:
		k.at = Transform3D(Basis(Vector3.BACK, PI / 2.0), Vector3(-hx + 0.17 + i * 0.045, s.y + 0.15, 0))
		k.turn("porcelain", Vector3.ZERO, [[0.0, 0.0], [0.08, 0.0], [0.12, 0.012], [0.12, 0.016], [0.0, 0.006]], 18)
	k.at = Transform3D.IDENTITY
	for i in 5:
		k.box("linen" if i % 2 else "sky", Vector3(hx - 0.55, s.y + i * 0.024, -0.12), Vector3(hx - 0.2, s.y + i * 0.024 + 0.022, 0.12), 0.009)


## A wall shelf on brackets with stacked plates, bowls and jugs.
static func _dish_shelf(k: Parts, s: Vector3, _o: Dictionary) -> void:
	var hx := s.x / 2.0
	var hz := s.z / 2.0
	k.box("steel", Vector3(-hx, 0.10, -hz), Vector3(hx, 0.125, hz), 0.005)
	for x in [-hx + 0.15, 0.0, hx - 0.15]:
		k.box("steel", Vector3(x - 0.012, 0.0, hz - 0.03), Vector3(x + 0.012, 0.10, hz), 0.0)
		k.rod("steel", Vector3(x, 0.02, hz - 0.02), Vector3(x, 0.10, -hz + 0.05), 0.007, 6)
	var x := -hx + 0.17
	while x < hx - 0.14:
		if k.rng.randf() < 0.6:
			for j in k.rng.randi_range(5, 12):
				k.turn("porcelain", Vector3(x, 0.126 + j * 0.011, 0), [[0.07, 0.0], [0.115, 0.012], [0.117, 0.015], [0.07, 0.006], [0.0, 0.006]], 20)
		else:
			for j in k.rng.randi_range(2, 4):
				k.turn("porcelain", Vector3(x, 0.126 + j * 0.022, 0), [[0.03, 0.0], [0.066, 0.035], [0.072, 0.06], [0.068, 0.06], [0.03, 0.012], [0.0, 0.010]], 18)
		x += 0.29


## A two-door reach-in refrigerator.
static func _fridge(k: Parts, s: Vector3, _o: Dictionary) -> void:
	var hx := s.x / 2.0
	var hz := s.z / 2.0
	for x in [-1.0, 1.0]:
		for z in [-1.0, 1.0]:
			k.rod("rubber", Vector3(x * (hx - 0.08) - 0.015, 0.05, z * (hz - 0.08)), Vector3(x * (hx - 0.08) + 0.015, 0.05, z * (hz - 0.08)), 0.05, 14)
	k.box("steel", Vector3(-hx, 0.10, -hz + 0.05), Vector3(hx, s.y, hz), 0.008)
	k.box("black", Vector3(-hx + 0.02, s.y - 0.20, -hz + 0.035), Vector3(hx - 0.02, s.y - 0.04, -hz + 0.055), 0.003)
	for i in 6:
		k.box("steel_dark", Vector3(-hx + 0.06, s.y - 0.185 + i * 0.022, -hz + 0.030), Vector3(hx - 0.42, s.y - 0.175 + i * 0.022, -hz + 0.04), 0.0)
	k.box("screen", Vector3(hx - 0.30, s.y - 0.15, -hz + 0.032), Vector3(hx - 0.16, s.y - 0.09, -hz + 0.04), 0.0)
	var n := maxi(1, int(round(s.x / 0.75)))
	for i in n:
		var x0 := -hx + s.x * i / n + 0.012
		var x1 := -hx + s.x * (i + 1) / n - 0.012
		k.box("steel", Vector3(x0, 0.14, -hz), Vector3(x1, s.y - 0.22, -hz + 0.045), 0.010)
		var x := x1 - 0.06 if i % 2 == 0 else x0 + 0.06
		k.rod("chrome", Vector3(x, 0.85, -hz - 0.04), Vector3(x, 1.30, -hz - 0.04), 0.012, 10)
		for y in [0.88, 1.27]:
			k.rod("chrome", Vector3(x, y, -hz), Vector3(x, y, -hz - 0.04), 0.009)


# ---------------------------------------------------------------- offices, stores and plant

## An office desk with drawers: a monitor and keyboard (front is the sitter's side), a printer,
## a phone, a lamp and paperwork.
static func _desk(k: Parts, s: Vector3, _o: Dictionary) -> void:
	var hx := s.x / 2.0
	var hz := s.z / 2.0
	var y := s.y
	k.box("oak", Vector3(-hx, y - 0.03, -hz), Vector3(hx, y, hz), 0.005)
	k.box("grey", Vector3(-hx + 0.03, 0.0, -hz + 0.05), Vector3(-hx + 0.45, y - 0.03, -hz + 0.62), 0.004)
	for i in 3:
		var y0 := 0.05 + (y - 0.10) * i / 3.0
		k.box("grey", Vector3(-hx + 0.045, y0, -hz + 0.035), Vector3(-hx + 0.435, y0 + (y - 0.10) / 3.0 - 0.012, -hz + 0.055), 0.004)
		k.box("chrome", Vector3(-hx + 0.18, y0 + 0.13, -hz + 0.022), Vector3(-hx + 0.30, y0 + 0.142, -hz + 0.036), 0.002)
	k.box("grey", Vector3(hx - 0.05, 0.0, -hz + 0.05), Vector3(hx - 0.02, y - 0.03, hz - 0.05), 0.003)
	k.box("grey", Vector3(-hx + 0.03, 0.25, hz - 0.06), Vector3(hx - 0.03, y - 0.03, hz - 0.04), 0.003)
	_monitor(k, Vector3(-0.07, y, 0.02))
	# A notepad with a pen across it, and a phone behind it.
	k.box("paper", Vector3(-hx + 0.12, y, -0.33), Vector3(-hx + 0.33, y + 0.012, -0.04), 0.0)
	k.rod("blue", Vector3(-hx + 0.17, y + 0.016, -0.25), Vector3(-hx + 0.28, y + 0.016, -0.15), 0.004, 6)
	k.turn("porcelain", Vector3(0.36, y, -hz + 0.20), [[0.0, 0.0], [0.036, 0.0], [0.040, 0.095], [0.036, 0.095], [0.033, 0.01], [0.0, 0.01]], 16)
	_phone(k, Vector3(-hx + 0.23, y, hz - 0.24))
	_printer(k, Vector3(hx - 0.26, y, hz - 0.24))


## A desk phone facing -Z: the handset lies in its cradle on the user's left (+X), keys beside it.
static func _phone(k: Parts, p: Vector3) -> void:
	k.at = Transform3D(Basis(Vector3.UP, -0.15) * Basis(Vector3.RIGHT, -0.16), p + Vector3(0, 0.018, 0))
	k.box("black", Vector3(-0.10, -0.012, -0.09), Vector3(0.10, 0.030, 0.09), 0.008)
	k.box("steel_dark", Vector3(0.042, 0.040, -0.075), Vector3(0.082, 0.056, 0.075), 0.008)
	for z in [-0.075, 0.075]:
		k.box("steel_dark", Vector3(0.036, 0.028, z - 0.022), Vector3(0.088, 0.050, z + 0.022), 0.008)
	for i in 3:
		for j in 4:
			k.box("grey", Vector3(-0.075 + i * 0.030, 0.030, -0.070 + j * 0.022), Vector3(-0.053 + i * 0.030, 0.034, -0.055 + j * 0.022), 0.001)
	k.quad("screen", Vector3(-0.078, 0.031, 0.035), Vector3(0.012, 0.031, 0.035), Vector3(0.012, 0.031, 0.072), Vector3(-0.078, 0.031, 0.072), Vector3.UP)
	k.at = Transform3D.IDENTITY


static func _monitor(k: Parts, p: Vector3) -> void:
	k.box("black", p + Vector3(-0.12, 0, 0.10), p + Vector3(0.12, 0.012, 0.28), 0.004)
	k.box("black", p + Vector3(-0.025, 0.012, 0.19), p + Vector3(0.025, 0.20, 0.21), 0.004)
	k.box("black", p + Vector3(-0.28, 0.11, 0.155), p + Vector3(0.28, 0.45, 0.185), 0.006)
	var z := 0.1535
	k.quad("screen", p + Vector3(-0.268, 0.125, z), p + Vector3(0.268, 0.125, z), p + Vector3(0.268, 0.438, z), p + Vector3(-0.268, 0.438, z), Vector3(0, 0, -1))
	# A document open beside a list, and a bar along the bottom.
	k.at = Transform3D(k.at.basis, k.at * p)
	_patch(k, "ui_white", -0.12, 0.16, 0.36, 0.25, z - 0.001)
	for i in 7:
		_patch(k, "screen", 0.22 - 0.30 + 0.05 * ((i * 5) % 3), 0.375 - i * 0.028, 0.30 - 0.05 * ((i * 5) % 3), 0.008, z - 0.002)
	for i in 5:
		_patch(k, "ui_green" if i == 1 else "ui_amber", -0.25, 0.37 - i * 0.04, 0.10, 0.022, z - 0.001)
	k.at = Transform3D(k.at.basis, k.at * -p)
	k.box("black", p + Vector3(-0.21, 0, -0.30), p + Vector3(0.21, 0.018, -0.16), 0.005)
	for r in 4:
		k.box("grey", p + Vector3(-0.20, 0.018, -0.288 + r * 0.031), p + Vector3(0.20, 0.022, -0.262 + r * 0.031), 0.0)
	k.ball("black", p + Vector3(-0.28, 0.008, -0.23), 0.032, 0.55)


static func _printer(k: Parts, p: Vector3) -> void:
	k.box("white", p + Vector3(-0.22, 0, -0.19), p + Vector3(0.22, 0.20, 0.19), 0.014)
	k.box("black", p + Vector3(-0.17, 0.07, -0.196), p + Vector3(0.17, 0.12, -0.17), 0.003)
	k.box("paper", p + Vector3(-0.11, 0.075, -0.29), p + Vector3(0.11, 0.080, -0.18), 0.0)
	k.box("grey", p + Vector3(-0.19, 0.20, -0.15), p + Vector3(0.19, 0.225, 0.16), 0.008)
	k.box("screen", p + Vector3(-0.19, 0.14, -0.193), p + Vector3(-0.10, 0.18, -0.188), 0.0)


static func _file_cabinet(k: Parts, s: Vector3, _o: Dictionary) -> void:
	var hx := s.x / 2.0
	var hz := s.z / 2.0
	k.box("grey", Vector3(-hx, 0, -hz + 0.02), Vector3(hx, s.y, hz), 0.005)
	var n := maxi(2, int(round(s.y / 0.33)))
	for i in n:
		var y0 := 0.03 + (s.y - 0.05) * i / n
		var y1 := 0.03 + (s.y - 0.05) * (i + 1) / n - 0.012
		k.box("grey", Vector3(-hx + 0.015, y0, -hz), Vector3(hx - 0.015, y1, -hz + 0.025), 0.005)
		k.box("chrome", Vector3(-0.07, y1 - 0.12, -hz - 0.018), Vector3(0.07, y1 - 0.105, -hz), 0.004)
		k.box("paper", Vector3(-0.04, y1 - 0.075, -hz - 0.003), Vector3(0.04, y1 - 0.045, -hz), 0.0)


static func _carton(k: Parts, lo: Vector3, hi: Vector3) -> void:
	k.box("card" if k.rng.randf() < 0.6 else "card_dark", lo, hi, 0.004)
	var c := (lo.x + hi.x) / 2.0
	k.box("tape", Vector3(c - 0.025, lo.y + (hi.y - lo.y) * 0.72, lo.z - 0.001), Vector3(c + 0.025, hi.y + 0.001, hi.z + 0.001), 0.0)
	k.box("paper", Vector3(lo.x + 0.03, lo.y + 0.05, lo.z - 0.001), Vector3(lo.x + 0.03 + minf(0.12, (hi.x - lo.x) * 0.35), lo.y + 0.12, lo.z), 0.0)


## Chrome wire shelving stacked with cartons, tins and jars.
static func _wire_rack(k: Parts, s: Vector3, _o: Dictionary) -> void:
	var hx := s.x / 2.0
	var hz := s.z / 2.0
	var bays := maxi(1, int(round(s.x / 1.3)))
	for i in bays + 1:
		var x := clampf(-hx + s.x * i / bays, -hx + 0.02, hx - 0.02)
		for z in [-1.0, 1.0]:
			k.rod("chrome", Vector3(x, 0, z * (hz - 0.02)), Vector3(x, s.y, z * (hz - 0.02)), 0.013, 8)
	const SHELVES := 4
	for j in SHELVES:
		var y := 0.15 + (s.y - 0.20) * j / (SHELVES - 1)
		for z in [-1.0, 1.0]:
			for dy in [0.0, -0.03]:
				k.rod("chrome", Vector3(-hx + 0.02, y + dy, z * (hz - 0.02)), Vector3(hx - 0.02, y + dy, z * (hz - 0.02)), 0.004, 5)
		k.box("steel", Vector3(-hx + 0.02, y - 0.004, -hz + 0.02), Vector3(hx - 0.02, y, hz - 0.02), 0.0)
		var room := (s.y - 0.20) / (SHELVES - 1) - 0.08 if j < SHELVES - 1 else 0.0
		var x := -hx + 0.08
		while room > 0.0 and x < hx - 0.35:
			var w := k.rng.randf_range(0.26, 0.42)
			match k.rng.randi() % 4:
				0, 1:
					_carton(k, Vector3(x, y, -hz + 0.05 + k.rng.randf() * 0.05), Vector3(x + w, y + room * k.rng.randf_range(0.5, 0.95), hz - 0.08))
				2:
					for a in 3:
						for b in 2:
							var p := Vector3(x + 0.07 + a * 0.12, y + b * 0.135, -hz + 0.13)
							k.cyl("steel", p, 0.052, 0.13, 14)
							k.turn(["red", "green", "yellow"][(a + b) % 3], p, [[0.0528, 0.018], [0.0528, 0.112]], 14)
					w = 0.38
				_:
					for a in 3:
						var p := Vector3(x + 0.06 + a * 0.11, y, -hz + 0.12)
						k.turn("cream", p, [[0.0, 0.0], [0.045, 0.0], [0.045, 0.15], [0.036, 0.17], [0.0, 0.17]], 14)
						k.cyl("red", p + Vector3(0, 0.17, 0), 0.039, 0.02, 14)
					w = 0.36
			x += w + 0.05


## Cartons stacked on a pallet.
static func _cartons(k: Parts, s: Vector3, _o: Dictionary) -> void:
	var hx := s.x / 2.0
	var hz := s.z / 2.0
	for i in 5:
		var z := -hz + (s.z - 0.09) * i / 4.0
		k.box("oak", Vector3(-hx, 0.09, z), Vector3(hx, 0.11, z + 0.09), 0.003)
	for x in [-hx, -0.045, hx - 0.09]:
		k.box("oak", Vector3(x, 0, -hz), Vector3(x + 0.09, 0.09, hz), 0.003)
	var y := 0.11
	while y < s.y - 0.2:
		var h := minf(0.32, s.y - y)
		for ix in 2:
			for iz in 2:
				if y > 0.3 and k.rng.randf() < 0.25:
					continue
				var j := k.rng.randf() * 0.03
				_carton(k, Vector3(-hx + hx * ix + 0.01 + j, y, -hz + hz * iz + 0.01), Vector3(-hx + hx * (ix + 1) - 0.02 + j, y + h - 0.004, -hz + hz * (iz + 1) - 0.02))
		y += h


## Electrical panelboards side by side with conduits up the wall.
static func _panelboard(k: Parts, s: Vector3, _o: Dictionary) -> void:
	var hz := s.z / 2.0
	var n := maxi(1, int(round(s.x / 0.6)))
	k.box("grey", Vector3(-s.x / 2, 0, hz - 0.02), Vector3(s.x / 2, s.y, hz), 0.0)
	for i in n:
		var x0 := -s.x / 2 + s.x * i / n + 0.04
		var x1 := -s.x / 2 + s.x * (i + 1) / n - 0.04
		var top := s.y - (0.15 if i % 2 == 0 else 0.45)
		var foot := 0.35 if i % 2 == 0 else 0.75
		k.box("grey", Vector3(x0, foot, -hz + 0.02), Vector3(x1, top, hz - 0.02), 0.005)
		k.box("grey", Vector3(x0 + 0.03, foot + 0.05, -hz), Vector3(x1 - 0.03, top - 0.05, -hz + 0.022), 0.005)
		k.box("black", Vector3(x0 + 0.05, (foot + top) / 2, -hz - 0.010), Vector3(x0 + 0.075, (foot + top) / 2 + 0.09, -hz), 0.003)
		k.box("yellow", Vector3(-0.06 + (x0 + x1) / 2, top - 0.22, -hz - 0.002), Vector3(0.06 + (x0 + x1) / 2, top - 0.13, -hz), 0.0)
		k.box("paper", Vector3(-0.05 + (x0 + x1) / 2, top - 0.30, -hz - 0.002), Vector3(0.05 + (x0 + x1) / 2, top - 0.25, -hz), 0.0)
		for j in 3:
			var x := lerpf(x0 + 0.08, x1 - 0.08, j / 2.0)
			k.rod("steel", Vector3(x, top, hz - 0.08), Vector3(x, s.y + 1.95, hz - 0.08), 0.014, 8)
			k.rod("steel", Vector3(x, top, hz - 0.08), Vector3(x, top + 0.03, hz - 0.08), 0.022, 8)


# ---------------------------------------------------------------- restrooms and halls

## A toilet in a stall of laminate partitions raised off the floor; the door stands ajar.
static func _toilet_stall(k: Parts, s: Vector3, o: Dictionary) -> void:
	var hx := s.x / 2.0
	var hz := s.z / 2.0
	const T := 0.025
	for x in ([-1.0, 1.0] if o.get("both", true) else [float(o.get("wall_side", 1.0))]):
		k.box("stall", Vector3(x * hx - (T if x > 0 else 0.0), 0.25, -hz), Vector3(x * hx + (0.0 if x > 0 else T), s.y, hz), 0.004)
	var gap := 0.62
	k.box("stall", Vector3(-hx, 0.0, -hz), Vector3(-gap / 2, s.y + 0.05, -hz + T), 0.004)
	k.box("stall", Vector3(gap / 2, 0.0, -hz), Vector3(hx, s.y + 0.05, -hz + T), 0.004)
	k.rod("chrome", Vector3(-hx, s.y + 0.06, -hz + T / 2), Vector3(hx, s.y + 0.06, -hz + T / 2), 0.014)
	k.at = Transform3D(Basis(Vector3.UP, -0.14), Vector3(-gap / 2, 0, -hz + T))
	k.box("stall", Vector3(0.01, 0.28, 0), Vector3(gap - 0.01, s.y - 0.02, T), 0.004)
	k.box("chrome", Vector3(gap - 0.09, 1.0, -0.02), Vector3(gap - 0.04, 1.04, T + 0.02), 0.006)
	k.at = Transform3D.IDENTITY
	_toilet(k, Vector3(0, 0, hz))
	k.turn("steel", Vector3(-hx + 0.09, 0.62, hz - 0.72), [[0.0, 0.0], [0.055, 0.0], [0.055, 0.11], [0.0, 0.11]], 16)


## A floor-mounted bowl with a flush valve, its back to the wall at p.
static func _toilet(k: Parts, p: Vector3) -> void:
	k.at = Transform3D(Basis.from_scale(Vector3(0.82, 1, 1.12)), p + Vector3(0, 0, -0.42))
	k.turn("porcelain", Vector3.ZERO, [[0.0, 0.0], [0.13, 0.0], [0.115, 0.08], [0.13, 0.22], [0.205, 0.36], [0.215, 0.395], [0.15, 0.40], [0.12, 0.28], [0.0, 0.22]], 26)
	k.turn("black", Vector3(0, 0.40, 0), [[0.145, 0.0], [0.215, 0.0], [0.217, 0.018], [0.145, 0.022], [0.143, 0.0]], 26)
	k.at = Transform3D(Basis.IDENTITY, p)
	k.box("porcelain", Vector3(-0.10, 0.10, -0.26), Vector3(0.10, 0.36, 0), 0.03)
	k.rod("chrome", Vector3(0, 0.36, -0.10), Vector3(0, 0.72, -0.10), 0.016, 10)
	k.cyl("chrome", Vector3(0, 0.62, -0.10), 0.034, 0.10, 14)
	k.rod("chrome", Vector3(0, 0.66, -0.10), Vector3(0, 0.66, 0), 0.016, 10)
	k.rod("chrome", Vector3(0.03, 0.67, -0.10), Vector3(0.13, 0.66, -0.12), 0.007)
	k.at = Transform3D.IDENTITY


static func _urinal(k: Parts, s: Vector3, _o: Dictionary) -> void:
	var hx := s.x / 2.0
	var hz := s.z / 2.0
	k.box("porcelain", Vector3(-hx, 0.0, hz - 0.08), Vector3(hx, s.y - 0.25, hz), 0.03)
	k.at = Transform3D(Basis.from_scale(Vector3(1, 1, 0.95)), Vector3(0, 0, hz - 0.06))
	for i in 12:
		# The bowl: half a tapering drum, open at the top front.
		var a0 := PI + PI * i / 12.0
		var a1 := PI + PI * (i + 1) / 12.0
		var mid := (a0 + a1) / 2.0
		var n := Vector3(cos(mid), -0.15, sin(mid)).normalized()
		var low := 0.55
		var r := hx
		var t0 := (0.36 + 0.34 * pow(absf(cos(a0)), 2.0)) * 0.8
		var t1 := (0.36 + 0.34 * pow(absf(cos(a1)), 2.0)) * 0.8
		k.quad("porcelain", Vector3(cos(a0) * r * low, 0.0, sin(a0) * r * low), Vector3(cos(a1) * r * low, 0.0, sin(a1) * r * low), Vector3(cos(a1) * r, t1, sin(a1) * r * 1.2), Vector3(cos(a0) * r, t0, sin(a0) * r * 1.2), n)
		k.quad("porcelain", Vector3(cos(a0) * r * low * 0.8, 0.05, sin(a0) * r * low * 0.8), Vector3(cos(a1) * r * low * 0.8, 0.05, sin(a1) * r * low * 0.8), Vector3(cos(a1) * r * 0.9, t1, sin(a1) * r * 1.08), Vector3(cos(a0) * r * 0.9, t0, sin(a0) * r * 1.08), -n)
		k.quad("porcelain", Vector3(cos(a0) * r, t0, sin(a0) * r * 1.2), Vector3(cos(a1) * r, t1, sin(a1) * r * 1.2), Vector3(cos(a1) * r * 0.9, t1, sin(a1) * r * 1.08), Vector3(cos(a0) * r * 0.9, t0, sin(a0) * r * 1.08), Vector3.UP)
		k.tri("porcelain", [Vector3(0, 0.05, 0), Vector3(cos(a0) * r * low * 0.8, 0.05, sin(a0) * r * low * 0.8), Vector3(cos(a1) * r * low * 0.8, 0.05, sin(a1) * r * low * 0.8)], [Vector3.UP, Vector3.UP, Vector3.UP])
	k.at = Transform3D.IDENTITY
	k.rod("chrome", Vector3(0, s.y - 0.26, hz - 0.05), Vector3(0, s.y, hz - 0.05), 0.014, 10)
	k.cyl("chrome", Vector3(0, s.y - 0.12, hz - 0.05), 0.030, 0.10, 12)


## A counter with sunk basins and taps under a wide mirror, soap on the wall between.
static func _vanity(k: Parts, s: Vector3, _o: Dictionary) -> void:
	var hx := s.x / 2.0
	var hz := s.z / 2.0
	const Y := 0.84
	k.box("stone", Vector3(-hx, Y - 0.04, -hz), Vector3(hx, Y, hz), 0.008)
	k.box("stone", Vector3(-hx, Y, hz - 0.02), Vector3(hx, Y + 0.10, hz), 0.003)
	k.box("oak", Vector3(-hx + 0.02, Y - 0.22, -hz + 0.04), Vector3(hx - 0.02, Y - 0.04, -hz + 0.06), 0.003)
	for x in [-1.0, 1.0]:
		k.box("oak", Vector3(x * hx - (0.03 if x > 0 else 0.0), 0.3, -hz + 0.06), Vector3(x * hx + (0.0 if x > 0 else 0.03), Y - 0.04, hz), 0.003)
	var n := maxi(1, int(round(s.x / 0.8)))
	for i in n:
		var x := -hx + s.x * (i + 0.5) / n
		k.at = Transform3D(Basis.from_scale(Vector3(1.25, 1, 0.85)), Vector3(x, Y, -0.03))
		k.turn("porcelain", Vector3.ZERO, [[0.190, 0.001], [0.182, 0.012], [0.160, 0.010], [0.150, 0.003]], 26)
		k.turn("sky", Vector3.ZERO, [[0.152, 0.004], [0.10, 0.0025], [0.0, 0.002]], 22)
		k.turn("chrome", Vector3.ZERO, [[0.022, 0.004], [0.0, 0.006]], 12)
		k.at = Transform3D.IDENTITY
		k.rod("chrome", Vector3(x, Y, hz - 0.08), Vector3(x, Y + 0.15, hz - 0.08), 0.013, 12)
		k.rod("chrome", Vector3(x, Y + 0.145, hz - 0.08), Vector3(x, Y + 0.115, hz - 0.22), 0.011, 12)
		k.rod("chrome", Vector3(x, Y + 0.15, hz - 0.08), Vector3(x + 0.05, Y + 0.175, hz - 0.08), 0.006)
		k.rod("steel_dark", Vector3(x, 0.45, 0), Vector3(x, Y - 0.04, 0), 0.020)
	k.box("chrome", Vector3(-hx + 0.03, 1.05, hz - 0.018), Vector3(hx - 0.03, s.y, hz), 0.004)
	k.quad("mirror", Vector3(-hx + 0.045, 1.065, hz - 0.0185), Vector3(hx - 0.045, 1.065, hz - 0.0185), Vector3(hx - 0.045, s.y - 0.015, hz - 0.0185), Vector3(-hx + 0.045, s.y - 0.015, hz - 0.0185), Vector3(0, 0, -1))
	k.turn("white", Vector3(-hx + 0.10, Y, hz - 0.12), [[0.0, 0.0], [0.032, 0.0], [0.032, 0.11], [0.010, 0.13], [0.008, 0.16]], 14)
	k.rod("white", Vector3(-hx + 0.10, Y + 0.155, hz - 0.12), Vector3(-hx + 0.10, Y + 0.155, hz - 0.17), 0.006, 6)


static func _drinking_fountain(k: Parts, s: Vector3, _o: Dictionary) -> void:
	var hx := s.x / 2.0
	var hz := s.z / 2.0
	k.box("steel", Vector3(-hx, 0.18, -hz + 0.10), Vector3(hx, s.y - 0.10, hz), 0.012)
	k.box("steel", Vector3(-hx, s.y - 0.12, -hz), Vector3(hx, s.y - 0.02, hz), 0.022)
	k.box("steel_dark", Vector3(-hx + 0.05, s.y - 0.021, -hz + 0.05), Vector3(hx - 0.05, s.y - 0.015, hz - 0.10), 0.0)
	k.box("steel", Vector3(-hx, s.y - 0.04, hz - 0.06), Vector3(hx, s.y + 0.22, hz), 0.010)
	k.rod("chrome", Vector3(hx - 0.10, s.y - 0.02, hz - 0.12), Vector3(hx - 0.12, s.y + 0.05, hz - 0.14), 0.010)
	k.box("black", Vector3(-0.07, s.y - 0.09, -hz - 0.006), Vector3(0.07, s.y - 0.05, -hz), 0.003)
	for i in 6:
		k.box("steel_dark", Vector3(-hx + 0.05, 0.24 + i * 0.028, -hz + 0.096), Vector3(hx - 0.05, 0.25 + i * 0.028, -hz + 0.101), 0.0)


static func _notice_board(k: Parts, s: Vector3, _o: Dictionary) -> void:
	var hx := s.x / 2.0
	var hz := s.z / 2.0
	k.box("oak", Vector3(-hx, 0, -hz), Vector3(hx, s.y, hz), 0.006)
	k.box("cork", Vector3(-hx + 0.03, 0.03, -hz - 0.001), Vector3(hx - 0.03, s.y - 0.03, -hz + 0.004), 0.0)
	var x := -hx + 0.08
	var i := 0
	while x < hx - 0.26:
		for y in [s.y * 0.12, s.y * 0.54]:
			var tilt := k.rng.randf_range(-0.06, 0.06)
			k.at = Transform3D(Basis(Vector3.BACK, tilt), Vector3(x + 0.1, y + s.y * 0.17, -hz - 0.002))
			var h := s.y * k.rng.randf_range(0.13, 0.17)
			var mat: String = ["paper", "paper", "yellow", "sky", "cream"][k.rng.randi() % 5]
			k.box(mat, Vector3(-0.09, -h, -0.001), Vector3(0.09, h, 0.0), 0.0)
			for l in 5:
				k.box("grey", Vector3(-0.07, h * 0.5 - l * h * 0.27, -0.0015), Vector3(k.rng.randf_range(0.01, 0.07), h * 0.5 - l * h * 0.27 + 0.006, -0.001), 0.0)
			k.ball(["red", "blue", "green"][i % 3], Vector3(0, h - 0.015, -0.006), 0.007, 1.0, 6)
			i += 1
		x += 0.24
	k.at = Transform3D.IDENTITY


## A paper towel dispenser over a waste bin set in one steel cabinet.
static func _towel_dispenser(k: Parts, s: Vector3, _o: Dictionary) -> void:
	var hx := s.x / 2.0
	var hz := s.z / 2.0
	k.box("steel", Vector3(-hx, 0, -hz), Vector3(hx, s.y, hz), 0.008)
	k.box("steel", Vector3(-hx + 0.02, s.y * 0.58, -hz - 0.006), Vector3(hx - 0.02, s.y - 0.02, -hz), 0.003)
	k.box("black", Vector3(-hx + 0.05, s.y * 0.50, -hz - 0.001), Vector3(hx - 0.05, s.y * 0.55, -hz + 0.004), 0.0)
	k.box("paper", Vector3(-hx + 0.08, s.y * 0.44, -hz - 0.010), Vector3(hx - 0.08, s.y * 0.52, -hz - 0.006), 0.0)
	k.box("black", Vector3(-hx + 0.05, s.y * 0.28, -hz - 0.001), Vector3(hx - 0.05, s.y * 0.40, -hz + 0.004), 0.0)


## A steel dumpster with sloped plastic lids, fork pockets and wheels.
static func _dumpster(k: Parts, s: Vector3, _o: Dictionary) -> void:
	var hx := s.x / 2.0
	var hz := s.z / 2.0
	var front := s.y * 0.72
	k.box("dumpster", Vector3(-hx, 0.14, -hz + 0.05), Vector3(hx, front, hz), 0.010)
	for x in [-1.0, 1.0]:
		var n := Vector3(x, 0, 0)
		k.tri("dumpster", [Vector3(x * hx, front, -hz + 0.05), Vector3(x * hx, front, hz), Vector3(x * hx, s.y - 0.05, hz)], [n, n, n])
		k.box("dumpster", Vector3(x * hx - 0.05, front * 0.55, -hz + 0.15), Vector3(x * hx + 0.05, front * 0.55 + 0.16, hz - 0.15), 0.008)
		for z in [-1.0, 1.0]:
			k.rod("rubber", Vector3(x * (hx - 0.2) - 0.03, 0.08, z * (hz - 0.2)), Vector3(x * (hx - 0.2) + 0.03, 0.08, z * (hz - 0.2)), 0.08, 16)
	k.box("dumpster", Vector3(-hx, front, hz - 0.02), Vector3(hx, s.y - 0.05, hz), 0.0)
	for i in int(s.x / 0.5):
		var x := -hx + s.x * (i + 0.5) / int(s.x / 0.5)
		k.box("dumpster", Vector3(x - 0.04, 0.16, -hz + 0.01), Vector3(x + 0.04, front - 0.02, -hz + 0.06), 0.008)
	var tilt := atan2(s.y - 0.05 - front, s.z - 0.05)
	for i in 2:
		k.at = Transform3D(Basis(Vector3.RIGHT, -tilt), Vector3(-hx + hx * i, front + 0.01, -hz + 0.03))
		k.box("black", Vector3(0.01, 0, 0), Vector3(hx - 0.01, 0.035, (s.z - 0.03) / cos(tilt)), 0.012)
	k.at = Transform3D.IDENTITY
