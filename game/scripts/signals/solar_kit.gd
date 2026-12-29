class_name SolarKit
extends RefCounted
## A post that makes its own power: a panel turned to the south, a cabinet with the battery and the controller, and one or
## two amber heads that these drive. It says nothing about what the heads are for: a school zone has them over its sign.
## In the post's own space y is up from the sidewalk and -Z is the way its heads look.

const POLE := 0.057              # half of a pipe of 4 1/2 inches
const BOX := Vector3(0.18, 0.26, 0.125)        # half of the cabinet
const BOX_UP := 1.45             # the middle of it: at the height of a chest, out of the way of the sign
const PANEL := Vector2(0.62, 0.78)
const STEEP := 0.82              # how far the panel leans back, in radians from lying flat
const REACH := 420.0


## `spec`: {heads: the middle of each, Vector2 across (to the left of who looks at it) and up, `south`: the way to the south
## in the post's own space, `body`: the paint of the heads}. Returns how high the top of the post is.
static func top(spec: Dictionary) -> float:
	return (spec.heads as Array).map(func(h: Vector2) -> float: return h.y).max() + Hardware.SECTION / 2.0 + 0.16


## Puts the whole of it under `root`. The heads are lamps 0 and 1 of the material it returns: `lit` lights them.
static func build(root: Node3D, spec: Dictionary) -> ShaderMaterial:
	var kit := {}
	var lens := SurfaceTool.new()
	lens.begin(Mesh.PRIMITIVE_TRIANGLES)
	lens.set_custom_format(0, SurfaceTool.CUSTOM_RGBA_FLOAT)
	var high := top(spec)
	_post(kit, high)
	_heads(kit, lens, spec)
	_straps(kit)
	var body := MeshInstance3D.new()
	body.mesh = Hardware.commit(kit)
	body.visibility_range_end = REACH
	root.add_child(body)
	var glass := MeshInstance3D.new()
	glass.mesh = lens.commit()
	glass.material_override = Hardware.lenses_of()
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glass.visibility_range_end = 1100.0
	root.add_child(glass)
	# The box and the panel are the same on every post, and each can change by itself.
	var box := show_(root, case_of(false), 200.0)
	box.name = "Case"
	var panel := Node3D.new()
	panel.name = "Panel"
	panel.transform = panel_at(spec, 0.0)
	root.add_child(panel)
	show_(panel, shared("panel", _panel), REACH)
	return glass.material_override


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


static func case_of(open: bool) -> ArrayMesh:
	return shared("open", _open_case) if open else shared("shut", _cabinet)


## Where the panel is, `turned` by so much from the south: at its middle, its own up the way it faces, its Z the lower edge.
static func panel_at(spec: Dictionary, turned: float) -> Transform3D:
	var to := Vector3(spec.south.x, 0, spec.south.z).normalized().rotated(Vector3.UP, turned)
	return Transform3D(Basis(Vector3.UP.cross(to), Vector3.UP, to) * Basis(Vector3.RIGHT, STEEP), Vector3(0, top(spec) + 0.20, 0) + to * 0.05)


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


static func _heads(kit: Dictionary, lens: SurfaceTool, spec: Dictionary) -> void:
	var look := {"body": spec.body, "plate": "none", "visor": "tunnel", "age": 0.25, "wear": 0.05}
	var h := Hardware.SECTION / 2.0
	var i := 0
	for at: Vector2 in spec.heads:
		var side := absf(at.x) > 0.01
		# One alone hangs before the post, two stand beside it.
		var frame := Transform3D(Basis.IDENTITY, Vector3(-at.x, at.y, -0.06 if side else -0.235))
		Hardware.head(kit, lens, frame, "beacon", look, i, 0.25)
		for y: float in [-1.0, 1.0]:
			var out := frame * Vector3(0, y * (h + 0.030), 0.075)
			Hardware.tube(kit, "galv", [out - Vector3(0, y * 0.02, 0), out + Vector3(0, y * 0.022, 0)], [0.030, 0.030], 8)
			Hardware.tube(kit, "galv", [out + Vector3(0, y * 0.006, 0), Vector3(0, out.y + y * 0.006, 0.0 if not side else out.z)], [0.021, 0.021], 8)
			if y * at.x >= 0.0:
				Hardware.band(kit, "galv", out.y + y * 0.006, POLE)
		i += 1


## The middle of the cabinet: on the far side of the post from the traffic, with its door to whoever stands behind it.
const MIDDLE := Vector3(0, BOX_UP, POLE + 0.012 + BOX.z)
## Where the door hangs, on the right of who looks at it.
const HINGE := MIDDLE + Vector3(BOX.x + 0.010, 0, BOX.z)


static func _cabinet(kit: Dictionary) -> void:
	var c := Transform3D(Basis.IDENTITY, MIDDLE)
	Hardware.box(kit, "alu", c, BOX)
	_door(kit, HINGE)
	_hood(kit, c)


## The bands and the wires that stay on the post whatever the box does.
static func _straps(kit: Dictionary) -> void:
	for y: float in [-0.17, 0.17]:
		Hardware.band(kit, "galv", BOX_UP + y, POLE)
	# The wires go into the post out of its top.
	Hardware.tube(kit, "dull+", [Vector3(0.06, BOX_UP + BOX.y, POLE + 0.10), Vector3(0.06, BOX_UP + BOX.y + 0.10, POLE + 0.09), Vector3(0.03, BOX_UP + BOX.y + 0.15, POLE - 0.01)], [0.011, 0.011, 0.011], 6)


static func _hood(kit: Dictionary, c: Transform3D) -> void:
	Hardware.box(kit, "alu", c * Transform3D(Basis(Vector3.RIGHT, 0.10), Vector3(0, BOX.y + 0.014, 0.004)), Vector3(BOX.x + 0.022, 0.004, BOX.z + 0.026))


## The door, round its hinge at `h`.
static func _door(kit: Dictionary, h: Vector3) -> void:
	var c := Transform3D(Basis.IDENTITY, h - Vector3(BOX.x + 0.010, 0, 0))
	Hardware.box(kit, "alu", c * Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.006)), Vector3(BOX.x + 0.010, BOX.y + 0.010, 0.006))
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
static func _open_case(kit: Dictionary) -> void:
	var c := Transform3D(Basis.IDENTITY, MIDDLE)
	var part := func(key: String, at: Vector3, half: Vector3) -> void: Hardware.box(kit, key, c * Transform3D(Basis.IDENTITY, at), half)
	for x: float in [-1.0, 1.0]:
		part.call("alu", Vector3(x * (BOX.x - 0.002), 0, 0), Vector3(0.002, BOX.y, BOX.z))
		part.call("alu", Vector3(0, x * (BOX.y - 0.002), 0), Vector3(BOX.x, 0.002, BOX.z))
	part.call("white", Vector3(0, 0, -BOX.z + 0.004), Vector3(BOX.x - 0.004, BOX.y - 0.004, 0.004))
	part.call("alu", Vector3(0, -0.244, 0), Vector3(0.15, 0.003, 0.10))
	_hood(kit, c)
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


## The panel, round its own middle.
static func _panel(kit: Dictionary) -> void:
	var p := Transform3D.IDENTITY
	var up := Basis(Vector3.RIGHT, -STEEP)            # from the post's space to the panel's
	var hw := PANEL.x / 2.0
	var hd := PANEL.y / 2.0
	Hardware.box(kit, "cells", p, Vector3(hw - 0.02, 0.010, hd - 0.02))
	for s: float in [-1.0, 1.0]:
		Hardware.box(kit, "alu", p * Transform3D(Basis.IDENTITY, Vector3(s * (hw - 0.010), -0.004, 0)), Vector3(0.011, 0.018, hd))
		Hardware.box(kit, "alu", p * Transform3D(Basis.IDENTITY, Vector3(0, -0.004, s * (hd - 0.010))), Vector3(hw, 0.018, 0.011))
		# The rails it is bolted to.
		Hardware.box(kit, "galv", p * Transform3D(Basis.IDENTITY, Vector3(s * 0.10, -0.032, 0)), Vector3(0.018, 0.012, hd * 0.8))
	Hardware.box(kit, "alu", p * Transform3D(Basis.IDENTITY, Vector3(0, -0.012, 0)), Vector3(hw - 0.021, 0.001, hd - 0.021))
	for i in range(1, 4):
		Hardware.box(kit, "alu+", p * Transform3D(Basis.IDENTITY, Vector3(-hw + i * PANEL.x / 4.0, 0.0101, 0)), Vector3(0.0012, 0.0006, hd - 0.022))
	for i in range(1, 9):
		Hardware.box(kit, "alu+", p * Transform3D(Basis.IDENTITY, Vector3(0, 0.0101, -hd + i * PANEL.y / 9.0)), Vector3(hw - 0.022, 0.0006, 0.0012))
	# A knuckle on a sleeve over the pipe.
	var foot := up * -Vector3(0, 0.20, 0.05)
	Hardware.tube(kit, "galv", [foot + up * Vector3(0, -0.09, 0), foot + up * Vector3(0, 0.05, 0)], [POLE + 0.008, POLE + 0.008], 12)
	Hardware.tube(kit, "galv", [foot + up * Vector3(0, 0.03, 0), Vector3(0, -0.03, 0)], [0.030, 0.030], 10)
	Hardware.tube(kit, "dull+", [Vector3(0.05, -0.03, 0.10), foot + up * Vector3(0, 0.02, 0.12), foot + up * Vector3(0, -0.12, POLE)], [0.008, 0.008, 0.008], 6)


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
