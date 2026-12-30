class_name SolarKit
extends RefCounted
## A post that makes its own power: a panel turned to the south, a cabinet with the battery and the controller, and one or
## two heads that these drive, LEDs in the border of a sign, or a bar with two flat lamps. It says nothing about what they are for: a
## school zone has the heads over its sign, some STOP signs have a red one, or a border that flashes, and a crossing in the middle of a
## block has the bar under its sign.
## In the post's own space y is up from the sidewalk and -Z is the way its heads look.

const POLE := 0.057              # half of a pipe of 4 1/2 inches
const BOX := Vector3(0.18, 0.26, 0.125)        # half of the cabinet
const BOX_UP := 1.45             # the middle of it: at the height of a chest, out of the way of the sign
const PANEL := Vector2(0.62, 0.78)
const STEEP := 0.82              # how far the panel leans back, in radians from lying flat
const REACH := 420.0
## The bar, in the measures of tools/world/midblock.mjs (BAR): two lamps of 7 by 3 inches, 8 inches between them.
const BAR := Vector2(0.292, 0.057)             # half of its housing
const BAR_LAMP := Vector2(0.0889, 0.0381)      # half of a lamp
const BAR_OUT := 0.1905                        # the middle of a lamp from the middle of the bar
const SLIM := 0.032              # half of a square post of 2 1/2 inches
const THIN := 0.012
const HALF := 0.5                # the size of the box on such a post, of the large one
const BESIDE := 0.020            # how far to one side of the middle the pipe is, so that a plate fits beside it
const SMALL := Vector2(0.42, 0.40)
const LED := 0.0032              # half of an LED: a quarter of an inch


## `spec`: {heads: the middle of each, Vector2 across (to the left of who looks at it) and up, `south`: the way to the south
## in the post's own space, `body`: the paint of the heads}. And for a lighter one: `slim`: a square post with holes, as signs have
## them, with a small panel and the battery in a box under it, `type`: another kind of head than "beacon", `visor`, `high`: how high the
## post is, whatever is on it, `neck`: where the names of streets begin, if the sign has any, and `edge`: LEDs in the border of a sign, {n, flat: from its middle to a side of them, up, ahead: how
## far before the post its face is, white}. With a bar instead of heads: {`bar`: how high its middle is, `both`: whether it looks both
## ways, `top`: how high the sign over it ends, `finish`: the paint of the post, `rapid`: the material of its lamps}. Returns how high the top of the post is.
static func top(spec: Dictionary) -> float:
	if spec.has("bar"):
		return float(spec.top) + 0.10
	if spec.has("high"):
		return spec.high
	return (spec.heads as Array).map(func(h: Vector2) -> float: return h.y).max() + Hardware.SECTION / 2.0 + 0.16


## Puts the whole of it under `root`. The heads are lamps 0 and 1 of the material it returns: `lit` lights them. It is null where there is none.
static func build(root: Node3D, spec: Dictionary) -> ShaderMaterial:
	var kit := {}
	var lens := SurfaceTool.new()
	lens.begin(Mesh.PRIMITIVE_TRIANGLES)
	lens.set_custom_format(0, SurfaceTool.CUSTOM_RGBA_FLOAT)
	var high := top(spec)
	if spec.get("slim", false):
		# Where names of streets are on the sign the post ends below them, and a thin pipe goes on up beside them.
		var neck: float = spec.get("neck", 0.0)
		_slim_post(kit, neck if neck > 0.0 else high)
		_small_straps(kit, neck - 0.30 if neck > 0.0 else high - 0.42)
		if neck > 0.0:
			Hardware.tube(kit, "galv", [Vector3(BESIDE, neck - 0.02, 0), Vector3(BESIDE, high, 0)], [THIN, THIN], 10)
	elif spec.has("bar"):
		_foot(kit, high, spec.finish)
		_bars(kit, lens, spec)
		_straps(kit, facing(spec))
	else:
		_post(kit, high)
		_straps(kit)
	_heads(kit, lens, spec)
	var body := MeshInstance3D.new()
	body.name = "Body"
	var bare := Hardware.commit(kit)
	body.mesh = whole(bare, spec)
	body.set_meta("bare", bare)
	body.visibility_range_end = REACH
	root.add_child(body)
	if (spec.heads as Array).is_empty() and not spec.has("bar"):
		return null
	var glass := MeshInstance3D.new()
	glass.name = "Glass"
	glass.mesh = lens.commit()
	glass.material_override = spec.rapid if spec.has("bar") else Hardware.lenses_of()
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glass.visibility_range_end = 1100.0
	root.add_child(glass)
	return glass.material_override


## The box and the panel are the same on every post of a kind, and each can change by itself: [mesh, where], the box first and
## the panel last. Between them is the bar, if it has one.
static func parts(spec: Dictionary) -> Array:
	var thick := POLE if not spec.get("slim", false) else THIN if spec.has("neck") else SLIM
	var out := [[case_of(false, coat(spec)), box_frame(spec)]]
	if spec.has("bar"):
		var both: bool = spec.get("both", false)
		out.append([shared("bar %s" % both, _bar_box.bind(both)), Transform3D(Basis.IDENTITY, Vector3(0, spec.bar, 0))])
	return out + [[shared("panel %s" % thick, _panel.bind(size_of(spec), thick)), panel_at(spec, 0.0)]]


## All of a post in one mesh, as it is for everybody who only drives by: one draw for each material, and no more.
static func whole(body: Mesh, spec: Dictionary) -> ArrayMesh:
	var by := {}
	for q: Array in [[body, Transform3D.IDENTITY]] + parts(spec):
		for i in (q[0] as Mesh).get_surface_count():
			var m: Material = q[0].surface_get_material(i)
			if not by.has(m):
				by[m] = SurfaceTool.new()
			(by[m] as SurfaceTool).append_from(q[0], i, q[1])
	var out := ArrayMesh.new()
	for m: Material in by:
		(by[m] as SurfaceTool).commit(out)
		out.surface_set_material(out.get_surface_count() - 1, m)
	return out


static func size_of(spec: Dictionary) -> Vector2:
	return SMALL if spec.get("slim", false) else PANEL


## How high the middle of a panel is over the top of its post.
static func rise(size: Vector2) -> float:
	return 0.02 + size.y * 0.23


static var _meshes := {}


## A mesh that all posts have in common, drawn once.
static func shared(key: String, draw: Callable) -> ArrayMesh:
	if not _meshes.has(key):
		var kit := {}
		draw.call(kit)
		_meshes[key] = Hardware.commit(kit)
	return _meshes[key]


static func show_(under: Node3D, mesh: Mesh, far := 40.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.visibility_range_end = far
	under.add_child(mi)
	return mi


## What the wind and the birds leave on the glass.
static func dust() -> Mesh:
	if not _meshes.has("dust"):
		var q := QuadMesh.new()
		q.size = PANEL - Vector2(0.05, 0.05)
		q.orientation = PlaneMesh.FACE_Y
		q.center_offset = Vector3(0, 0.013, 0)
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.42, 0.36, 0.26, 0.90)
		m.albedo_texture = Mats.grain()
		m.uv1_scale = Vector3(1.3, 1.7, 1.0)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.roughness = 1.0
		q.material = m
		_meshes.dust = q
	return _meshes.dust


static func case_of(open: bool, paint := "alu") -> ArrayMesh:
	return shared("open " + paint, _open_case.bind(paint)) if open else shared("shut " + paint, _cabinet.bind(paint))


## Where the panel is, `turned` by so much from the south: at its middle, its own up the way it faces, its Z the lower edge.
static func panel_at(spec: Dictionary, turned: float) -> Transform3D:
	var to := Vector3(spec.south.x, 0, spec.south.z).normalized().rotated(Vector3.UP, turned)
	return Transform3D(Basis(Vector3.UP.cross(to), Vector3.UP, to) * Basis(Vector3.RIGHT, STEEP), Vector3(BESIDE if spec.has("neck") else 0.0, top(spec) + rise(size_of(spec)), 0) + to * 0.05)


## A cast square base that breaks away, bolted to its footing, and the pipe that is screwed into it.
static func _post(kit: Dictionary, high: float) -> void:
	Hardware.box(kit, "concrete", Transform3D(Basis.IDENTITY, Vector3(0, -0.1, 0)), Vector3(0.24, 0.112, 0.24))
	var st := {}
	Vehicles.block(st, "alu", Vector3(-0.17, 0.012, -0.17), Vector3(0.17, 0.05, 0.17))
	Vehicles.block(st, "alu", Vector3(-0.15, 0.05, -0.15), Vector3(0.15, 0.34, 0.15), 0.07, 0.07, 0.07)
	Vehicles._move(kit, st, Vector3.ZERO)
	Hardware.box(kit, "alu+", Transform3D(Basis.IDENTITY, Vector3(0, 0.17, 0.118)), Vector3(0.06, 0.07, 0.012))
	Hardware.tube(kit, "alu", [Vector3(0, 0.33, 0), Vector3(0, 0.40, 0)], [0.076, 0.070], 14)
	Hardware.tube(kit, "galv", [Vector3(0, 0.3, 0), Vector3(0, high, 0), Vector3(0, high + 0.012, 0)], [POLE, POLE, 0.03], 14)


## The post of a crossing: its foot is a cast cone that narrows upward, in the paint of the whole.
static func _foot(kit: Dictionary, high: float, paint: String) -> void:
	var cast := "alu" if paint == "galv" else paint
	Hardware.box(kit, "concrete", Transform3D(Basis.IDENTITY, Vector3(0, -0.1, 0)), Vector3(0.24, 0.112, 0.24))
	Hardware.tube(kit, cast, [Vector3(0, 0.010, 0), Vector3(0, 0.045, 0), Vector3(0, 0.060, 0), Vector3(0, 0.30, 0), Vector3(0, 0.36, 0), Vector3(0, 0.38, 0)], [0.185, 0.185, 0.160, 0.092, 0.082, POLE], 18)
	for k in 4:
		var a := TAU * (k + 0.5) / 4.0
		Hardware.tube(kit, "galv+", [Vector3(cos(a) * 0.170, 0.044, sin(a) * 0.170), Vector3(cos(a) * 0.170, 0.066, sin(a) * 0.170)], [0.011, 0.011], 6)
	Hardware.box(kit, cast + "+", Transform3D(Basis(Vector3.UP, PI / 2.0) * Basis(Vector3.RIGHT, -0.27), Vector3(0.128, 0.17, 0)), Vector3(0.036, 0.055, 0.010))
	Hardware.tube(kit, paint, [Vector3(0, 0.3, 0), Vector3(0, high, 0), Vector3(0, high + 0.012, 0)], [POLE, POLE, 0.03], 14)


## The material of the lamps of one post. Those of a crossing flash together, as all of them read the same clock in the shader.
static func rapid() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/rapid.gdshader")
	return m


## The bar under the sign, before the post and, where people come both ways, behind it: two flat lamps in a black housing, and at each end a
## small one that shows those who wait that it flashes.
static func _bars(kit: Dictionary, lens: SurfaceTool, spec: Dictionary) -> void:
	for face: float in ([-1.0, 1.0] if spec.get("both", false) else [-1.0]):
		var b := Transform3D(Basis.IDENTITY if face < 0.0 else Basis(Vector3.UP, PI), Vector3(0, spec.bar, 0))
		for s: float in [-1.0, 1.0]:
			_lamp(lens, b * Transform3D(Basis.IDENTITY, Vector3(s * BAR_OUT, 0, -0.1185)), BAR_LAMP, 0.0 if s > 0.0 else 1.0, 0.0)
			_lamp(lens, b * Transform3D(Basis(Vector3.UP, -s * PI / 2.0), Vector3(s * (BAR.x + 0.0008), 0, -0.092)), Vector2(0.013, 0.020), 0.0 if s > 0.0 else 1.0, 1.0)
	Hardware.box(kit, "galv", Transform3D(Basis.IDENTITY, Vector3(0, spec.bar, 0)), Vector3(0.020, 0.020, 0.068))
	Hardware.band(kit, "galv", spec.bar, POLE)


## Its housing, round the middle of the bar.
static func _bar_box(kit: Dictionary, both: bool) -> void:
	for face: float in ([-1.0, 1.0] if both else [-1.0]):
		var b := Basis.IDENTITY if face < 0.0 else Basis(Vector3.UP, PI)
		Hardware.box(kit, "paint_black", Transform3D(b, b * Vector3(0, 0, -0.092)), Vector3(BAR.x, BAR.y, 0.026))
		for s: float in [-1.0, 1.0]:
			# A thin frame round each lamp.
			var c := Vector3(s * BAR_OUT, 0, -0.120)
			for y: float in [-1.0, 1.0]:
				Hardware.box(kit, "paint_black+", Transform3D(b, b * (c + Vector3(0, y * (BAR_LAMP.y + 0.006), 0))), Vector3(BAR_LAMP.x + 0.010, 0.005, 0.006))
				Hardware.box(kit, "paint_black+", Transform3D(b, b * (c + Vector3(y * (BAR_LAMP.x + 0.006), 0, 0))), Vector3(0.005, BAR_LAMP.y, 0.006))


## One lamp, flat, looking to its own -Z. COLOR.r: whether it is the right one of the two, as a driver sees them. COLOR.g: a small one.
static func _lamp(lens: SurfaceTool, at: Transform3D, half: Vector2, which: float, small: float) -> void:
	var c: Array[Vector3] = []
	for q: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1), Vector2(1, -1)]:
		c.append(at * Vector3(q.x * half.x, q.y * half.y, 0))
	var uv := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
	for t: Array in [[0, 1, 2], [0, 2, 3]]:
		for k: int in t:
			lens.set_color(Color(which, small, 0.0))
			lens.set_normal(-at.basis.z)
			lens.set_uv(uv[k])
			lens.set_custom(0, Color(0, 0, 0, 0))
			lens.add_vertex(c[k])


static func _heads(kit: Dictionary, lens: SurfaceTool, spec: Dictionary) -> void:
	var look := {"body": spec.get("body", "black"), "plate": "none", "visor": spec.get("visor", "tunnel"), "age": 0.25, "wear": 0.05}
	var thick := SLIM * 1.35 if spec.get("slim", false) else POLE
	var h := Hardware.SECTION / 2.0
	var i := 0
	for at: Vector2 in spec.heads:
		var side := absf(at.x) > 0.01
		# One alone hangs before the post, two stand beside it.
		var frame := Transform3D(Basis.IDENTITY, Vector3(-at.x, at.y, -0.06 if side else -0.178 - thick))
		Hardware.head(kit, lens, frame, spec.get("type", "beacon"), look, i, 0.25)
		for y: float in [-1.0, 1.0]:
			var out := frame * Vector3(0, y * (h + 0.030), 0.075)
			Hardware.tube(kit, "galv", [out - Vector3(0, y * 0.02, 0), out + Vector3(0, y * 0.022, 0)], [0.030, 0.030], 8)
			Hardware.tube(kit, "galv", [out + Vector3(0, y * 0.006, 0), Vector3(0, out.y + y * 0.006, 0.0 if not side else out.z)], [0.021, 0.021], 8)
			if y * at.x >= 0.0:
				Hardware.band(kit, "galv", out.y + y * 0.006, thick)
		i += 1


## The middle of the cabinet: on the far side of the post from the traffic, with its door to whoever stands behind it.
const MIDDLE := Vector3(0, BOX_UP, POLE + 0.012 + BOX.z)
## Where the door hangs, on the right of who looks at it.
const HINGE := MIDDLE + Vector3(BOX.x + 0.010, 0, BOX.z)


## Which way the cabinet hangs, in the post's space. With a bar there is the push button, so it hangs on the side of the traffic.
static func facing(spec: Dictionary) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, PI) if spec.has("bar") else Basis.IDENTITY, Vector3.ZERO)


## The paint of the cabinet.
static func coat(spec: Dictionary) -> String:
	return "alu" if spec.get("finish", "galv") == "galv" else spec.finish


static func _cabinet(kit: Dictionary, paint := "alu") -> void:
	var c := Transform3D(Basis.IDENTITY, MIDDLE)
	Hardware.box(kit, paint, c, BOX)
	_door(kit, HINGE, paint)
	_hood(kit, c, paint)


## The bands and the wires that stay on the post whatever the box does.
static func _straps(kit: Dictionary, way := Transform3D.IDENTITY) -> void:
	for y: float in [-0.17, 0.17]:
		Hardware.band(kit, "galv", BOX_UP + y, POLE)
	# The wires go into the post out of its top.
	Hardware.tube(kit, "dull+", [way * Vector3(0.06, BOX_UP + BOX.y, POLE + 0.10), way * Vector3(0.06, BOX_UP + BOX.y + 0.10, POLE + 0.09), way * Vector3(0.03, BOX_UP + BOX.y + 0.15, POLE - 0.01)], [0.011, 0.011, 0.011], 6)


static func _hood(kit: Dictionary, c: Transform3D, paint := "alu") -> void:
	Hardware.box(kit, paint, c * Transform3D(Basis(Vector3.RIGHT, 0.10), Vector3(0, BOX.y + 0.014, 0.004)), Vector3(BOX.x + 0.022, 0.004, BOX.z + 0.026))


## The door, round its hinge at `h`.
static func _door(kit: Dictionary, h: Vector3, paint := "alu") -> void:
	var c := Transform3D(Basis.IDENTITY, h - Vector3(BOX.x + 0.010, 0, 0))
	Hardware.box(kit, paint, c * Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.006)), Vector3(BOX.x + 0.010, BOX.y + 0.010, 0.006))
	Hardware.box(kit, "dull+", c * Transform3D(Basis.IDENTITY, Vector3(-BOX.x + 0.035, 0, 0.016)), Vector3(0.012, 0.030, 0.006))
	for k in 5:
		Hardware.box(kit, "dull+", c * Transform3D(Basis.IDENTITY, Vector3(0, -BOX.y + 0.045 + k * 0.014, 0.0125)), Vector3(0.055, 0.0028, 0.001))
	for y: float in [-0.15, 0.15]:
		Hardware.box(kit, "alu+", c * Transform3D(Basis.IDENTITY, Vector3(BOX.x + 0.014, y, -0.004)), Vector3(0.007, 0.028, 0.012))


const STRIP := -0.045            # the height of the wire strip over the middle of the box
const UNIT := Vector3(0, 0.115, -0.055)          # the middle of the controller, from the middle of the box
const CELL := Vector3(0, -0.155, 0.0)            # and of the battery
const FACE := 0.047              # from the middle of the controller to its face


## Four sides and a back, with what never comes out of it: the shelf of the battery and the strip that the wires end on.
static func _open_case(kit: Dictionary, paint := "alu") -> void:
	var c := Transform3D(Basis.IDENTITY, MIDDLE)
	var part := func(key: String, at: Vector3, half: Vector3) -> void: Hardware.box(kit, key, c * Transform3D(Basis.IDENTITY, at), half)
	for x: float in [-1.0, 1.0]:
		part.call(paint, Vector3(x * (BOX.x - 0.002), 0, 0), Vector3(0.002, BOX.y, BOX.z))
		part.call(paint, Vector3(0, x * (BOX.y - 0.002), 0), Vector3(BOX.x, 0.002, BOX.z))
	part.call("white", Vector3(0, 0, -BOX.z + 0.004), Vector3(BOX.x - 0.004, BOX.y - 0.004, 0.004))
	part.call("alu", Vector3(0, -0.244, 0), Vector3(0.15, 0.003, 0.10))
	_hood(kit, c, paint)
	part.call("dark", Vector3(0, STRIP, -0.095), Vector3(0.145, 0.018, 0.020))
	for i in 8:
		part.call("bare", Vector3(-0.119 + i * 0.034, STRIP, -0.073), Vector3(0.010, 0.010, 0.002))
	# Red and black to the battery, two from the panel, and one to each lamp.
	for q: Array in [["w_red", -0.119, Vector3(-0.09, -0.07, 0.02)], ["cable", -0.085, Vector3(0.09, -0.07, 0.02)], ["w_red", -0.017, Vector3(-0.155, 0.10, -0.09)], ["cable", 0.017, Vector3(-0.150, 0.16, -0.09)], ["w_orange", 0.085, Vector3(0.155, 0.10, -0.09)], ["w_white", 0.119, Vector3(0.150, 0.16, -0.09)]]:
		var a := MIDDLE + Vector3(q[1], STRIP, -0.070)
		var b: Vector3 = MIDDLE + q[2]
		Hardware.tube(kit, q[0], [a, a.lerp(b, 0.3) + Vector3(0, 0, 0.012), a.lerp(b, 0.7) + Vector3(0, 0, 0.010), b], [0.0035, 0.0035, 0.0035, 0.0035], 5, Vector3.BACK)


static func _battery(kit: Dictionary) -> void:
	Hardware.box(kit, "charcoal", Transform3D(Basis.IDENTITY, Vector3.ZERO), Vector3(0.125, 0.075, 0.070))
	Hardware.box(kit, "dark", Transform3D(Basis.IDENTITY, Vector3(0, 0.077, 0)), Vector3(0.127, 0.005, 0.072))
	Hardware.box(kit, "ivory", Transform3D(Basis.IDENTITY, Vector3(0, -0.005, 0.0705)), Vector3(0.085, 0.040, 0.0008))
	for x: float in [-1.0, 1.0]:
		Hardware.box(kit, "w_red" if x < 0.0 else "w_black", Transform3D(Basis.IDENTITY, Vector3(x * 0.09, 0.085, 0.02)), Vector3(0.016, 0.004, 0.016))


static func _unit(kit: Dictionary) -> void:
	Hardware.box(kit, "face", Transform3D(Basis.IDENTITY, Vector3.ZERO), Vector3(0.130, 0.105, FACE))
	Hardware.box(kit, "dark", Transform3D(Basis.IDENTITY, Vector3(0, 0.035, FACE)), Vector3(0.112, 0.052, 0.0015))
	for i in 3:
		Hardware.box(kit, ["blue", "blue", "w_orange"][i], Transform3D(Basis.IDENTITY, button_at(i)), Vector3(0.026, 0.014, 0.004))


## The middle of one of the three keys on the controller's face, from its own middle.
static func button_at(i: int) -> Vector3:
	return Vector3(-0.075 + i * 0.075, -0.062, FACE + 0.003)


## A ladder of `long` meters, from its foot up its own Y.
static func ladder(kit: Dictionary, long: float) -> void:
	for x: float in [-0.20, 0.20]:
		Hardware.box(kit, "yellow", Transform3D(Basis.IDENTITY, Vector3(x, long / 2.0, 0)), Vector3(0.014, long / 2.0, 0.034))
	for i in range(1, int(long / 0.305)):
		Hardware.box(kit, "alu", Transform3D(Basis.IDENTITY, Vector3(0, i * 0.305, 0)), Vector3(0.19, 0.012, 0.016))


## The panel, round its own middle: how large it is, and what it is clamped to.
static func _panel(kit: Dictionary, size := PANEL, thick := POLE) -> void:
	var p := Transform3D.IDENTITY
	var up := Basis(Vector3.RIGHT, -STEEP)            # from the post's space to the panel's
	var hw := size.x / 2.0
	var hd := size.y / 2.0
	Hardware.box(kit, "cells", p, Vector3(hw - 0.02, 0.010, hd - 0.02))
	for s: float in [-1.0, 1.0]:
		Hardware.box(kit, "alu", p * Transform3D(Basis.IDENTITY, Vector3(s * (hw - 0.010), -0.004, 0)), Vector3(0.011, 0.018, hd))
		Hardware.box(kit, "alu", p * Transform3D(Basis.IDENTITY, Vector3(0, -0.004, s * (hd - 0.010))), Vector3(hw, 0.018, 0.011))
		# The rails it is bolted to.
		Hardware.box(kit, "galv", p * Transform3D(Basis.IDENTITY, Vector3(s * hw * 0.32, -0.032, 0)), Vector3(0.018, 0.012, hd * 0.8))
	Hardware.box(kit, "alu", p * Transform3D(Basis.IDENTITY, Vector3(0, -0.012, 0)), Vector3(hw - 0.021, 0.001, hd - 0.021))
	for i in range(1, 4):
		Hardware.box(kit, "alu+", p * Transform3D(Basis.IDENTITY, Vector3(-hw + i * size.x / 4.0, 0.0101, 0)), Vector3(0.0012, 0.0006, hd - 0.022))
	for i in range(1, 9):
		Hardware.box(kit, "alu+", p * Transform3D(Basis.IDENTITY, Vector3(0, 0.0101, -hd + i * size.y / 9.0)), Vector3(hw - 0.022, 0.0006, 0.0012))
	# A knuckle on a sleeve over the pipe.
	var foot := up * -Vector3(0, rise(size), 0.05)
	Hardware.tube(kit, "galv", [foot + up * Vector3(0, -0.09, 0), foot + up * Vector3(0, 0.05, 0)], [thick + 0.008, thick + 0.008], 12)
	Hardware.tube(kit, "galv", [foot + up * Vector3(0, 0.03, 0), Vector3(0, -0.03, 0)], [0.030, 0.030], 10)
	Hardware.tube(kit, "dull+", [Vector3(0.05, -0.03, hd * 0.26), foot + up * Vector3(0, 0.02, 0.12), foot + up * Vector3(0, -0.12, thick)], [0.008, 0.008, 0.008], 6)


## A star of cracks over the glass, where something hit it.
static func _cracks(kit: Dictionary) -> void:
	var mid := Vector3(0.07, 0.0112, -0.12)
	for i in 11:
		var a := i * TAU / 11.0 + 0.25 * sin(i * 2.7)
		var far := 0.12 + 0.13 * absf(sin(i * 4.1))
		Hardware.box(kit, "white", Transform3D(Basis(Vector3.UP, -a), mid + Vector3(cos(a), 0, sin(a)) * far / 2.0), Vector3(far / 2.0, 0.0006, 0.0016))
	for r: float in [0.035, 0.08]:
		for i in 11:
			var a := (i + 0.5) * TAU / 11.0
			Hardware.box(kit, "white", Transform3D(Basis(Vector3.UP, -a), mid + Vector3(cos(a), 0, sin(a)) * r), Vector3(0.0014, 0.0006, r * 0.27))


## A square post with a hole every two inches, over the one that the sign has on the map.
static func _slim_post(kit: Dictionary, high: float) -> void:
	Hardware.box(kit, "galv", Transform3D(Basis.IDENTITY, Vector3(0, high / 2.0 - 0.1, 0)), Vector3(SLIM, high / 2.0 + 0.1, SLIM))
	for i in int((high - 0.3) / 0.0508):
		Hardware.box(kit, "dull+", Transform3D(Basis.IDENTITY, Vector3(0, 0.15 + i * 0.0508, 0)), Vector3(0.0055, 0.0055, SLIM + 0.0006))


## What holds the small box to such a post, and its wire: two bands. The box itself is the large one at half the size.
static func _small_straps(kit: Dictionary, up: float) -> void:
	var c := Transform3D(Basis.IDENTITY, Vector3(0, up, SLIM + 0.064))
	for y: float in [-0.08, 0.08]:
		Hardware.box(kit, "alu+", c * Transform3D(Basis.IDENTITY, Vector3(0, y, -0.064)), Vector3(SLIM + 0.004, 0.009, 0.068))
	Hardware.tube(kit, "dull+", [c * Vector3(0.05, 0.12, 0.0), c * Vector3(0.05, 0.19, -0.02), Vector3(0.02, up + 0.25, SLIM - 0.005)], [0.008, 0.008, 0.008], 6)


## Where the box is: what is drawn for the one on a thick post, moved and made smaller for a slim one.
static func box_frame(spec: Dictionary) -> Transform3D:
	if not spec.get("slim", false):
		return facing(spec)
	var neck: float = spec.get("neck", 0.0)
	var up := neck - 0.30 if neck > 0.0 else top(spec) - 0.42
	return Transform3D(Basis.from_scale(Vector3.ONE * HALF), Vector3(0, up, SLIM + 0.002 + BOX.z * HALF) - MIDDLE * HALF)


## The LEDs in the border of a sign of eight sides, all in one mesh: the first on a corner, and so on round it. `on` lights them.
static func edge(spec: Dictionary) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = _edge_mesh(spec, false)
	mi.material_override = _led()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 700.0
	mi.set_instance_shader_parameter("on", 0.0)
	return mi


## `few`: a good part of them is burned out, all on one side.
static func _edge_mesh(spec: Dictionary, few: bool) -> ArrayMesh:
	var e: Dictionary = spec.edge
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var all := around(int(e.n), float(e.flat))
	for p in all.slice(0, all.size() * 5 / 8) if few else all:
		for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			st.set_uv(q)
			st.set_normal(Vector3.FORWARD)
			st.set_color(Color(0.85, 0.92, 1.0) if e.white else Hardware.RED)
			# The shader spreads them: from far off they are drawn larger than they are, or none would be left.
			st.add_vertex(Vector3(-p.x, float(e.up) + p.y, -float(e.ahead) - 0.002))
	return st.commit()


static func around(n: int, flat: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var side := n / 8
	for i in n:
		var a := Vector2.from_angle((i / side + 0.5) * PI / 4.0)
		var b := Vector2.from_angle((i / side + 1.5) * PI / 4.0)
		out.append(a.lerp(b, float(i % side) / side) * flat / cos(PI / 8.0))
	return out


static var _leds: ShaderMaterial

static func _led() -> ShaderMaterial:
	if _leds == null:
		_leds = ShaderMaterial.new()
		_leds.shader = load("res://shaders/edge_led.gdshader")
		_leds.set_shader_parameter("size", LED)
	return _leds
