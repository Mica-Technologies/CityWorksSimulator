class_name SolarKit
extends RefCounted
## A post that makes its own power: a panel turned to the south, a cabinet with the battery and the controller, and one or
## two heads that these drive, or LEDs in the border of a sign. It says nothing about what they are for: a school zone has the heads over
## its sign, and some STOP signs have a red one, or a border that flashes.
## In the post's own space y is up from the sidewalk and -Z is the way its heads look.

const POLE := 0.057              # half of a pipe of 4 1/2 inches
const BOX := Vector3(0.18, 0.26, 0.125)        # half of the cabinet
const BOX_UP := 1.45             # the middle of it: at the height of a chest, out of the way of the sign
const PANEL := Vector2(0.62, 0.78)
const STEEP := 0.82              # how far the panel leans back, in radians from lying flat
const REACH := 420.0
const SLIM := 0.032              # half of a square post of 2 1/2 inches
const THIN := 0.012
const BESIDE := 0.020            # how far to one side of the middle the pipe is, so that a plate fits beside it
const SMALL := Vector2(0.42, 0.40)
const LED := 0.0032              # half of an LED: a quarter of an inch


## `spec`: {heads: the middle of each, Vector2 across (to the left of who looks at it) and up, `south`: the way to the south
## in the post's own space, `body`: the paint of the heads}. And for a lighter one: `slim`: a square post with holes, as signs have
## them, with a small panel and the battery in a box under it, `type`: another kind of head than "beacon", `visor`, `high`: how high the
## post is, whatever is on it, `neck`: where the names of streets begin, if the sign has any, and `edge`: LEDs in the border of a sign, {n, flat: from its middle to a side of them, up, ahead: how
## far before the post its face is, white}. Returns how high the top of the post is.
static func top(spec: Dictionary) -> float:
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
		_small_box(kit, neck - 0.30 if neck > 0.0 else high - 0.42)
		if neck > 0.0:
			Hardware.tube(kit, "galv", [Vector3(BESIDE, neck - 0.02, 0), Vector3(BESIDE, high, 0)], [THIN, THIN], 10)
			_panel(kit, high, spec.south, SMALL, THIN, BESIDE)
		else:
			_panel(kit, high, spec.south, SMALL, SLIM)
	else:
		_post(kit, high)
		_cabinet(kit)
		_panel(kit, high, spec.south)
	_heads(kit, lens, spec)
	var body := MeshInstance3D.new()
	body.mesh = Hardware.commit(kit)
	body.visibility_range_end = REACH
	root.add_child(body)
	if (spec.heads as Array).is_empty():
		return null
	var glass := MeshInstance3D.new()
	glass.mesh = lens.commit()
	glass.material_override = Hardware.lenses_of()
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


## The cabinet hangs on the far side of the post from the traffic, with its door to whoever stands behind it.
static func _cabinet(kit: Dictionary) -> void:
	var c := Transform3D(Basis.IDENTITY, Vector3(0, BOX_UP, POLE + 0.012 + BOX.z))
	Hardware.box(kit, "alu", c, BOX)
	Hardware.box(kit, "alu", c * Transform3D(Basis.IDENTITY, Vector3(0, 0.0, BOX.z + 0.006)), Vector3(BOX.x + 0.010, BOX.y + 0.010, 0.006))
	Hardware.box(kit, "alu", c * Transform3D(Basis(Vector3.RIGHT, 0.10), Vector3(0, BOX.y + 0.014, 0.004)), Vector3(BOX.x + 0.022, 0.004, BOX.z + 0.026))
	Hardware.box(kit, "dull+", c * Transform3D(Basis.IDENTITY, Vector3(-BOX.x + 0.035, 0, BOX.z + 0.016)), Vector3(0.012, 0.030, 0.006))
	for k in 5:
		Hardware.box(kit, "dull+", c * Transform3D(Basis.IDENTITY, Vector3(0, -BOX.y + 0.045 + k * 0.014, BOX.z + 0.0125)), Vector3(0.055, 0.0028, 0.001))
	for x: float in [-1.0, 1.0]:
		for y: float in [-0.15, 0.15]:
			Hardware.box(kit, "alu+", c * Transform3D(Basis.IDENTITY, Vector3(x * (BOX.x + 0.014), y, BOX.z - 0.004)), Vector3(0.007, 0.028, 0.012))
	for y: float in [-0.17, 0.17]:
		Hardware.band(kit, "galv", BOX_UP + y, POLE)
	# The wires go into the post out of its top.
	Hardware.tube(kit, "dull+", [Vector3(0.06, BOX_UP + BOX.y, POLE + 0.10), Vector3(0.06, BOX_UP + BOX.y + 0.10, POLE + 0.09), Vector3(0.03, BOX_UP + BOX.y + 0.15, POLE - 0.01)], [0.011, 0.011, 0.011], 6)


## The panel on the top of the post: it looks south, whichever way the heads look.
static func _panel(kit: Dictionary, high: float, south: Vector3, size := PANEL, thick := POLE, off := 0.0) -> void:
	var foot := Vector3(off, 0, 0)
	var to := Vector3(south.x, 0, south.z).normalized()
	# Its own up is the way it faces, its Z the lower edge.
	var lie := Basis(Vector3.UP.cross(to), Vector3.UP, to) * Basis(Vector3.RIGHT, STEEP)
	var p := Transform3D(lie, foot + Vector3(0, high + 0.02 + size.y * 0.23, 0) + to * 0.05)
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
	Hardware.tube(kit, "galv", [foot + Vector3(0, high - 0.09, 0), foot + Vector3(0, high + 0.05, 0)], [thick + 0.008, thick + 0.008], 12)
	Hardware.tube(kit, "galv", [foot + Vector3(0, high + 0.03, 0), p * Vector3(0, -0.03, 0)], [0.030, 0.030], 10)
	Hardware.tube(kit, "dull+", [p * Vector3(0.05, -0.03, hd * 0.26), foot + Vector3(0, high + 0.02, 0) + to * 0.12, foot + Vector3(0, high - 0.12, 0) + to * thick], [0.008, 0.008, 0.008], 6)


## A square post with a hole every two inches, over the one that the sign has on the map.
static func _slim_post(kit: Dictionary, high: float) -> void:
	Hardware.box(kit, "galv", Transform3D(Basis.IDENTITY, Vector3(0, high / 2.0 - 0.1, 0)), Vector3(SLIM, high / 2.0 + 0.1, SLIM))
	for i in int((high - 0.3) / 0.0508):
		Hardware.box(kit, "dull+", Transform3D(Basis.IDENTITY, Vector3(0, 0.15 + i * 0.0508, 0)), Vector3(0.0055, 0.0055, SLIM + 0.0006))


## The battery and the flasher in a box behind the post, held by two bands.
static func _small_box(kit: Dictionary, up: float) -> void:
	var c := Transform3D(Basis.IDENTITY, Vector3(0, up, SLIM + 0.064))
	Hardware.box(kit, "alu", c, Vector3(0.095, 0.125, 0.060))
	Hardware.box(kit, "alu", c * Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.064)), Vector3(0.101, 0.131, 0.004))
	Hardware.box(kit, "dull+", c * Transform3D(Basis.IDENTITY, Vector3(-0.078, 0, 0.071)), Vector3(0.008, 0.018, 0.004))
	for y: float in [-0.08, 0.08]:
		Hardware.box(kit, "alu+", c * Transform3D(Basis.IDENTITY, Vector3(0, y, -0.064)), Vector3(SLIM + 0.004, 0.009, 0.068))
	Hardware.tube(kit, "dull+", [c * Vector3(0.05, 0.12, 0.0), c * Vector3(0.05, 0.19, -0.02), Vector3(0.02, up + 0.25, SLIM - 0.005)], [0.008, 0.008, 0.008], 6)


## The LEDs in the border of a sign of eight sides, all in one mesh: the first on a corner, and so on round it. `on` lights them.
static func edge(spec: Dictionary) -> MeshInstance3D:
	var e: Dictionary = spec.edge
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for p in around(int(e.n), float(e.flat)):
		for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			st.set_uv(q)
			st.set_normal(Vector3.FORWARD)
			st.set_color(Color(0.85, 0.92, 1.0) if e.white else Hardware.RED)
			# The shader spreads them: from far off they are drawn larger than they are, or none would be left.
			st.add_vertex(Vector3(-p.x, float(e.up) + p.y, -float(e.ahead) - 0.002))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _led()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 700.0
	mi.set_instance_shader_parameter("on", 0.0)
	return mi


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
