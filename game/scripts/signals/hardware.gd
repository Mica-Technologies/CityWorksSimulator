class_name Hardware
extends RefCounted
## Signal poles, arms, wires and heads as meshes, sized from real parts. Built
## with a kit of surfaces like the vehicles, in the pole's own space: y up, metres.

const INCH := 0.0254
const SECTION := 13.5 * INCH
const LENS := 0.149
## The colours as light, each as bright as it can be and keep its colour once the picture is toned, which draws every one
## of them toward white and orange toward yellow. So they hold less of a second colour than a lamp is measured to have.
const RED := Color(0.92, 0.0, 0.015)
const YELLOW := Color(1.0, 0.31, 0.0)
const GREEN := Color(0.0, 0.80, 0.36)
const HAND := Color(0.95, 0.12, 0.0)
## Half as wide as the face of a pedestrian head. The lens shader has it as well.
const PED := 0.205

static var _mats := {}


## With "~" after its name it is the one for what swings in the wind: see Wind.
static func mat(key: String) -> Material:
	if _mats.has(key):
		return _mats[key]
	if key.ends_with("~"):
		_mats[key] = Wind.moving(mat(key.trim_suffix("~")))
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.roughness = 0.5
	match key:
		"galv":
			# Its spangle is in the colour as well.
			m.albedo_color = Color(0.49, 0.51, 0.52)
			m.albedo_texture = Mats.grain()
			m.metallic = 0.30
			m.metallic_specular = 0.4
			m.roughness = 0.84
			m.roughness_texture = Mats.grain()
			m.uv1_triplanar = true
			m.uv1_scale = Vector3(1.4, 1.4, 1.4)
		"alu":
			# Weathered, like most of it in a street: it takes the light of the sky and mirrors nothing.
			m.albedo_color = Color(0.60, 0.61, 0.61)
			m.metallic = 0.40
			m.roughness = 0.74
			m.roughness_texture = Mats.grain()
			m.uv1_triplanar = true
			m.uv1_scale = Vector3(1.4, 1.4, 1.4)
		"black": return _painted(key, "housing_dark", Color(0.028, 0.028, 0.029), Color(0.085, 0.085, 0.088), Color(0.15, 0.15, 0.15))
		"green": m.albedo_color = Color(0.025, 0.055, 0.04); m.roughness = 0.65; m.metallic_specular = 0.35
		"dull": return _painted(key, "housing_sheet", Color(0.022, 0.022, 0.023), Color(0.075, 0.075, 0.078), Color(0.15, 0.15, 0.15))
		"yellow": return _painted(key, "housing", Color(0.70, 0.435, 0.03), Color(0.58, 0.43, 0.17), Color(0.47, 0.45, 0.36))
		"gray": return _painted(key, "housing", Color(0.385, 0.40, 0.405), Color(0.49, 0.50, 0.495), Color(0.56, 0.55, 0.52))
		"border":
			return _shaded(key, "retro", Color8(252, 196, 8))        # the yellow of the warning signs, which are of the same sheeting
		"brushed":
			# The outside of a signal cabinet that nobody painted.
			return _shaded(key, "brushed", Color(0.57, 0.575, 0.58))
		"paint_black": m.albedo_color = Color(0.05, 0.05, 0.053); m.roughness = 0.42
		"paint_bronze": m.albedo_color = Color(0.215, 0.16, 0.115); m.roughness = 0.42
		"paint_green": m.albedo_color = Color(0.055, 0.20, 0.13); m.roughness = 0.42
		"paint_tan": m.albedo_color = Color(0.46, 0.38, 0.26); m.roughness = 0.46
		"lit_green":
			# A street-name sign with a lamp in it.
			m.albedo_color = Color(0.0, 0.22, 0.11)
			m.roughness = 0.35
			m.emission_enabled = true
			m.emission = Color(0.0, 0.30, 0.14)
			m.emission_energy_multiplier = 0.55
		"cells":
			# A solar panel: cells of dark blue under glass.
			m.albedo_color = Color(0.012, 0.018, 0.045)
			m.metallic_specular = 0.7
			m.roughness = 0.16
		"concrete": m.albedo_color = Color(0.36, 0.355, 0.34); m.roughness = 0.95
		"wood": m.albedo_color = Color(0.155, 0.115, 0.08); m.roughness = 0.95
		"cable": m.albedo_color = Color(0.018, 0.018, 0.019); m.roughness = 0.75
		"white": m.albedo_color = Color(0.80, 0.80, 0.78); m.roughness = 0.55
		"dark": m.albedo_color = Color(0.03, 0.03, 0.033); m.roughness = 0.25
		"inner": m.albedo_color = Color(0.66, 0.67, 0.67); m.metallic = 0.3; m.roughness = 0.5
		"bare": m.albedo_color = Color(0.72, 0.73, 0.73); m.metallic = 0.4; m.roughness = 0.52
		"face": m.albedo_color = Color(0.56, 0.57, 0.56); m.metallic = 0.1; m.roughness = 0.62
		"charcoal": m.albedo_color = Color(0.075, 0.077, 0.085); m.roughness = 0.55
		"blue": m.albedo_color = Color(0.02, 0.16, 0.55); m.roughness = 0.4
		"ivory": m.albedo_color = Color(0.82, 0.77, 0.62); m.roughness = 0.6
		"red": m.albedo_color = Color(0.60, 0.02, 0.02); m.roughness = 0.55
		"pcb": m.albedo_color = Color(0.02, 0.17, 0.07); m.roughness = 0.4
		"copper": m.albedo_color = Color(0.72, 0.38, 0.20); m.metallic = 0.7; m.roughness = 0.35
		"conduit": m.albedo_color = Color(0.45, 0.46, 0.47); m.roughness = 0.6
		"filter": m.albedo_color = Color(0.60, 0.60, 0.56); m.roughness = 1.0
		"clear":
			m.albedo_color = Color(0.85, 0.92, 0.95, 0.22)
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.roughness = 0.08
		"w_red": m.albedo_color = Color(0.62, 0.02, 0.02); m.roughness = 0.5
		"leaf": m.albedo_color = Color(0.075, 0.135, 0.03); m.roughness = 0.8
		"w_brown": m.albedo_color = Color(0.20, 0.10, 0.065); m.roughness = 0.35
		"pole": m.albedo_color = Color(0.52, 0.485, 0.45); m.roughness = 0.95        # gray with age, like the ones that stand
		"pole_dark": m.albedo_color = Color(0.385, 0.315, 0.27); m.roughness = 0.95
		"w_orange": m.albedo_color = Color(0.85, 0.27, 0.01); m.roughness = 0.5
		"w_green": m.albedo_color = Color(0.01, 0.32, 0.08); m.roughness = 0.5
		"w_white": m.albedo_color = Color(0.8, 0.8, 0.78); m.roughness = 0.5
		"w_black": m.albedo_color = Color(0.02, 0.02, 0.02); m.roughness = 0.5
		"w_grey": m.albedo_color = Color(0.27, 0.28, 0.29); m.roughness = 0.65
		"bark":
			var b := ShaderMaterial.new()
			b.shader = load("res://shaders/bark.gdshader")
			b.set_shader_parameter("painted", false)
			b.set_shader_parameter("color", Color(0.40, 0.35, 0.30))
			b.set_shader_parameter("grain", Vector3(1.0, -0.2, -0.1))
			_mats[key] = b
			return b
		"globe":
			var lit: ShaderMaterial = Mats.of("lamp").duplicate()
			lit.set_shader_parameter("by_place", true)
			_mats[key] = lit
			return lit
		"far_top": m.vertex_color_use_as_albedo = true; m.vertex_color_is_srgb = true; m.roughness = 0.9
		"far_leg": m.albedo_color = Color(0.055, 0.065, 0.10); m.roughness = 0.9
		"far_skin": m.albedo_color = Color(0.42, 0.27, 0.19); m.roughness = 0.8
		"ember":
			m.albedo_color = Color(0.9, 0.25, 0.02)
			m.emission_enabled = true
			m.emission = Color(1.0, 0.30, 0.03)
			m.emission_energy_multiplier = 4.0
		"bike_white", "bike_red":
			m.albedo_color = Color(1, 1, 1) if key == "bike_white" else Color(0.8, 0.02, 0.02)
			m.emission_enabled = true
			m.emission = Color(1.0, 0.97, 0.9) if key == "bike_white" else Color(1.0, 0.03, 0.02)
			m.emission_energy_multiplier = 6.0
	_mats[key] = m
	return m


static func _shaded(key: String, shader: String, color: Color) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/%s.gdshader" % shader)
	m.set_shader_parameter("color", color)
	_mats[key] = m
	return m


## Paint that ages, and what it is like when it is chalky, and what is under it.
static func _painted(key: String, shader: String, color: Color, chalk: Color, primer: Color) -> ShaderMaterial:
	var m := _shaded(key, shader, color)
	m.set_meta("rough", {"housing": 0.68, "housing_dark": 0.60, "housing_sheet": 1.0}[shader])     # for StockKit, which has one shader for all
	m.set_shader_parameter("chalk", chalk)
	m.set_shader_parameter("primer", primer)
	return m


## What draws the lenses of a signal: one for each signal, which is told what is lit.
static func lenses_of(hung := false) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/lens%s.gdshader" % ("_hung" if hung else ""))
	m.set_shader_parameter("symbols", load(WalkSymbols.PICTURE))
	return m


static func commit(kit: Dictionary) -> ArrayMesh:
	return mesh_of(surfaces(kit))


## Small parts are drawn under their material's key with a "+", and what stands for them from farther off with a "-".
## Both go into the surface of that material, so they cost no draw of their own, and the renderer picks by the size on the
## screen: from farther than they can be told apart, `FINE` metres off a true outline.
const FINE := 0.02


## What a kit holds, as [key, arrays, the simpler version for the renderer, how many triangles that has].
static func surfaces(kit: Dictionary) -> Array:
	var out := []
	var done := {}
	for k: String in kit:
		var key := k.trim_suffix("+").trim_suffix("-")
		if done.has(key):
			continue
		done[key] = true
		var all := []
		var near := PackedInt32Array()
		var far := PackedInt32Array()
		for tail: String in ["", "+", "-"]:
			if not kit.has(key + tail):
				continue
			var st: SurfaceTool = kit[key + tail]
			st.generate_normals()
			var a := Vehicles.arrays(st)
			var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
			if all.is_empty():
				all = a
			else:
				var by: int = all[Mesh.ARRAY_VERTEX].size()
				for i in idx.size():
					idx[i] += by
				for i in a.size():
					if i != Mesh.ARRAY_INDEX and all[i] != null:
						all[i].append_array(a[i])
			if tail != "-":
				near.append_array(idx)
			if tail != "+":
				far.append_array(idx)
		if not kit.has(key + "+") and not kit.has(key + "-"):
			out.append([key, all, {}, 0])
			continue
		if far.is_empty():
			far = PackedInt32Array([0, 0, 0])
		all[Mesh.ARRAY_INDEX] = near
		out.append([key, all, {FINE: far}, far.size() / 3])
	return out


## Several of these lists as one, so that things that were drawn apart still cost one draw for each material.
static func joined(lists: Array) -> Array:
	var by := {}
	for list: Array in lists:
		for q: Array in list:
			if not by.has(q[0]):
				by[q[0]] = [q[0], q[1].duplicate(), {} if q[2].is_empty() else {FINE: q[2][FINE]}, q[3]]
				continue
			var to: Array = by[q[0]]
			var from: int = to[1][Mesh.ARRAY_VERTEX].size()
			var near: PackedInt32Array = to[1][Mesh.ARRAY_INDEX]
			if not to[2].is_empty() or not q[2].is_empty():
				# One of them may have no simpler version. It is then drawn as it is from afar too.
				var far: PackedInt32Array = near.duplicate() if to[2].is_empty() else to[2][FINE]
				far.append_array(moved(q[1][Mesh.ARRAY_INDEX] if q[2].is_empty() else q[2][FINE], from))
				to[2] = {FINE: far}
				to[3] = far.size() / 3
			near.append_array(moved(q[1][Mesh.ARRAY_INDEX], from))
			for i in Mesh.ARRAY_MAX:
				if i != Mesh.ARRAY_INDEX and to[1][i] != null:
					to[1][i].append_array(q[1][i])
			to[1][Mesh.ARRAY_INDEX] = near
	return by.values()


static func moved(idx: PackedInt32Array, by: int) -> PackedInt32Array:
	var out := idx.duplicate()
	for i in out.size():
		out[i] += by
	return out


static func mesh_of(from: Array) -> ArrayMesh:
	var m := ArrayMesh.new()
	var lods := []
	for q: Array in from:
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, q[1], [], q[2], Wind.FORMAT if q[1][Mesh.ARRAY_CUSTOM1] != null else 0)
		m.surface_set_material(m.get_surface_count() - 1, mat(q[0]))
		lods.append([] if q[2].is_empty() else [[FINE, q[3]]])
	# For the count of what is drawn: see shots.gd.
	if lods.any(func(l: Array) -> bool: return not l.is_empty()):
		m.set_meta("lods", lods)
	return m


# ---------------------------------------------------------------- shapes

## While a kit has this, what is drawn into it has aged paint: [how old, how much has come off], as paint_wear.gdshaderinc
## has it. Whoever sets it takes it out again.
const COAT := "coat"


## A quad of Vehicles, with its paint as old as the kit says. `most`: how much of the wear there is it gets.
static func _quad(kit: Dictionary, key: String, a: Vector3, b: Vector3, c: Vector3, d: Vector3, smooth := -1, most := 0.6) -> void:
	if not kit.has(COAT) or key.begins_with("galv"):
		Vehicles.quad(kit, key, a, b, c, d, smooth)
		return
	var w: float = kit[COAT][1] * most
	# `_skin` wants them the other way round, and its first edge at the foot.
	var v := [d, c, b, a]
	if absf(d.y - c.y) > absf(c.y - b.y):
		v = [c, b, a, d]
	if v[0].y + v[1].y > v[2].y + v[3].y:
		v = [v[2], v[3], v[0], v[1]]
	_skin(kit, key, v, [w, w, w, w], smooth)

## A round tube through points with a radius at each, capped. One that bends from level to upright takes the direction
## square to its bend, or it would be twisted there.
static func tube(kit: Dictionary, key: String, pts: Array, rs: Array, sides := 14, square := Vector3.ZERO) -> void:
	var rings: Array = []
	for i in pts.size():
		var d: Vector3 = ((pts[mini(i + 1, pts.size() - 1)] as Vector3) - (pts[maxi(i - 1, 0)] as Vector3)).normalized()
		var side := d.cross(Vector3.UP)
		if square != Vector3.ZERO:
			side = square
		elif side.length() < 0.05:
			side = Vector3.RIGHT
		side = side.normalized()
		var up := side.cross(d).normalized()
		var ring: Array[Vector3] = []
		for k in sides:
			var a := TAU * k / sides
			ring.append((pts[i] as Vector3) + (side * cos(a) + up * sin(a)) * float(rs[i]))
		rings.append(ring)
	for i in rings.size() - 1:
		for k in sides:
			var n := (k + 1) % sides
			_quad(kit, key, rings[i][k], rings[i][n], rings[i + 1][n], rings[i + 1][k], 1)
	for e: Array in [[0, false], [rings.size() - 1, true]]:
		var st := Vehicles._st(kit, key)
		for k in sides:
			var a: Vector3 = rings[e[0]][k]
			var b: Vector3 = rings[e[0]][(k + 1) % sides]
			for v: Vector3 in ([pts[e[0]], a, b] if e[1] else [pts[e[0]], b, a]):
				st.set_smooth_group(-1)
				st.set_color(Color(1, 1, 1, 1.0 - kit[COAT][0]) if kit.has(COAT) and not key.begins_with("galv") else Color.WHITE)
				st.add_vertex(v)


## A box in a frame: centre, half size.
static func box(kit: Dictionary, key: String, at: Transform3D, half: Vector3) -> void:
	var c: Array[Vector3] = []
	for i in 8:
		c.append(at * Vector3(half.x * (1 if i & 1 else -1), half.y * (1 if i & 2 else -1), half.z * (1 if i & 4 else -1)))
	for f: Array in [[0, 1, 3, 2], [5, 4, 6, 7], [4, 0, 2, 6], [1, 5, 7, 3], [2, 3, 7, 6], [4, 5, 1, 0]]:
		_quad(kit, key, c[f[0]], c[f[1]], c[f[2]], c[f[3]])


# ---------------------------------------------------------------- heads

## The offset of each section's middle from the middle of the face.
static func layout(type: String) -> Array[Vector2]:
	var s := SECTION
	match type:
		"beacon": return [Vector2.ZERO]
		"bike20", "bike10":
			s = 0.262 if type == "bike20" else 0.142
		"oneR", "oneY": return [Vector2.ZERO]
		"fya4": return [Vector2(0, 1.5 * s), Vector2(0, 0.5 * s), Vector2(0, -0.5 * s), Vector2(0, -1.5 * s)]
		"hybrid": return [Vector2(-0.5 * s, 0.5 * s), Vector2(0.5 * s, 0.5 * s), Vector2(0, -0.5 * s)]
		"doghouse": return [Vector2(0, s), Vector2(0.5 * s, 0), Vector2(0.5 * s, -s), Vector2(-0.5 * s, 0), Vector2(-0.5 * s, -s)]
	return [Vector2(0, s), Vector2(0, 0), Vector2(0, -s)]


## One signal face in the frame `at`: -Z toward the driver, X to the driver's left.
## `look`: {body: "black"|"yellow"|"gray", plate: "border"|"plain"|"none", visor: "tunnel"|"cut"}, and if they are not the
## usual, `case`: how its back is cast (see `_case`), `door` and `shade`: the paint of its doors and of its visors outside,
## `age` and `wear`, from 0 to 1: how dull its paint is and how much of it has come off, `steel`: what its bolts are made of,
## and `empty` for one that is drawn without its lenses. `Housings.look` says all of this for any head of the maps.
## `damage`: "visor" (bent and torn), "door" (hangs open on its hinges), "crack" (a cracked lens) or "tilt" (the whole head
## has slipped), the first three on the section `part`, counted from the top.
static func head(kit: Dictionary, lenses: SurfaceTool, at: Transform3D, type: String, look: Dictionary, first: int, dots: float) -> void:
	var spots := layout(type)
	var body: String = look.body
	var door: String = look.get("door", body)
	var shade: String = look.get("shade", body)
	var steel: String = look.get("steel", door)
	var age: float = look.get("age", 0.0)
	var worn: float = look.get("wear", 0.0)
	var broken: String = look.get("damage", "")
	var shapes := SignalSite.sections(type)
	var arrow := 2.0 if type == "fyaR" else 1.0
	var h := SECTION / 2.0 - 0.002
	if broken == "tilt":
		at = slipped(at, look.get("held", Vector3.ZERO))
	for i in spots.size():
		# Drivers see the frame's X reversed.
		var c := at * Transform3D(Basis.IDENTITY, Vector3(-spots[i].x, spots[i].y, 0))
		# Some sections have lost more than others, and the top one, in the sun and the rain, the most.
		var lost := minf(worn * (0.60 + 0.45 * (hash("%d %d %s" % [first, i, type]) % 100) / 100.0 + (0.15 if i == 0 else 0.0)), 1.0)
		if age > 0.0:
			kit[COAT] = [age, lost]
		_case(kit, body, c, look.get("case", "faceted"), lost, steel)
		var hit: bool = i == int(look.get("part", 0))
		if hit and broken == "door":
			# Its hinges are on the side away from the wing nuts.
			_skin(kit, "dull", [c * Vector3(h, -h, -0.001), c * Vector3(-h, -h, -0.001), c * Vector3(-h, h, -0.001), c * Vector3(h, h, -0.001)], [0.0, 0.0, 0.0, 0.0])
			c = c * Transform3D(Basis.IDENTITY, Vector3(-h, 0, -0.004)) * Transform3D(Basis(Vector3.UP, 0.95) * Basis(Vector3.BACK, -0.06), Vector3.ZERO) * Transform3D(Basis.IDENTITY, Vector3(h, 0, 0))
			box(kit, "dull", c * Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.004)), Vector3(h - 0.006, h - 0.006, 0.003))
		_door(kit, door, c, h - 0.003, lost)
		_ring(kit, c, body)
		var col: Color = {"R": RED, "Y": YELLOW, "G": GREEN}[shapes[i][0]]
		_visor(kit, c, look.visor, shade, LENS, null if look.get("empty", false) else lenses, col, first + i, hit and broken == "visor")
		if hit and broken == "crack":
			crack(kit, c)
		for x: float in [-1.0, 1.0]:
			for y: float in [-0.10, 0.10]:
				# The lugs of the hinges and latches, a wing nut on each latch, and the tabs that hold the visor.
				box(kit, door + "+", c * Transform3D(Basis.IDENTITY, Vector3(x * (h + 0.007), y, 0.0)), Vector3(0.008, 0.014, 0.012))
				if x > 0.0:
					box(kit, steel + "+", c * Transform3D(Basis.IDENTITY, Vector3(h + 0.012, y, -0.017)), Vector3(0.003, 0.013, 0.005))
				box(kit, shade + "+", c * Transform3D(Basis(Vector3.BACK, PI / 4.0), Vector3(x * 0.117, y * 1.17, -0.021)), Vector3(0.010, 0.010, 0.004))
		_lens(lenses, c, LENS, col, arrow if shapes[i][1] else 0.0, first + i, dots)
	var plate: String = look.plate
	if age > 0.0:
		# Sheet keeps its paint, which only turns dull.
		kit[COAT] = [age, 0.0]
	if plate != "none":
		_plate(kit, at, type, body, plate)
	# Plugs top and bottom where the mounting goes.
	for y: float in [1.0, -1.0]:
		tube(kit, body + "+", [at * Vector3(0, y * (spots[0].y + SECTION * 0.5 - 0.004), 0.075), at * Vector3(0, y * (spots[0].y + SECTION * 0.5 + 0.020), 0.075)], [0.042, 0.037], 10)
	kit.erase(COAT)


## Where a head is that hangs crooked: `by` is where in its frame it is still held.
static func slipped(at: Transform3D, by: Vector3) -> Transform3D:
	var how := Basis(Vector3.BACK, 0.13) * Basis(Vector3.RIGHT, 0.10)
	return at * Transform3D(how, by - how * by)


## From the middle of a head down to its foot, m.
static func low(type: String) -> float:
	return SECTION / 2.0 - layout(type)[-1].y


## A flat strap with a row of holes, its broad side toward `face`.
static func strap(kit: Dictionary, key: String, from: Vector3, to: Vector3, face: Vector3) -> void:
	var up := (from - to).normalized()
	var side := up.cross(face).normalized()
	var at := Transform3D(Basis(side, up, side.cross(up)), (from + to) / 2.0)
	var long := from.distance_to(to)
	box(kit, key, at, Vector3(0.019, long / 2.0, 0.003))
	var n := clampi(int(long / 0.055), 1, 26)
	for i in n:
		var y := ((i + 0.5) / n - 0.5) * long
		for s: float in [1.0, -1.0]:
			var x := 0.0055 * s
			_quad(kit, "cable+" if key != "black" else "galv+", at * Vector3(-x, y + 0.0055, 0.0034 * s), at * Vector3(x, y + 0.0055, 0.0034 * s), at * Vector3(x, y - 0.0055, 0.0034 * s), at * Vector3(-x, y - 0.0055, 0.0034 * s))


## What holds a strap to the tether, `on` it: two plates with a bolt through them. `side`: from the tether to the strap.
static func tether_clamp(kit: Dictionary, on: Vector3, level: Basis, side: Vector3) -> void:
	box(kit, "galv", Transform3D(level, on + side * 0.5), Vector3(0.022, 0.013, side.length() / 2.0 + 0.010))
	for x: float in [-0.012, 0.012]:
		box(kit, "galv+", Transform3D(level, on + side * 0.5 + level * Vector3(x, 0, 0)), Vector3(0.005, 0.022, 0.005))


## A cracked lens: thin lines from where something hit it, dark on a light one and bright on a dark one.
static func crack(kit: Dictionary, c: Transform3D, key := "dull") -> void:
	var from := Vector2(0.03, 0.02)
	for k in 6:
		var a := TAU * k / 6.0 + 0.3 * sin(k * 2.7)
		var p := from
		for q in 3:
			var to := from + Vector2.from_angle(a + 0.22 * sin(k * 3.1 + q * 2.3)) * (q + 1) * 0.046
			if to.length() > LENS - 0.004:
				break
			var side := (to - p).normalized().orthogonal() * 0.0016
			Vehicles.quad(kit, key, c * Vector3(p.x - side.x, p.y - side.y, -0.024), c * Vector3(p.x + side.x, p.y + side.y, -0.024), c * Vector3(to.x + side.x, to.y + side.y, -0.024), c * Vector3(to.x - side.x, to.y - side.y, -0.024))
			p = to


## The back of one section. "round": it bulges like a ball and draws in to a short neck above and below, as old castings
## do. "faceted": a flat middle between two broad slanted sides, as nearly all are made now. "grooved": an older one of that
## shape with upright grooves in the middle. None is deeper than 155 mm, so that the pipe behind it stays clear.
static func _case(kit: Dictionary, key: String, at: Transform3D, kind: String, worn: float, steel: String) -> void:
	var h := SECTION / 2.0 - 0.002
	if kind == "round":
		box(kit, key, at * Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.014)), Vector3(h, h, 0.014))
		# How high, how far out, and how much of the paint is gone.
		_bulge(kit, key + "+", at, [[-h, 0.112, 0.80], [-0.144, 0.112, 0.66], [-0.120, 0.139, 0.42], [-0.064, 0.160, 0.28], [0.0, 0.166, 0.30], [0.064, 0.160, 0.40], [0.120, 0.139, 0.62], [0.144, 0.112, 0.86], [h, 0.112, 0.95]], 9, worn)
		_bulge(kit, key + "-", at, [[-h, 0.112, 0.80], [-0.115, 0.142, 0.42], [0.0, 0.166, 0.30], [0.115, 0.142, 0.60], [h, 0.112, 0.95]], 5, worn)
		for x: float in [-0.022, 0.022]:
			# What runs in runs out here.
			box(kit, "dull+", at * Transform3D(Basis.IDENTITY, Vector3(x, -h + 0.010, 0.028 + 0.0835)), Vector3(0.010, 0.004, 0.003))
		return
	var mid := 0.100
	var deep := 0.145
	var out := [Vector2(-h, 0), Vector2(-h, 0.055), Vector2(-mid, deep), Vector2(mid, deep), Vector2(h, 0.055), Vector2(h, 0)]
	var p := func(q: Vector2, y: float) -> Vector3: return at * Vector3(q.x, y, q.y)
	for i in 5:
		if i == 2 and kind == "grooved":
			continue
		var w := [0.62 * worn, 0.62 * worn, 0.80 * worn, 0.80 * worn]
		_skin(kit, key, [p.call(out[i], -h), p.call(out[i + 1], -h), p.call(out[i + 1], h), p.call(out[i], h)], w)
	for y: float in [-h, h]:
		for q: Array in [[0, 1, 4, 5], [1, 2, 3, 4]]:
			var v := q.map(func(k: int) -> Vector3: return p.call(out[k], y))
			if y < 0.0:
				v.reverse()
			_skin(kit, key, v, [0.0, 0.0, 0.0, 0.0])
	for x: float in [-1.0, 1.0]:
		var slant := at * Transform3D(Basis(Vector3.UP, x * atan2(deep - 0.055, h - mid)), Vector3(x * (h - 0.012), 0, 0.055 + 0.0155))
		for y: float in [-0.13, 0.13]:
			box(kit, steel + "+", slant * Transform3D(Basis.IDENTITY, Vector3(0, y, 0)), Vector3(0.004, 0.004, 0.003))
	if kind != "grooved":
		return
	_grooves(kit, key + "+", at, mid, deep, h, worn)
	_skin(kit, key + "-", [p.call(out[2], -h), p.call(out[3], -h), p.call(out[3], h), p.call(out[2], h)], [0.52 * worn, 0.52 * worn, 0.60 * worn, 0.60 * worn])


## The middle of a grooved back: four grooves that end short of the seams.
static func _grooves(kit: Dictionary, key: String, at: Transform3D, mid: float, deep: float, h: float, worn: float) -> void:
	var y := 0.128
	var w := [0.52 * worn, 0.52 * worn, 0.60 * worn, 0.60 * worn]
	var face := func(x0: float, z0: float, x1: float, z1: float, a: float, b: float) -> void:
		_skin(kit, key, [at * Vector3(x0, a, z0), at * Vector3(x1, a, z1), at * Vector3(x1, b, z1), at * Vector3(x0, b, z0)], w)
	face.call(-mid, deep, mid, deep, -h, -y)
	face.call(-mid, deep, mid, deep, y, h)
	var x := -mid
	for i in 4:
		var l := -0.066 + i * 0.044 - 0.011
		var r := l + 0.022
		var low := deep - 0.008
		face.call(x, deep, l, deep, -y, y)
		face.call(l, deep, l + 0.004, low, -y, y)
		face.call(l + 0.004, low, r - 0.004, low, -y, y)
		face.call(r - 0.004, low, r, deep, -y, y)
		for s: float in [-1.0, 1.0]:
			var v := [at * Vector3(l, s * y, deep), at * Vector3(l + 0.004, s * y, low), at * Vector3(r - 0.004, s * y, low), at * Vector3(r, s * y, deep)]
			if s < 0.0:
				v.reverse()
			_skin(kit, key, v, w)
		x = r
	face.call(x, deep, mid, deep, -y, y)


## Half a turned shape behind a section, through `rows` of [how high, how far out, how worn], `n` faces round.
static func _bulge(kit: Dictionary, key: String, at: Transform3D, rows: Array, n: int, worn: float) -> void:
	var p := func(row: Array, k: int) -> Vector3:
		var a := PI * k / n
		return at * Vector3(-cos(a) * row[1], row[0], 0.028 + sin(a) * row[1] * 0.765)
	for j in rows.size() - 1:
		var a: Array = rows[j]
		var b: Array = rows[j + 1]
		# The neck is cast straight, with an edge where the ball begins.
		var group := 2 if a[1] == b[1] else 1
		for k in n:
			_skin(kit, key, [p.call(a, k), p.call(a, k + 1), p.call(b, k + 1), p.call(b, k)], [a[2] * worn, a[2] * worn, b[2] * worn, b[2] * worn], group)
	for e: Array in [rows[0], rows[-1]]:
		for k in range(1, n):
			var v := [p.call(e, 0), p.call(e, k), p.call(e, k + 1), p.call(e, 0)]
			if e[0] < 0.0:
				v.reverse()
			_skin(kit, key, v, [0.7 * worn, 0.7 * worn, 0.7 * worn, 0.7 * worn])


## The door of a section: a flat frame before it. Its paint goes along the edges first.
static func _door(kit: Dictionary, key: String, at: Transform3D, h: float, worn: float) -> void:
	var v := [Vector2(-h, -h), Vector2(h, -h), Vector2(h, h), Vector2(-h, h)]
	var p := func(k: int, z: float) -> Vector3: return at * Vector3(v[k % 4].x, v[k % 4].y, z)
	_skin(kit, key, [p.call(3, -0.018), p.call(2, -0.018), p.call(1, -0.018), p.call(0, -0.018)], [0.0, 0.0, 0.0, 0.0])
	for k in 4:
		_skin(kit, key, [p.call(k, -0.018), p.call(k + 1, -0.018), p.call(k + 1, 0.001), p.call(k, 0.001)], [0.75 * worn, 0.75 * worn, 0.85 * worn, 0.85 * worn])


## Four corners, counter-clockwise from outside, and how far the paint is worn at each, for paint_wear.gdshaderinc. A face that is
## flat gets where on it a point is as well: paint goes along the edges first.
static func _skin(kit: Dictionary, key: String, v: Array, worn: Array, smooth := -1) -> void:
	var st := Vehicles._st(kit, key)
	var fresh: float = 1.0 - kit[COAT][0] if kit.has(COAT) else 1.0
	for t: Array in [[0, 2, 1], [0, 3, 2]]:
		if ((v[t[1]] - v[t[0]]) as Vector3).cross(v[t[2]] - v[t[0]]).length_squared() < 1.0e-17:
			continue
		for k: int in t:
			st.set_smooth_group(smooth)
			var flat: bool = smooth < 0 and worn[k] > 0.0
			st.set_color(Color(0.0 if flat and k in [0, 3] else 1.0, 1.0 - worn[k], 0.0 if flat and k < 2 else 1.0, fresh))
			st.add_vertex(v[k])


static func _lens(st: SurfaceTool, at: Transform3D, r: float, col: Color, shape: float, n: int, dots: float) -> void:
	var c := Color(shape, n, dots, 0.0)
	for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		st.set_color(col)
		st.set_custom(0, c)
		st.set_uv(Vector2(-q.x, q.y))
		st.set_normal((at.basis * Vector3(0, 0, -1)).normalized())
		st.add_vertex(at * Vector3(q.x * r, q.y * r, -0.0215))


## A bicycle face: 8 inch sections, or the small one on the near side for whoever waits at the line.
static func bike_head(kit: Dictionary, lenses: SurfaceTool, at: Transform3D, type: String, body: String, first: int) -> void:
	var spots := layout(type)
	var big := type == "bike20"
	var s := spots[0].y
	var r := 0.101 if big else 0.050
	var h := s / 2.0 - 0.002
	var deep := 0.062 if big else 0.045
	for i in spots.size():
		var c := at * Transform3D(Basis.IDENTITY, Vector3(0, spots[i].y, 0))
		box(kit, body, c * Transform3D(Basis.IDENTITY, Vector3(0, 0, deep)), Vector3(h, h, deep))
		box(kit, body, c * Transform3D(Basis.IDENTITY, Vector3(0, 0, -0.008)), Vector3(h - 0.006, h - 0.006, 0.010))
		_ring(kit, c, body, r)
		if big:
			_visor(kit, c, "tunnel", body, r, lenses, [RED, YELLOW, GREEN][i], first + i)
		_lens(lenses, c, r, [RED, YELLOW, GREEN][i], 4.0, first + i, 1.0)


static func _ring(kit: Dictionary, at: Transform3D, _body: String, lens := LENS) -> void:
	var n := 24
	for i in n:
		var a := TAU * i / n
		var b := TAU * (i + 1) / n
		var p := func(t: float, r: float, z: float) -> Vector3: return at * Vector3(cos(t) * r, sin(t) * r, z)
		_quad(kit, "dull", p.call(a, lens, -0.021), p.call(b, lens, -0.021), p.call(b, lens + 0.012, -0.028), p.call(a, lens + 0.012, -0.028), 1)


## A visor of thin sheet: a tunnel open at the bottom, or cut back in a curve. Its inside is drawn with the lenses, where
## there are any, so that the lamp can colour it.
static func _visor(kit: Dictionary, at: Transform3D, kind: String, body: String, lens := LENS, lenses: SurfaceTool = null, col := Color.BLACK, lamp := 0, torn := false) -> void:
	var n := 22
	var span := deg_to_rad(326.0 if kind == "tunnel" else 250.0)
	var tilt := tan(deg_to_rad(7.0))
	for i in n:
		var ps: Array[Vector3] = []
		var qs: Array[Vector3] = []
		for k: int in [i, i + 1]:
			var f := float(k) / n
			var a := PI / 2.0 + span * (f - 0.5)
			var high := clampf(sin(a) * 0.5 + 0.5, 0.0, 1.0)
			# A tunnel is cut away along its foot, in a curve that runs back to the door.
			var l := (lerpf(0.03, 0.25, smoothstep(0.0, 0.11, minf(f, 1.0 - f))) if kind == "tunnel" else 0.07 + 0.17 * smoothstep(0.15, 0.85, high)) * lens / LENS
			var r := lens + 0.011
			var sag := 0.0
			if torn:
				# A piece is gone on one side, and what is left there hangs down and in.
				var out := smoothstep(0.35, 0.62, f)
				l *= lerpf(1.0, 0.42 + 0.20 * sin(f * 47.0), out)
				sag = 0.075 * out + 0.02
			ps.append(at * Vector3(cos(a) * r, sin(a) * r, -0.022))
			ps.append(at * Vector3(cos(a) * r, sin(a) * r - l * tilt - sag, -0.022 - l))
			qs.append(at * Vector3(cos(a) * (r + 0.003), sin(a) * (r + 0.003), -0.022))
			qs.append(at * Vector3(cos(a) * (r + 0.003), sin(a) * (r + 0.003) - l * tilt - sag, -0.022 - l))
		if lenses == null:
			_quad(kit, "dull", ps[0], ps[1], ps[3], ps[2], 1)
		else:
			for k: int in [0, 1, 3, 0, 3, 2]:
				var a := PI / 2.0 + span * (float(i + k / 2) / n - 0.5)
				lenses.set_color(col)
				lenses.set_custom(0, Color(6.0, lamp, 0.0, 0.0))
				lenses.set_uv(Vector2(0.0, k % 2))
				lenses.set_normal((at.basis * Vector3(-cos(a), -sin(a), 0)).normalized())
				lenses.add_vertex(ps[k])
		_quad(kit, body, qs[2], qs[3], qs[1], qs[0], 1, 0.45)
		_quad(kit, body + "+", ps[1], qs[1], qs[3], ps[3])


## The Manual lets the strip along the edge of a backplate be one to three inches wide, and only yellow.
const STRIP := 2.0
## The backplate: a thin dull sheet with round corners, a rectangle or the stepped outline of a doghouse, with pairs of
## louvres round the head and, on newer ones, a band of yellow sheeting along its edge.
static func _plate(kit: Dictionary, at: Transform3D, type: String, body: String, plate: String) -> void:
	var s := SECTION
	var b := 5.0 * INCH
	var x := s * 0.5 + b
	var y := (2.0 if type == "fya4" else 1.5) * s + b
	if type == Hybrid.TYPE:
		# Two over one: a plain rectangle round all three where there is a border, and else a sheet that follows their outline.
		y = s + b
		if plate != "plain":
			x = y
	var corners := PackedVector2Array([Vector2(x, -y), Vector2(x, y), Vector2(-x, y), Vector2(-x, -y)])
	if type == Hybrid.TYPE and plate == "plain":
		corners = PackedVector2Array([Vector2(x, -y), Vector2(x, -b), Vector2(y, -b), Vector2(y, y), Vector2(-y, y), Vector2(-y, -b), Vector2(-x, -b), Vector2(-x, -y)])
	if type == "doghouse":
		var wide := s + b
		var step := 0.5 * s + b
		corners = PackedVector2Array([Vector2(wide, -y), Vector2(wide, step), Vector2(x, step), Vector2(x, y), Vector2(-x, y), Vector2(-x, step), Vector2(-wide, step), Vector2(-wide, -y)])
	var edge := _rounded(corners, 0.0, 0.045)
	var ix := Geometry2D.triangulate_polygon(edge)
	for i in range(0, ix.size(), 3):
		var p := at * Vector3(edge[ix[i]].x, edge[ix[i]].y, 0.022)
		_quad(kit, "dull", p, at * Vector3(edge[ix[i + 1]].x, edge[ix[i + 1]].y, 0.022), at * Vector3(edge[ix[i + 2]].x, edge[ix[i + 2]].y, 0.022), p)
	if plate != "plain":
		var inner := _rounded(corners, STRIP * INCH, 0.045)
		var side_ := 0
		for i in edge.size():
			var n := (i + 1) % edge.size()
			if plate != "border":
				# Still being put on: the corners aren't closed, and on a dirty plate the first strip comes off again.
				if edge[i].distance_to(edge[n]) < 0.1:
					continue
				side_ += 1
				if plate == "loose" and side_ == 1:
					var a := edge[i] if edge[i].y > edge[n].y else edge[n]
					var way := Vector2(0.35, -1.0).normalized() * edge[i].distance_to(edge[n]) * 0.8
					var wide := Vector2(STRIP * INCH, 0.0)
					var w := PackedVector3Array()
					for q: Vector2 in [a, a + way, a + way - wide, a - wide]:
						w.append(at * Vector3(q.x, q.y, 0.012))
					_quad(kit, "border", w[0], w[1], w[2], w[3])
					_quad(kit, "border", w[3], w[2], w[1], w[0])
					continue
			var v := PackedVector3Array()
			for q: Vector2 in [edge[i], edge[n], inner[n], inner[i]]:
				v.append(at * Vector3(q.x, q.y, 0.0195))
			_quad(kit, "border", v[0], v[1], v[2], v[3])
	# Louvres, two by two: lips that stand out of the sheet on both of its sides.
	var lip := body if body == "black" else "dull"
	var half := x if type not in ["doghouse", Hybrid.TYPE] else s + b
	var rows := roundi((y - b) * 2.0 / s) * 2
	var low := -(y - b)
	for i in rows:
		var v := low + (i + 0.5) * s * 0.5
		var out := half if type not in ["doghouse", Hybrid.TYPE] or (v < 0.5 * s if type == "doghouse" else v > -b) else x
		for side: float in [-1.0, 1.0]:
			for k in 2:
				_lip(kit, lip, at, Vector2(side * (out - b + 0.022 + k * 0.022), v), Vector2(0.0, 0.052), side)
	for side: float in [-1.0, 1.0]:
		for u: float in [-0.085, 0.085]:
			for k in 2:
				_lip(kit, lip, at, Vector2(u, side * (y - b + 0.022 + k * 0.022)), Vector2(0.052, 0.0), side)


## One louvre: a strip along `half` that leans out of the plate in front and behind.
static func _lip(kit: Dictionary, key: String, at: Transform3D, c: Vector2, half: Vector2, side: float) -> void:
	var over := (Vector2(1, 0) if half.x == 0.0 else Vector2(0, 1)) * side * 0.009
	var a := c - half
	var b := c + half
	for z: float in [-0.007, 0.007]:
		var v := [at * Vector3(a.x, a.y, 0.022), at * Vector3(b.x, b.y, 0.022), at * Vector3(b.x + over.x, b.y + over.y, 0.022 + z), at * Vector3(a.x + over.x, a.y + over.y, 0.022 + z)]
		# Its face is to the outside, whichever way round it was drawn.
		if (z < 0.0) == (((half.x + half.y) * side > 0.0) == (half.x == 0.0)):
			v.reverse()
		_quad(kit, key, v[0], v[1], v[2], v[3])


## An outline of upright and level edges, round to the left, drawn in by `by`, with its outward corners rounded.
static func _rounded(corners: PackedVector2Array, by: float, r: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in corners.size():
		var a := (corners[i] - corners[i - 1]).normalized()
		var b := (corners[(i + 1) % corners.size()] - corners[i]).normalized()
		var c := corners[i] + (a.orthogonal() + b.orthogonal()) * -by
		if a.cross(b) < 0.0:
			out.append(c)
			continue
		var k := maxf(r - by, 0.004)
		for q in 3:
			var turn := (1.0 - sin(q * PI / 4.0)) * k
			var on := (1.0 - cos(q * PI / 4.0)) * k
			out.append(c - a * turn + b * on)
	return out


## The outline of an upright plate with round corners, from the lower right round over the top to the lower left.
## `n` points to a corner.
static func _plate_ring(at: Transform3D, h: Vector2, r: float, z: float, n := 3) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for k in 4:
		var c: Vector2 = [Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1)][k]
		for i in n:
			var a := (k - 1 + i / (n - 1.0)) * PI / 2.0
			out.append(at * Vector3(c.x * (h.x - r) + cos(a) * r, c.y * (h.y - r) + sin(a) * r, z))
	return out


## The skin from one outline to the next, seen from outside while they come toward the front or draw in.
static func _band(kit: Dictionary, key: String, a: Array[Vector3], b: Array[Vector3], smooth := -1, from := 0, to := -1, most := 0.40) -> void:
	for i in range(from, a.size() if to < 0 else to):
		var j := (i + 1) % a.size()
		_quad(kit, key, a[i], a[j], b[j], b[i], smooth, most)


## A pedestrian head: the hand and the walking person on one face, with the countdown beside. A deep box of one piece in
## `body`, drawn in a little to its flat back, and before it a black door, wider all round, with a rounded rim. `style`:
## "bare", "hood" for a short sheet over the top and down the sides, or "crate" for a lattice of slats, which the lens
## draws, in a rim. With `points` one sees each lamp of its symbols from near by. `steel`: what its screws are made of.
## `coat`: {age, wear} as for a signal head.
static func ped_head(kit: Dictionary, lenses: SurfaceTool, at: Transform3D, body: String, first: int, style := "bare", points := false, steel := "", coat := {}) -> void:
	var door := body if body == "black" else "dull"
	if coat.get("age", 0.0) > 0.0:
		kit[COAT] = [coat.age, coat.wear]
	if steel == "":
		steel = door
	# From the back to the front: how wide, how tall, the corners, and how far back.
	_shell(kit, body + "+", at, [[0.194, 0.184, 0.050, 0.195], [0.208, 0.198, 0.058, 0.188], [0.215, 0.205, 0.060, 0.172], [0.228, 0.218, 0.056, 0.008]], 5, true)
	_shell(kit, door + "+", at, [[0.226, 0.216, 0.055, 0.008], [0.237, 0.227, 0.052, 0.008], [0.245, 0.235, 0.058, 0.001], [0.245, 0.235, 0.058, -0.018], [0.239, 0.229, 0.052, -0.030], [0.226, 0.224, 0.040, -0.034], [0.214, 0.214, 0.030, -0.030], [0.203, 0.203, 0.020, -0.024]], 5)
	_shell(kit, body + "-", at, [[0.200, 0.190, 0.050, 0.190], [0.228, 0.218, 0.050, 0.008]], 2, true)
	_shell(kit, door + "-", at, [[0.226, 0.216, 0.050, 0.008], [0.245, 0.235, 0.050, 0.000], [0.243, 0.233, 0.050, -0.026], [0.203, 0.203, 0.016, -0.026]], 2)
	_band(kit, door, _plate_ring(at, Vector2(0.203, 0.203), 0.018, -0.024), _plate_ring(at, Vector2(0.199, 0.199), 0.016, -0.010), 3)
	match style:
		"hood":
			var outer := _plate_ring(at, Vector2(0.214, 0.219), 0.022, -0.028)
			var inner := _plate_ring(at, Vector2(0.211, 0.216), 0.020, -0.028)
			var ends: Array[Vector3] = []
			var lip: Array[Vector3] = []
			var flat := _plate_ring(Transform3D.IDENTITY, Vector2(0.214, 0.219), 0.022, 0.0)
			for i in outer.size():
				# Short at the foot of the sides and longest over the top.
				var far := at.basis * Vector3(0, 0, -lerpf(0.026, 0.136, smoothstep(-0.20, 0.20, flat[i].y)))
				ends.append(outer[i] + far)
				lip.append(inner[i] + far)
			_band(kit, door, outer, ends, 4, 2, 9)
			_band(kit, door, ends, lip, -1, 2, 9)
			_band(kit, "dull", lip, inner, 5, 2, 9)
		"crate":
			var a := _plate_ring(at, Vector2(0.214, 0.214), 0.022, -0.024)
			var b := _plate_ring(at, Vector2(0.214, 0.214), 0.022, -0.068)
			var c := _plate_ring(at, Vector2(0.207, 0.207), 0.016, -0.068)
			_band(kit, door, a, b, 4)
			_band(kit, door, b, c)
			_band(kit, "dull", c, _plate_ring(at, Vector2(0.207, 0.207), 0.016, -0.024), 5)
	_lens(lenses, at * Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.010)), PED, HAND, 5.0 if style == "crate" else 3.0, first, 1.0 if points else 0.0)
	for y: float in [1.0, -1.0]:
		# The boss with the hole that a pipe goes into.
		tube(kit, body + "+", [at * Vector3(0, y * 0.205, HeadMounts.INTO), at * Vector3(0, y * 0.219, HeadMounts.INTO), at * Vector3(0, y * 0.223, HeadMounts.INTO)], [0.048, 0.046, 0.042], 10)
		for x: float in [-0.145, 0.145]:
			# Two ears, one on the box and one on the door, and the bolt that joins them: above with a wing nut.
			_ear(kit, body + "+", at, x, y, 0.218, 0.054, 0.014)
			box(kit, door + "+", at * Transform3D(Basis.IDENTITY, Vector3(x, y * 0.247, -0.006)), Vector3(0.012, 0.019, 0.007))
			tube(kit, steel + "+", [at * Vector3(x, y * 0.254, 0.026), at * Vector3(x, y * 0.254, -0.030)], [0.0045, 0.0045], 4)
			if y > 0.0:
				box(kit, steel + "+", at * Transform3D(Basis.IDENTITY, Vector3(x, 0.254, -0.021)), Vector3(0.014, 0.006, 0.0025))
	for x: float in [-0.229, 0.229]:
		for y: float in [-0.125, 0.125]:
			box(kit, steel + "+", at * Transform3D(Basis.IDENTITY, Vector3(x, y, -0.0335)), Vector3(0.004, 0.004, 0.002))
	kit.erase(COAT)


## A skin through outlines from the back to the front, each [half as wide, half as tall, corners, back], closed behind
## with `back`. `n` points to a corner.
static func _shell(kit: Dictionary, key: String, at: Transform3D, rings: Array, n: int, back := false) -> void:
	var was: Array[Vector3] = []
	var deep := 0.0
	for q: Array in rings:
		var ring := _plate_ring(at, Vector2(q[0], q[1]), q[2], q[3], n)
		if not was.is_empty():
			# The seam and the edge round the back lose their paint first, the sides last.
			_band(kit, key, was, ring, 1, 0, -1, 0.36 if absf(q[3] - deep) > 0.05 else 0.54)
		elif back:
			for i in range(1, ring.size() - 1):
				_quad(kit, key, ring[0], ring[i + 1], ring[i], ring[0], -1, 0.0)
		deep = q[3]
		was = ring


## A wedge on the top (`up` 1) or the foot (-1) of a box: broad where it grows out of it, at `from` over the middle.
static func _ear(kit: Dictionary, key: String, at: Transform3D, x: float, up: float, from: float, deep: float, half: float) -> void:
	var p := func(side: float, y: float, z: float) -> Vector3: return at * Vector3(x + side * half * up, up * (from + y), z)
	var a: Array = [[0.0, 0.006], [0.034, 0.006], [0.044, 0.010], [0.044, 0.018], [0.036, 0.024], [-0.008, deep]]
	for i in a.size() - 1:
		_quad(kit, key, p.call(-1.0, a[i][0], a[i][1]), p.call(1.0, a[i][0], a[i][1]), p.call(1.0, a[i + 1][0], a[i + 1][1]), p.call(-1.0, a[i + 1][0], a[i + 1][1]))
	for i in range(1, a.size() - 1):
		_quad(kit, key, p.call(1.0, a[0][0], a[0][1]), p.call(1.0, a[i + 1][0], a[i + 1][1]), p.call(1.0, a[i][0], a[i][1]), p.call(1.0, a[0][0], a[0][1]))
		_quad(kit, key, p.call(-1.0, a[0][0], a[0][1]), p.call(-1.0, a[i][0], a[i][1]), p.call(-1.0, a[i + 1][0], a[i + 1][1]), p.call(-1.0, a[0][0], a[0][1]))


## What holds a pedestrian head on its pole, `m` as HeadMounts.on says. `look`: the material of the pipes under "arms",
## of bolts and bands under "steel", whether it is banded on or bolted, and whether the pipes turn in a tee.
static func ped_mount(kit: Dictionary, m: Dictionary, look: Dictionary, r: float) -> void:
	var f: Transform3D = m.frame
	var key: String = look.arms
	var to := f * Vector3(0, 0, HeadMounts.INTO)
	if look.get("age", 0.0) > 0.0 and key != "galv":
		kit[COAT] = [look.age, look.wear]
	_ped_mount(kit, m.kind, f, key, to, look, r)
	kit.erase(COAT)


static func _ped_mount(kit: Dictionary, kind: String, f: Transform3D, key: String, to: Vector3, look: Dictionary, r: float) -> void:
	if kind == "top":
		# A round collar in two halves, clamped over the end of the pole.
		var y := to.y - 0.216
		tube(kit, key + "+", [Vector3(0, y + 0.01, 0), Vector3(0, y - 0.010, 0), Vector3(0, y - 0.012, 0), Vector3(0, y - 0.036, 0), Vector3(0, y - 0.038, 0), Vector3(0, y - 0.046, 0), Vector3(0, y - 0.048, 0), Vector3(0, y - 0.090, 0), Vector3(0, y - 0.092, 0)], [0.052, 0.052, 0.076, 0.076, 0.068, 0.068, 0.076, 0.076, 0.060], 14)
		tube(kit, key + "-", [Vector3(0, y + 0.01, 0), Vector3(0, y - 0.092, 0)], [0.074, 0.074], 7)
		for s: float in [-1.0, 1.0]:
			box(kit, key + "+", Transform3D(f.basis, Vector3(0, y - 0.069, 0) + f.basis.x * s * 0.084), Vector3(0.014, 0.016, 0.014))
			tube(kit, look.steel + "+", [Vector3(0, y - 0.069, 0) + f.basis.x * s * 0.088 + f.basis.z * 0.022, Vector3(0, y - 0.069, 0) + f.basis.x * s * 0.088 - f.basis.z * 0.022], [0.005, 0.005], 5)
		return
	var way := (to * Vector3(1, 0, 1)).normalized()
	var out := (to * Vector3(1, 0, 1)).length()
	var level := Basis.looking_at(-way, Vector3.UP)
	if kind.begins_with("clamp"):
		# A flat casting bolted along the side of the box, and its other half, hinged on it, against the pole.
		var c := Vector3(0, to.y, 0)
		var side := out - 0.222
		box(kit, key, Transform3D(level, c + way * (side - 0.008)), Vector3(0.052, 0.150, 0.010))
		box(kit, key, Transform3D(level, c + way * (side - 0.026)), Vector3(0.044, 0.156, 0.008))
		for s: float in [-1.0, 1.0]:
			# Two ribs lie against the round of the pole.
			box(kit, key, Transform3D(level, c + way * ((side - 0.034 + r * 0.8) / 2.0) + level.x * s * 0.030), Vector3(0.007, 0.156, (side - 0.034 - r * 0.8) / 2.0))
			tube(kit, key + "+", [c + way * (side - 0.018) + level.x * 0.056 + Vector3(0, s * 0.10 - 0.02, 0), c + way * (side - 0.018) + level.x * 0.056 + Vector3(0, s * 0.10 + 0.02, 0)], [0.009, 0.009], 6)
			tube(kit, look.steel + "+", [c + way * (side - 0.018) - level.x * 0.054 + Vector3(0, s * 0.10 - 0.026, 0), c + way * (side - 0.018) - level.x * 0.054 + Vector3(0, s * 0.10 + 0.026, 0)], [0.006, 0.006], 5)
		return
	_pipes(kit, to, HeadMounts.PIPE, look, r)


## The two pipes from a pole to a head, `up` over and under `to`, which is on the axis that they turn into.
static func _pipes(kit: Dictionary, to: Vector3, up: float, look: Dictionary, r: float, plate := 0.062) -> void:
	var key: String = look.arms
	var way := (to * Vector3(1, 0, 1)).normalized()
	var out := (to * Vector3(1, 0, 1)).length()
	var level := Basis.looking_at(-way, Vector3.UP)
	var inside := r * 0.8
	for s: float in [1.0, -1.0]:
		var y := to.y + s * up
		var hub := Vector3(0, y, 0) + way * r
		var end := Vector3(0, y, 0) + way * out
		box(kit, key + "+", Transform3D(level, hub), Vector3(0.036, plate, 0.016))
		tube(kit, key + "+", [hub, hub + way * 0.030, hub + way * 0.044, hub + way * 0.046], [0.038, 0.036, 0.032, 0.026], 10)
		for b: float in [0.016 - plate, plate - 0.016]:
			if look.banded:
				box(kit, look.steel + "+", Transform3D(level, hub + way * 0.0165 + Vector3(0, b, 0)), Vector3(0.0365, 0.007, 0.001))
			else:
				tube(kit, look.steel + "+", [hub + way * 0.014 + Vector3(0, b, 0), hub + way * 0.026 + Vector3(0, b, 0)], [0.010, 0.010], 6)
		bent(kit, key + "+", hub + way * 0.04, end, s * -0.056, 0.0235, 0.042, look.tee)
		tube(kit, key + "-", [Vector3(0, y, 0) + way * inside, end - way * 0.012, end - Vector3(0, s * 0.056, 0)], [0.026, 0.026, 0.026], 4, way.cross(Vector3.UP))


## What holds a signal head beside its pole, in the frame `f` of the head: a pipe over it and one under it.
static func side_mount(kit: Dictionary, f: Transform3D, look: Dictionary, r: float) -> void:
	if look.get("age", 0.0) > 0.0 and look.arms != "galv":
		kit[COAT] = [look.age, look.wear]
	_pipes(kit, f * Vector3(0, 0, 0.075), HeadMounts.SIGNAL_PIPE, look, r, 0.040)
	kit.erase(COAT)


const UNDER := 0.078            # from the foot of the lowest head of a cluster to the hub below it, and from the top to the one above
const INTO := 0.010             # how far a pipe goes into a head, so that no gap shows from any distance

## What holds a cluster together: a hub over the middle and one below it, and from both a pipe to each head. `frames`: where
## the heads are, `tall`: from the middle of each to its top and its foot, `up`: the wire above, `r`: half of the
## pole that goes up through the middle, if there is one. `loose`: which heads are not held at their foot, because they are down
## or hang crooked. With all of them so there is no hub below.
static func cluster(kit: Dictionary, frames: Array, tall: Array, up: Vector3, look: Dictionary, r := 0.034, loose := []) -> void:
	var key: String = look.body
	if look.get("age", 0.0) > 0.0:
		kit[COAT] = [look.age, look.wear]
	var most: float = tall.max()
	var foot := Vector3(up.x, (frames[0] as Transform3D).origin.y, up.z)
	for s: float in [1.0, -1.0]:
		if s < 0.0 and loose.size() == frames.size():
			break
		var hub := foot + Vector3(0, s * (most + UNDER), 0)
		tube(kit, key + "+", [hub - Vector3(0, 0.040, 0), hub - Vector3(0, 0.036, 0), hub + Vector3(0, 0.036, 0), hub + Vector3(0, 0.040, 0)], [r - 0.004, r + 0.012, r + 0.012, r - 0.004], 12)
		tube(kit, key + "-", [hub - Vector3(0, 0.040, 0), hub + Vector3(0, 0.040, 0)], [r + 0.012, r + 0.012], 6)
		for i in frames.size():
			if s < 0.0 and i in loose:
				continue
			var end: Vector3 = (frames[i] as Transform3D) * Vector3(0, 0, 0.075)
			end.y = hub.y
			bent(kit, key, hub, end, -s * (UNDER + INTO + most - float(tall[i])), 0.0235, 0.042, look.get("tee", false))
	var top := foot + Vector3(0, most + 0.10, 0)
	if up.y > top.y:
		tube(kit, key, [top, up], [0.024, 0.024], 8)
	kit.erase(COAT)


## What holds a head before an arm: an upright pipe clamped to it, and from its ends a flat bar over the head and one under
## it. `on`: the middle of the arm there, `thick` its half width, `along` its direction.
static func hanger(kit: Dictionary, key: String, frame: Transform3D, on: Vector3, thick: float, along: Vector3, top: float, bottom: float) -> void:
	var z := clampf(0.30 - thick - 0.028, 0.180, 0.215)
	var back := frame * Vector3(0, 0, z)
	tube(kit, key, [back + Vector3(0, top + 0.05, 0), back + Vector3(0, bottom - 0.05, 0)], [0.021, 0.021], 8)
	for y: float in [top, bottom]:
		box(kit, key, frame * Transform3D(Basis.IDENTITY, Vector3(0, y, (0.055 + z) / 2.0)), Vector3(0.019, 0.006, (z - 0.055) / 2.0))
		box(kit, key + "+", frame * Transform3D(Basis.IDENTITY, Vector3(0, y, z)), Vector3(0.030, 0.020, 0.028))
		tube(kit, key + "+", [frame * Vector3(0, y - signf(y) * 0.010, 0.075), frame * Vector3(0, y + signf(y) * 0.016, 0.075)], [0.017, 0.017], 6)
	# The casting between them, and its band round the arm.
	var deep := maxf(0.30 - thick - z, 0.0) / 2.0 + 0.030
	box(kit, key, frame * Transform3D(Basis.IDENTITY, Vector3(0, on.y - frame.origin.y, z - 0.006 + deep)), Vector3(0.046, 0.058, deep))
	tube(kit, key + "+", [on - along * 0.020, on + along * 0.020], [thick + 0.005, thick + 0.005], 14)
	# The cable comes out of the arm and hangs in a loop before it goes in at the top of the head.
	var s := frame.basis.x * 0.10
	tube(kit, "cable", [on + s, on + s - Vector3(0, thick + 0.05, 0) - frame.basis.z * 0.03, back + s * 0.9 + Vector3(0, 0.02, 0), back + s * 0.7 + Vector3(0, top * 0.55, 0), frame * Vector3(0.03, top - 0.04, 0.12)], [0.008, 0.008, 0.008, 0.008, 0.008], 5)


## A pipe that runs level from `from` to over `end` and turns there, `turn` metres up or down, in an elbow with a collar
## at each end or in a square tee with a cap.
static func bent(kit: Dictionary, key: String, from: Vector3, end: Vector3, turn: float, r: float, round_: float, tee: bool) -> void:
	var way := ((end - from) * Vector3(1, 0, 1)).normalized()
	var square := way.cross(Vector3.UP)
	var down := Vector3(0, signf(turn), 0)
	var fat := r * 1.28
	if tee:
		var level := Basis.looking_at(-way, Vector3.UP)
		tube(kit, key, [from, end], [r, r], 10)
		box(kit, key, Transform3D(level, end), Vector3(fat, fat * 1.12, fat))
		tube(kit, key, [end - way * (fat + 0.022), end - way * fat * 0.9], [fat, fat], 10)
		tube(kit, key, [end, end + Vector3(0, turn, 0)], [fat, fat], 10, square)
		tube(kit, key, [end - down * fat, end - down * (fat + 0.008), end - down * (fat + 0.012)], [fat * 0.92, fat * 0.92, fat * 0.7], 10, square)
		return
	var pts := [end - way * (round_ + 0.020), end - way * (round_ + 0.004), end - way * round_]
	var rs := [fat * 1.12, fat * 1.12, fat]
	for i in range(1, 4):
		var a := i * PI / 6.0
		pts.append(end - way * round_ * (1.0 - sin(a)) + down * round_ * (1.0 - cos(a)))
		rs.append(fat)
	pts.append(end + Vector3(0, turn, 0))
	rs.append(fat * 1.12)
	tube(kit, key, [from, end - way * round_], [r, r], 10)
	tube(kit, key, pts, rs, 10, square)


## A steel band round a pole.
static func band(kit: Dictionary, key: String, y: float, r: float) -> void:
	var n := 18
	for i in n:
		var a := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / n) * (r + 0.006)
		var b := Vector3.RIGHT.rotated(Vector3.UP, TAU * (i + 1) / n) * (r + 0.006)
		_quad(kit, key + "+", b + Vector3(0, y - 0.008, 0), a + Vector3(0, y - 0.008, 0), a + Vector3(0, y + 0.008, 0), b + Vector3(0, y + 0.008, 0), 1)


# ---------------------------------------------------------------- supports

static func pole(kit: Dictionary, key: String, h: float, r0: float, r1: float, plate := true) -> void:
	tube(kit, key, [Vector3(0, 0.05, 0), Vector3(0, h * 0.5, 0), Vector3(0, h, 0), Vector3(0, h + 0.04, 0)], [r0, (r0 + r1) / 2.0, r1, r1 * 0.6], 18)
	if plate:
		tube(kit, "concrete", [Vector3(0, -0.8, 0), Vector3(0, 0.035, 0)], [0.47, 0.47], 20)
		box(kit, key, Transform3D(Basis.IDENTITY, Vector3(0, 0.075, 0)), Vector3(r0 + 0.12, 0.022, r0 + 0.12))
		for s: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			var p := Vector3(s.x * (r0 + 0.07), 0.0, s.y * (r0 + 0.07))
			tube(kit, "galv", [p, p + Vector3(0, 0.17, 0)], [0.018, 0.018], 6)
			tube(kit, "galv", [p + Vector3(0, 0.097, 0), p + Vector3(0, 0.13, 0)], [0.032, 0.032], 6)
		# The handhole cover.
		box(kit, key, Transform3D(Basis.IDENTITY, Vector3(0, 0.62, -r0 * 0.985)), Vector3(0.055, 0.085, 0.012))


## A cast pedestal with a pipe standing in it.
static func pedestal(kit: Dictionary, key: String, h: float) -> void:
	box(kit, "concrete", Transform3D(Basis.IDENTITY, Vector3(0, -0.10, 0)), Vector3(0.26, 0.11, 0.26))
	var st := {}
	Vehicles.block(st, key, Vector3(-0.185, 0.01, -0.185), Vector3(0.185, 0.36, 0.185), 0.10, 0.10, 0.10)
	Vehicles._move(kit, st, Vector3.ZERO)
	box(kit, key, Transform3D(Basis.IDENTITY.rotated(Vector3.RIGHT, 0.0), Vector3(0, 0.15, -0.148)), Vector3(0.085, 0.09, 0.02))
	# In a bare base it is a zinc one. Bright aluminium flared in the sun like a lamp over the head.
	tube(kit, "galv" if key == "alu" else key, [Vector3(0, 0.3, 0), Vector3(0, h, 0), Vector3(0, h + 0.03, 0)], [0.057, 0.057, 0.03], 14)


## A straight arm with its clamp. Returns nothing: points on it come from `arm_y`.
static func arm(kit: Dictionary, key: String, dir: Vector3, length: float, y: float, pole_r: float, clamp_box: bool) -> void:
	var a := Vector3(0, y, 0) + dir * (pole_r * 0.7)
	var b := dir * length + Vector3(0, y, 0)
	var r0 := clampf(0.055 + length * 0.0062, 0.08, 0.15)
	tube(kit, key, [a, (a + b) / 2.0, b, b + dir * 0.02], [r0, (r0 + 0.055) / 2.0, 0.055, 0.03], 16)
	var frame := Transform3D(Basis.looking_at(dir, Vector3.UP), Vector3(0, y, 0))
	if clamp_box:
		for z: float in [-pole_r - 0.035, pole_r + 0.035]:
			box(kit, key, frame * Transform3D(Basis.IDENTITY, Vector3(0, 0, z)), Vector3(0.20, 0.25, 0.016))
		for s: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			var p := frame * Vector3(s.x * 0.165, s.y * 0.20, -pole_r - 0.09)
			var q := frame * Vector3(s.x * 0.165, s.y * 0.20, pole_r + 0.09)
			tube(kit, "galv", [p, q], [0.013, 0.013], 6)
		for s: float in [-1.0, 1.0]:
			box(kit, key, frame * Transform3D(Basis.IDENTITY, Vector3(s * 0.12, 0, 0)), Vector3(0.012, 0.22, pole_r + 0.03))
	else:
		box(kit, key, frame * Transform3D(Basis.IDENTITY, Vector3(0, 0, -pole_r - 0.05)), Vector3(0.21, 0.21, 0.02))
		box(kit, key, frame * Transform3D(Basis.IDENTITY, Vector3(0, 0, -pole_r * 0.55)), Vector3(0.15, 0.17, pole_r * 0.55))
		for s: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			tube(kit, "galv", [frame * Vector3(s.x * 0.16, s.y * 0.16, -pole_r - 0.01), frame * Vector3(s.x * 0.16, s.y * 0.16, -pole_r - 0.10)], [0.02, 0.02], 6)


## Half as thick as an arm is `u` metres out, as `arm` and `swept_arm` draw it.
static func arm_thick(swept: bool, u: float, length: float) -> float:
	return lerpf(0.09 if swept else clampf(0.055 + length * 0.0062, 0.08, 0.15), 0.05 if swept else 0.055, clampf(u / length, 0.0, 1.0))


## The curved arm of a town-centre signal: up at forty-odd degrees, then nearly level at `y`.
static func swept_arm(kit: Dictionary, key: String, dir: Vector3, length: float, y: float, pole_r: float) -> void:
	var pts: Array = []
	var rs: Array = []
	for i in 15:
		var f := i / 14.0
		pts.append(dir * lerpf(pole_r * 0.8, length, f) + Vector3(0, swept_y(f * length, length, y), 0))
		rs.append(lerpf(0.09, 0.05, f))
	tube(kit, key, pts, rs, 14)
	var foot := swept_y(0.0, length, y)
	var frame := Transform3D(Basis.looking_at(dir, Vector3.UP), Vector3(0, foot, 0))
	box(kit, key, frame * Transform3D(Basis.IDENTITY, Vector3(0, 0.02, -pole_r)), Vector3(0.15, 0.19, 0.02))
	tube(kit, key, [Vector3(0, foot - 0.22, 0), Vector3(0, foot + 0.26, 0)], [pole_r + 0.03, pole_r + 0.03], 16)


static func swept_y(u: float, length: float, y: float) -> float:
	var f := clampf(u / minf(length, 3.2), 0.0, 1.0)
	return y - 1.35 * (1.0 - f) * (1.0 - f) - 0.10 * (1.0 - u / length)


static func ornamental_base(kit: Dictionary, key: String) -> void:
	tube(kit, "concrete", [Vector3(0, -0.4, 0), Vector3(0, 0.02, 0)], [0.42, 0.42], 20)
	tube(kit, key, [Vector3(0, 0.0, 0), Vector3(0, 0.10, 0), Vector3(0, 0.13, 0), Vector3(0, 0.55, 0), Vector3(0, 0.62, 0), Vector3(0, 0.70, 0), Vector3(0, 0.98, 0), Vector3(0, 1.05, 0)], [0.36, 0.36, 0.31, 0.24, 0.27, 0.22, 0.155, 0.17], 16)


## A damper: a flat plate held level over the arm on a short post, its length along the arm. The air it has to
## push stops a long arm galloping up and down in a steady wind.
static func damper(kit: Dictionary, on: Vector3, dir: Vector3, r: float) -> void:
	var f := Transform3D(Basis.looking_at(dir, Vector3.UP), on)
	for z: float in [-0.055, 0.055]:
		tube(kit, "galv", [f * Vector3(0, 0, z - 0.016), f * Vector3(0, 0, z + 0.016)], [r + 0.014, r + 0.014], 14)
	box(kit, "galv", f * Transform3D(Basis.IDENTITY, Vector3(r + 0.035, 0.03, 0)), Vector3(0.028, 0.085, 0.085))
	var foot := f * Vector3(r + 0.045, -0.06, 0)
	var top := foot + Vector3(0, 0.98, 0)
	tube(kit, "alu", [foot, top], [0.030, 0.030], 12)
	tube(kit, "galv", [top - Vector3(0, 0.10, 0), top - Vector3(0, 0.02, 0), top], [0.040, 0.046, 0.085], 14)
	var plate := Transform3D(f.basis, top + Vector3(0, 0.022, 0))
	box(kit, "alu", plate, Vector3(0.205, 0.004, 0.84))
	# The casting under it: a spine with a foot across each end.
	box(kit, "galv", plate * Transform3D(Basis.IDENTITY, Vector3(0, -0.012, 0)), Vector3(0.028, 0.009, 0.36))
	for z: float in [-0.36, 0.36]:
		box(kit, "galv", plate * Transform3D(Basis.IDENTITY, Vector3(0, -0.012, z)), Vector3(0.14, 0.009, 0.026))


static func evp(kit: Dictionary, at: Transform3D) -> void:
	tube(kit, "black", [at.origin, at.origin + Vector3(0, 0.10, 0)], [0.018, 0.018], 6)
	var c := at * Transform3D(Basis.IDENTITY, Vector3(0, 0.14, 0))
	tube(kit, "black", [c * Vector3(0, 0, 0.06), c * Vector3(0, 0, -0.09)], [0.045, 0.04], 10)


## A loose push button on the bench in the shop. Those in the street are in PushButtons.
static func button(kit: Dictionary, at: Transform3D) -> void:
	box(kit, "yellow", at * Transform3D(Basis.IDENTITY, Vector3(0, 0, -0.03)), Vector3(0.062, 0.115, 0.03))
	tube(kit, "alu", [at * Vector3(0, -0.02, -0.055), at * Vector3(0, -0.02, -0.075)], [0.028, 0.026], 14)
