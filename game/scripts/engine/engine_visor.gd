class_name EngineVisor
extends CanvasLayer
## Drawn between the city and the words on the screen: mask, smoke and heat. Not drawn at all when there is
## none of them.

var smoke := 0.0
var heat := 0.0
var mask := 0.0
var _rect := ColorRect.new()
var _mat := ShaderMaterial.new()
var _now := Vector3.ZERO


func _ready() -> void:
	layer = -1
	_mat.shader = load("res://shaders/visor.gdshader")
	_rect.material = _mat
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.visible = false
	add_child(_rect)


func _process(delta: float) -> void:
	_now = _now.lerp(Vector3(smoke, heat, mask), 1.0 - exp(-delta * 4.0))
	_rect.visible = _now.length() > 0.02
	if _rect.visible:
		_mat.set_shader_parameter("smoke", _now.x)
		_mat.set_shader_parameter("heat", _now.y)
		_mat.set_shader_parameter("mask", _now.z)
