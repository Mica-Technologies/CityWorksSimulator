class_name BenchSignal
extends Node3D
## A signal head and a pedestrian head on the shop's wall. They hang on phase 2 of the test bench, and until that is
## there they run by themselves, to burn them in.

const GREEN := 9.0
const YELLOW := 3.5
const RED := 11.0

var stage: Stage
var bench: TestBench
var _mat := ShaderMaterial.new()
var _t := 0.0
var _last := -1
var _lit := PackedFloat32Array()
var _digits := PackedFloat32Array()


## `face` and `ped`: where the two heads are, in the plan.
func setup(s: Stage, face: Transform3D, ped: Transform3D) -> BenchSignal:
	stage = s
	_lit.resize(160)
	_digits.resize(160)
	var bulb := PackedFloat32Array()
	bulb.resize(160)
	_mat.shader = load("res://shaders/lens.gdshader")
	_mat.set_shader_parameter("bulb", bulb)
	var spare := {}
	var lens := SurfaceTool.new()
	lens.begin(Mesh.PRIMITIVE_TRIANGLES)
	lens.set_custom_format(0, SurfaceTool.CUSTOM_RGBA_FLOAT)
	Hardware.head(spare, lens, face, "ball3", {"body": "black", "plate": "none", "visor": "tunnel"}, 0, 1.0)
	Hardware.ped_head(spare, lens, ped, "black", 3)
	var mi := MeshInstance3D.new()
	mi.mesh = lens.commit()
	mi.material_override = _mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return self


func _process(delta: float) -> void:
	if bench and bench.site:
		_follow()
		return
	_t = fposmod(_t + delta, GREEN + YELLOW + RED)
	var on: bool = stage.place.builder.power
	var now := int(_t * 2.0) + (0 if on else 1000)
	if now == _last:
		return
	_last = now
	_lit.fill(0.0)
	_digits.fill(-1.0)
	if on:
		_lit[0 if _t >= GREEN + YELLOW else (1 if _t >= GREEN else 2)] = 1.0
		# The walk comes up with the red, then counts down.
		var w := _t - GREEN - YELLOW
		if w >= 0.0 and w < 4.0:
			_lit[4] = 1.0
		elif w >= 4.0:
			_lit[3] = 1.0 if fmod(w, 1.0) < 0.5 else 0.0
			_digits[3] = roundf(RED - w)
		else:
			_lit[3] = 1.0
	_mat.set_shader_parameter("lit", _lit)
	_mat.set_shader_parameter("digits", _digits)


## What the bench's cabinet puts on its terminals is what these two show.
func _follow() -> void:
	var on: bool = stage.place.builder.power
	var c := bench.site.cab
	var now := 0
	for i in 5:
		_lit[i] = 1.0 if on and c.lamp[[6, 7, 8, 27, 29][i]] == 1 else 0.0
		now |= int(_lit[i]) << i
	var hand: bool = on and c.mode == Cabinet.NORMAL and c.used[9] and c.t - c.last_lit[27] < 0.75
	var left := float(bench.site.ctl.countdown(2)) if hand else -1.0
	if now == _last and _digits[3] == left:
		return
	_last = now
	_digits[3] = left
	_mat.set_shader_parameter("lit", _lit)
	_mat.set_shader_parameter("digits", _digits)
