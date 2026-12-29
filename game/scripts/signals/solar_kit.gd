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
	_cabinet(kit)
	_panel(kit, high, spec.south)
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
