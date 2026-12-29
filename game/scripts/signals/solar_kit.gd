class_name SolarKit
extends RefCounted
## A post that makes its own power: a panel turned to the south, a cabinet with the battery and the controller, and one or
## two amber heads that these drive, or a bar with two flat lamps. It says nothing about what they are for: a school zone
## has the heads over its sign, a crossing in the middle of a block the bar under it.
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


## `spec`: {heads: the middle of each, Vector2 across (to the left of who looks at it) and up, `south`: the way to the south
## in the post's own space, `body`: the paint of the heads}. With a bar instead of heads: {`bar`: how high its middle is, `both`: whether
## it looks both ways, `top`: how high the sign over it ends, `finish`: the paint of the post, `rapid`: the material of its lamps}.
## Returns how high the top of the post is.
static func top(spec: Dictionary) -> float:
	if spec.has("bar"):
		return float(spec.top) + 0.10
	return (spec.heads as Array).map(func(h: Vector2) -> float: return h.y).max() + Hardware.SECTION / 2.0 + 0.16


## Puts the whole of it under `root`. The heads are lamps 0 and 1 of the material it returns: `lit` lights them.
static func build(root: Node3D, spec: Dictionary) -> ShaderMaterial:
	var kit := {}
	var lens := SurfaceTool.new()
	lens.begin(Mesh.PRIMITIVE_TRIANGLES)
	lens.set_custom_format(0, SurfaceTool.CUSTOM_RGBA_FLOAT)
	var high := top(spec)
	var paint: String = spec.get("finish", "galv")
	if spec.has("bar"):
		_foot(kit, high, paint)
		_bars(kit, lens, spec)
	else:
		_post(kit, high)
		_heads(kit, lens, spec)
	_cabinet(kit, paint, spec.has("bar"))
	_panel(kit, high, spec.south)
	var body := MeshInstance3D.new()
	body.mesh = Hardware.commit(kit)
	body.visibility_range_end = REACH
	root.add_child(body)
	var glass := MeshInstance3D.new()
	glass.mesh = lens.commit()
	glass.material_override = spec.rapid if spec.has("bar") else Hardware.lenses_of()
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glass.visibility_range_end = 1100.0
	root.add_child(glass)
	return glass.material_override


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


## The material of all lamps of one crossing: they flash together, and the pattern is in its shader.
static func rapid() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/rapid.gdshader")
	return m


## The bar under the sign, before the post and, where people come both ways, behind it: two flat lamps in a black housing, and at each end a
## small one that shows those who wait that it flashes.
static func _bars(kit: Dictionary, lens: SurfaceTool, spec: Dictionary) -> void:
	for face: float in ([-1.0, 1.0] if spec.get("both", false) else [-1.0]):
		var b := Transform3D(Basis.IDENTITY if face < 0.0 else Basis(Vector3.UP, PI), Vector3(0, spec.bar, 0))
		Hardware.box(kit, "paint_black", b * Transform3D(Basis.IDENTITY, Vector3(0, 0, -0.092)), Vector3(BAR.x, BAR.y, 0.026))
		for s: float in [-1.0, 1.0]:
			# A thin frame round each lamp.
			var c := Vector3(s * BAR_OUT, 0, -0.120)
			for y: float in [-1.0, 1.0]:
				Hardware.box(kit, "paint_black+", b * Transform3D(Basis.IDENTITY, c + Vector3(0, y * (BAR_LAMP.y + 0.006), 0)), Vector3(BAR_LAMP.x + 0.010, 0.005, 0.006))
				Hardware.box(kit, "paint_black+", b * Transform3D(Basis.IDENTITY, c + Vector3(y * (BAR_LAMP.x + 0.006), 0, 0)), Vector3(0.005, BAR_LAMP.y, 0.006))
			_lamp(lens, b * Transform3D(Basis.IDENTITY, Vector3(s * BAR_OUT, 0, -0.1185)), BAR_LAMP, 0.0 if s > 0.0 else 1.0, 0.0)
			_lamp(lens, b * Transform3D(Basis(Vector3.UP, -s * PI / 2.0), Vector3(s * (BAR.x + 0.0008), 0, -0.092)), Vector2(0.013, 0.020), 0.0 if s > 0.0 else 1.0, 1.0)
	Hardware.box(kit, "galv", Transform3D(Basis.IDENTITY, Vector3(0, spec.bar, 0)), Vector3(0.020, 0.020, 0.068))
	Hardware.band(kit, "galv", spec.bar, POLE)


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


## The cabinet hangs on the far side of the post from the traffic, with its door to whoever stands behind it.
## With a bar there is the push button, so it hangs on the other one.
static func _cabinet(kit: Dictionary, paint := "galv", front := false) -> void:
	var alu := "alu" if paint == "galv" else paint
	var way := Transform3D(Basis(Vector3.UP, PI) if front else Basis.IDENTITY, Vector3.ZERO)
	var c := way * Transform3D(Basis.IDENTITY, Vector3(0, BOX_UP, POLE + 0.012 + BOX.z))
	Hardware.box(kit, alu, c, BOX)
	Hardware.box(kit, alu, c * Transform3D(Basis.IDENTITY, Vector3(0, 0.0, BOX.z + 0.006)), Vector3(BOX.x + 0.010, BOX.y + 0.010, 0.006))
	Hardware.box(kit, alu, c * Transform3D(Basis(Vector3.RIGHT, 0.10), Vector3(0, BOX.y + 0.014, 0.004)), Vector3(BOX.x + 0.022, 0.004, BOX.z + 0.026))
	Hardware.box(kit, "dull+", c * Transform3D(Basis.IDENTITY, Vector3(-BOX.x + 0.035, 0, BOX.z + 0.016)), Vector3(0.012, 0.030, 0.006))
	for k in 5:
		Hardware.box(kit, "dull+", c * Transform3D(Basis.IDENTITY, Vector3(0, -BOX.y + 0.045 + k * 0.014, BOX.z + 0.0125)), Vector3(0.055, 0.0028, 0.001))
	for x: float in [-1.0, 1.0]:
		for y: float in [-0.15, 0.15]:
			Hardware.box(kit, "alu+", c * Transform3D(Basis.IDENTITY, Vector3(x * (BOX.x + 0.014), y, BOX.z - 0.004)), Vector3(0.007, 0.028, 0.012))
	for y: float in [-0.17, 0.17]:
		Hardware.band(kit, "galv", BOX_UP + y, POLE)
	# The wires go into the post out of its top.
	Hardware.tube(kit, "dull+", [way * Vector3(0.06, BOX_UP + BOX.y, POLE + 0.10), way * Vector3(0.06, BOX_UP + BOX.y + 0.10, POLE + 0.09), way * Vector3(0.03, BOX_UP + BOX.y + 0.15, POLE - 0.01)], [0.011, 0.011, 0.011], 6)


## The panel on the top of the post: it looks south, whichever way the heads look.
static func _panel(kit: Dictionary, high: float, south: Vector3) -> void:
	var to := Vector3(south.x, 0, south.z).normalized()
	# Its own up is the way it faces, its Z the lower edge.
	var lie := Basis(Vector3.UP.cross(to), Vector3.UP, to) * Basis(Vector3.RIGHT, STEEP)
	var p := Transform3D(lie, Vector3(0, high + 0.20, 0) + to * 0.05)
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
	Hardware.tube(kit, "galv", [Vector3(0, high - 0.09, 0), Vector3(0, high + 0.05, 0)], [POLE + 0.008, POLE + 0.008], 12)
	Hardware.tube(kit, "galv", [Vector3(0, high + 0.03, 0), p * Vector3(0, -0.03, 0)], [0.030, 0.030], 10)
	Hardware.tube(kit, "dull+", [p * Vector3(0.05, -0.03, 0.10), Vector3(0, high + 0.02, 0) + to * 0.12, Vector3(0, high - 0.12, 0) + to * POLE], [0.008, 0.008, 0.008], 6)
