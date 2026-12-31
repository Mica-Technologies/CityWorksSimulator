class_name RoadPanel
extends Node3D
## One shape painted by hand: a bar of a crosswalk, or a letter. A template is laid on the mark, the gun is swept over
## its opening, and it is lifted. Without the template the paint goes wherever the gun does.

const DOT := 0.15                    # how wide the gun sprays

var size := Vector2(0.6, 3.0)        # across, along
var w := 16
var h := 80
var mask := PackedFloat32Array()     # 1 where paint belongs
var coat := PackedFloat32Array()
var miss := PackedFloat32Array()
var laid := false
var loose := 0.0                     # paint that went beside it
var wet := 0.0
var letter := ""
var smeared := false
var _image: Image
var _tex: ImageTexture
var _mat: ShaderMaterial
var _plate: MeshInstance3D
var _chalk: MeshInstance3D
var _stale := false


## `shape`: a letter, or "" for a plain bar.
static func make(parent: Node3D, at: Transform3D, size_: Vector2, shape := "") -> RoadPanel:
	var r := RoadPanel.new()
	r.size = size_
	r.letter = shape
	var cell := 0.040 if shape == "" else 0.024
	r.w = ceili((size_.x + 0.16) / cell)
	r.h = ceili((size_.y + 0.16) / cell)
	r.mask = _bar(r.w, r.h, cell, size_) if shape == "" else cut(shape, r.w, r.h, cell, size_)
	r.coat.resize(r.w * r.h)
	r.miss.resize(r.w * r.h)
	parent.add_child(r)
	r.global_transform = at
	return r


static func _bar(w_: int, h_: int, cell: float, s: Vector2) -> PackedFloat32Array:
	var m := PackedFloat32Array()
	m.resize(w_ * h_)
	for i in h_:
		for k in w_:
			var p := Vector2((k + 0.5) * cell - w_ * cell / 2.0, (i + 0.5) * cell - h_ * cell / 2.0)
			m[i * w_ + k] = 1.0 if absf(p.x) < s.x / 2.0 and absf(p.y) < s.y / 2.0 else 0.0
	return m


# Letters for the road, as strokes in a box one wide and one high, drawn out long the way drivers see them.
const STROKES := {
	"S": [[0.92, 0.80, 0.78, 0.93], [0.78, 0.93, 0.22, 0.93], [0.22, 0.93, 0.08, 0.80], [0.08, 0.80, 0.08, 0.64], [0.08, 0.64, 0.92, 0.38], [0.92, 0.38, 0.92, 0.20], [0.92, 0.20, 0.78, 0.07], [0.78, 0.07, 0.22, 0.07], [0.22, 0.07, 0.08, 0.20]],
	"T": [[0.0, 0.94, 1.0, 0.94], [0.5, 0.94, 0.5, 0.0]],
	"O": [[0.22, 0.94, 0.78, 0.94], [0.78, 0.94, 0.92, 0.80], [0.92, 0.80, 0.92, 0.20], [0.92, 0.20, 0.78, 0.06], [0.78, 0.06, 0.22, 0.06], [0.22, 0.06, 0.08, 0.20], [0.08, 0.20, 0.08, 0.80], [0.08, 0.80, 0.22, 0.94]],
	"P": [[0.08, 0.0, 0.08, 1.0], [0.08, 0.94, 0.78, 0.94], [0.78, 0.94, 0.92, 0.82], [0.92, 0.82, 0.92, 0.58], [0.92, 0.58, 0.78, 0.46], [0.78, 0.46, 0.08, 0.46]],
	"L": [[0.08, 1.0, 0.08, 0.0], [0.08, 0.06, 1.0, 0.06]],
	"W": [[0.06, 1.0, 0.24, 0.02], [0.24, 0.02, 0.5, 0.66], [0.5, 0.66, 0.76, 0.02], [0.76, 0.02, 0.94, 1.0]],
	"C": [[0.92, 0.78, 0.78, 0.94], [0.78, 0.94, 0.22, 0.94], [0.22, 0.94, 0.08, 0.80], [0.08, 0.80, 0.08, 0.20], [0.08, 0.20, 0.22, 0.06], [0.22, 0.06, 0.78, 0.06], [0.78, 0.06, 0.92, 0.22]],
	"0": [[0.22, 0.94, 0.78, 0.94], [0.78, 0.94, 0.92, 0.80], [0.92, 0.80, 0.92, 0.20], [0.92, 0.20, 0.78, 0.06], [0.78, 0.06, 0.22, 0.06], [0.22, 0.06, 0.08, 0.20], [0.08, 0.20, 0.08, 0.80], [0.08, 0.80, 0.22, 0.94]],
	"2": [[0.08, 0.78, 0.22, 0.94], [0.22, 0.94, 0.78, 0.94], [0.78, 0.94, 0.92, 0.80], [0.92, 0.80, 0.92, 0.60], [0.92, 0.60, 0.08, 0.10], [0.08, 0.06, 0.96, 0.06]],
	"3": [[0.08, 0.80, 0.22, 0.94], [0.22, 0.94, 0.78, 0.94], [0.78, 0.94, 0.92, 0.80], [0.92, 0.80, 0.92, 0.62], [0.92, 0.62, 0.74, 0.50], [0.74, 0.50, 0.40, 0.50], [0.74, 0.50, 0.92, 0.38], [0.92, 0.38, 0.92, 0.20], [0.92, 0.20, 0.78, 0.06], [0.78, 0.06, 0.22, 0.06], [0.22, 0.06, 0.08, 0.20]],
	"4": [[0.74, 0.0, 0.74, 1.0], [0.74, 0.94, 0.06, 0.34], [0.06, 0.32, 1.0, 0.32]],
	"5": [[0.92, 0.94, 0.12, 0.94], [0.12, 0.94, 0.12, 0.54], [0.12, 0.56, 0.76, 0.56], [0.76, 0.56, 0.92, 0.44], [0.92, 0.44, 0.92, 0.20], [0.92, 0.20, 0.78, 0.06], [0.78, 0.06, 0.20, 0.06], [0.20, 0.06, 0.08, 0.18]],
	"H": [[0.08, 0.0, 0.08, 1.0], [0.92, 0.0, 0.92, 1.0], [0.08, 0.50, 0.92, 0.50]],
}


## The opening of a letter's stencil, with the bridges that hold its middle.
static func cut(shape: String, w_: int, h_: int, cell: float, s: Vector2) -> PackedFloat32Array:
	var m := PackedFloat32Array()
	m.resize(w_ * h_)
	var half := 0.055
	for i in h_:
		for k in w_:
			var x := (k + 0.5) * cell - w_ * cell / 2.0
			var y := h_ * cell / 2.0 - (i + 0.5) * cell
			var on := false
			for q: Array in STROKES.get(shape, []):
				var a := Vector2((float(q[0]) - 0.5) * (s.x - half * 2.0), (float(q[1]) - 0.5) * (s.y - 0.12))
				var b := Vector2((float(q[2]) - 0.5) * (s.x - half * 2.0), (float(q[3]) - 0.5) * (s.y - 0.12))
				var d := Vector2(x, y) - Geometry2D.get_closest_point_to_segment(Vector2(x, y), a, b)
				# A stroke across the road is drawn out along it as well.
				if absf(d.x) < half and absf(d.y) < half * 1.9 and Vector2(d.x / half, d.y / (half * 1.9)).length() < 1.15:
					on = true
					break
			if on and shape in ["O", "P", "0"] and absf(x) < 0.018:
				on = false
			m[i * w_ + k] = 1.0 if on else 0.0
	return m


func _ready() -> void:
	_image = Image.create(w, h, false, Image.FORMAT_RGF)
	_tex = ImageTexture.create_from_image(_image)
	var m := Image.create(w, h, false, Image.FORMAT_RF)
	for i in h:
		for k in w:
			m.set_pixel(k, i, Color(mask[i * w + k], 0, 0))
	var mt := ImageTexture.create_from_image(m)
	_mat = _surface(mt, false)
	var q := PlaneMesh.new()
	var cell := 0.040 if letter == "" else 0.024
	q.size = Vector2(w * cell, h * cell)
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.material_override = _mat
	mi.position.y = 0.017
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	_plate = MeshInstance3D.new()
	var q2 := PlaneMesh.new()
	q2.size = q.size
	_plate.mesh = q2
	_plate.material_override = _surface(mt, true)
	_plate.position.y = 0.024
	_plate.visible = false
	add_child(_plate)
	# Chalk ticks show where it goes.
	_chalk = MeshInstance3D.new()
	var s := Solid.new()
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			var c := Vector3(x * size.x / 2.0, 0.015, z * size.y / 2.0)
			s.box(c - Vector3(x * 0.05, 0, 0), Vector3(0.05, 0.002, 0.006), "#e8e4da:0.9", 0.0)
			s.box(c - Vector3(0, 0, z * 0.05), Vector3(0.006, 0.002, 0.05), "#e8e4da:0.9", 0.0)
	_chalk.mesh = s.mesh()
	add_child(_chalk)


func _surface(mask_tex: Texture2D, plate: bool) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/road_panel.gdshader")
	m.set_shader_parameter("coat_tex", _tex)
	m.set_shader_parameter("mask_tex", mask_tex)
	m.set_shader_parameter("plate", plate)
	return m


func lay(on: bool) -> void:
	laid = on
	_plate.visible = on


## Painted already, some other day.
func finish() -> void:
	for o in mask.size():
		coat[o] = mask[o] * 1.1
	_stale = true


func near(at: Vector3, more := 0.5) -> bool:
	var p := to_local(at)
	return absf(p.x) < size.x / 2.0 + more and absf(p.z) < size.y / 2.0 + more and absf(p.y) < 0.7


func spray(at: Vector3, delta: float) -> void:
	var p := to_local(at)
	var cell := 0.040 if letter == "" else 0.024
	var r := DOT * (1.25 if letter == "" else 1.0)
	var k0 := maxi(0, int((p.x - r) / cell + w / 2.0))
	var k1 := mini(w - 1, int((p.x + r) / cell + w / 2.0))
	var i0 := maxi(0, int((p.z - r) / cell + h / 2.0))
	var i1 := mini(h - 1, int((p.z + r) / cell + h / 2.0))
	for i in range(i0, i1 + 1):
		for k in range(k0, k1 + 1):
			var d := Vector2((k + 0.5) * cell - w * cell / 2.0 - p.x, (i + 0.5) * cell - h * cell / 2.0 - p.z).length() / r
			if d >= 1.0:
				continue
			var o := i * w + k
			var a := delta * 5.0 * minf(1.0, (1.0 - d) * 1.7)
			if laid and mask[o] < 0.5:
				miss[o] = minf(1.0, miss[o] + a)
			else:
				coat[o] = minf(2.5, coat[o] + a)
				if mask[o] < 0.5:
					loose += a * cell * cell
	wet = 60.0
	_stale = true


func _process(delta: float) -> void:
	wet = maxf(0.0, wet - delta)
	_mat.set_shader_parameter("wet_paint", clampf(wet / 40.0, 0.0, 1.0))
	if _stale:
		_stale = false
		for i in h:
			for k in w:
				_image.set_pixel(k, i, Color(coat[i * w + k], miss[i * w + k], 0))
		_tex.update(_image)
		_chalk.visible = covered() < 0.5


func covered() -> float:
	var n := 0
	var got := 0
	for o in mask.size():
		if mask[o] > 0.5:
			n += 1
			if coat[o] > 0.6:
				got += 1
	return float(got) / maxi(1, n)


## The place in the opening that is still barest, in the world.
func bare() -> Vector3:
	var cell := 0.040 if letter == "" else 0.024
	for i in h:
		for k in w:
			var o := i * w + k
			if mask[o] > 0.5 and coat[o] <= 0.6:
				return to_global(Vector3((k + 0.5) * cell - w * cell / 2.0, 0, (i + 0.5) * cell - h * cell / 2.0))
	return global_position


func done() -> bool:
	return covered() > 0.96 and not laid
